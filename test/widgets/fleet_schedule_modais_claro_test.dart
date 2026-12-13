import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:task2026/design_system/taskflow_design_system.dart';
import 'package:task2026/models/frota.dart';
import 'package:task2026/models/task.dart';
import 'package:task2026/widgets/fleet_schedule_view.dart';

void main() {
  setUpAll(() async {
    await initializeDateFormatting('pt_BR');
  });

  Frota buildFakeFrotaLonga({
    bool ativo = true,
    bool emManutencao = true,
  }) {
    return Frota(
      id: 'frota-1',
      nome:
          'Caminhão Munck Articulado Pesado Extra Longo Operação Subestação 230kV Unidade-9988',
      marca: 'Mercedes-Benz Actros Heavy Duty Transmissão Especial 8x4',
      tipoVeiculo: 'MUNCK',
      placa: 'BRA-9E88-RESERVA-OPERACIONAL-NORTE-001',
      regional: 'Regional Norte Operações Especiais de Alta Tensão',
      divisao: 'Divisão de Manutenção Pesada de Linhas e Subestações',
      segmento: 'Segmento Frota Pesada e Guindastes Articulados',
      ativo: ativo,
      emManutencao: emManutencao,
      observacoes:
          'Veículo alocado para manutenção emergencial em subestações de 230kV. '
          'Necessita inspeção diária de lança hidráulica, patolas estabilizadoras '
          'e documentação de operação atualizada antes de cada deslocamento.',
    );
  }

  Frota buildFakeFrotaVazia() {
    return Frota(
      id: 'frota-vazia',
      nome: 'Veículo Reserva Sem Vínculo Organizacional',
      marca: null,
      tipoVeiculo: 'CARRO_LEVE',
      placa: '',
      regional: null,
      divisao: '   ',
      segmento: null,
      ativo: false,
      emManutencao: false,
      observacoes: null,
    );
  }

  Task buildFakeTaskLonga({
    required String id,
    String status = 'ANDA',
    String tipo = 'MANUTENCAO_PREVENTIVA_SUBESTACAO',
    String tarefa =
        'Substituição completa de isoladores poliméricos e inspeção termográfica de barramentos 230kV',
    String executor =
        'Equipe Especializada de Linha Viva — João Carlos, Maria Fernanda e Roberto Almeida',
    List<String> locais = const [
      'Subestação Regional Norte — Setor de Manutenção Pesada 230kV',
      'Linha de Transmissão LT-230 Trecho C4',
    ],
    int dayOffset = 0,
  }) {
    final inicio = DateTime(2026, 5, 10 + dayOffset, 8, 0);
    final fim = DateTime(2026, 5, 10 + dayOffset, 17, 30);
    return Task(
      id: id,
      status: status,
      regional: 'Regional Norte',
      divisao: 'Divisão Manutenção',
      locais: locais,
      tipo: tipo,
      tarefa: tarefa,
      executor: executor,
      executores: executor.isNotEmpty ? [executor] : const [],
      coordenador: 'Coordenação Operacional',
      dataInicio: inicio,
      dataFim: fim,
    );
  }

  Future<void> openModalInSheet(
    WidgetTester tester, {
    required ThemeData theme,
    required Size surfaceSize,
    required Widget modal,
    double textScale = 1.0,
  }) async {
    tester.view.physicalSize = surfaceSize;
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      MaterialApp(
        theme: theme,
        builder: (context, child) {
          final mq = MediaQuery.of(context);
          return MediaQuery(
            data: mq.copyWith(textScaler: TextScaler.linear(textScale)),
            child: child!,
          );
        },
        home: Scaffold(
          body: Builder(
            builder: (context) => Center(
              child: ElevatedButton(
                onPressed: () {
                  showModalBottomSheet<void>(
                    context: context,
                    isScrollControlled: true,
                    builder: (_) => modal,
                  );
                },
                child: const Text('Abrir modal'),
              ),
            ),
          ),
        ),
      ),
    );

    await tester.tap(find.text('Abrir modal'));
    await tester.pumpAndSettle();
  }

  void expectVisibleAboveFold(
    WidgetTester tester,
    Finder finder,
    Size viewport,
  ) {
    expect(finder, findsOneWidget);
    final rect = tester.getRect(finder);
    expect(rect.top, greaterThanOrEqualTo(0));
    expect(rect.left, greaterThanOrEqualTo(0));
    expect(rect.bottom, lessThanOrEqualTo(viewport.height));
    expect(rect.right, lessThanOrEqualTo(viewport.width));
  }

  group('UI-FROTA-001.01 — _FleetDetailsModal no tema Claro', () {
    testWidgets(
      'desktop 1280x800 aplica tokens TFDS, preserva rótulos/status e fecha acima da dobra',
      (tester) async {
        const viewport = Size(1280, 800);
        final frota = buildFakeFrotaLonga();

        await openModalInSheet(
          tester,
          theme: TaskFlowTheme.light(),
          surfaceSize: viewport,
          modal: buildFleetDetailsModalForTesting(frota: frota),
        );

        expect(tester.takeException(), isNull);

        expect(find.text(frota.nome), findsOneWidget);
        expect(find.text('Informações do Veículo'), findsOneWidget);
        expect(find.text('Placa'), findsOneWidget);
        expect(find.text(frota.placa), findsOneWidget);
        expect(find.text('Marca'), findsOneWidget);
        expect(find.text(frota.marca!), findsOneWidget);
        expect(find.text('Tipo'), findsOneWidget);
        expect(find.text('Munck'), findsNWidgets(2));
        expect(find.text('Organizacional'), findsOneWidget);
        expect(find.text('Regional'), findsOneWidget);
        expect(find.text('Divisão'), findsOneWidget);
        expect(find.text('Segmento'), findsOneWidget);
        expect(find.text('Status'), findsNWidgets(2));
        expect(find.text('Ativo'), findsOneWidget);
        expect(find.text('Manutenção'), findsOneWidget);
        expect(find.text('Em Manutenção'), findsOneWidget);
        expect(find.text('Observações'), findsOneWidget);

        final modalMaterial = tester.widget<Material>(
          find
              .ancestor(
                of: find.text('Informações do Veículo'),
                matching: find.byType(Material),
              )
              .first,
        );
        expect(modalMaterial.color, TFSemanticColors.light().surface);

        final closeButtonFinder = find.widgetWithText(ElevatedButton, 'Fechar');
        final closeButton = tester.widget<ElevatedButton>(closeButtonFinder);
        expect(
          closeButton.style?.backgroundColor?.resolve(<WidgetState>{}),
          TFSemanticColors.light().primary,
        );

        expectVisibleAboveFold(tester, closeButtonFinder, viewport);
        expectVisibleAboveFold(tester, find.byIcon(Icons.close), viewport);

        await tester.tap(closeButtonFinder);
        await tester.pumpAndSettle();
        expect(find.text('Informações do Veículo'), findsNothing);
      },
    );

    for (final viewport in const [Size(360, 640), Size(390, 844)]) {
      testWidgets(
        'mobile ${viewport.width.toInt()}x${viewport.height.toInt()} a 1,6x sem overflow e com botão Fechar acima da dobra',
        (tester) async {
          final frota = buildFakeFrotaLonga();

          await openModalInSheet(
            tester,
            theme: TaskFlowTheme.light(),
            surfaceSize: viewport,
            textScale: 1.6,
            modal: buildFleetDetailsModalForTesting(frota: frota),
          );

          expect(tester.takeException(), isNull);
          expect(find.text(frota.nome), findsOneWidget);
          expect(find.text(frota.placa), findsOneWidget);
          expect(find.text(frota.marca!), findsOneWidget);

          final closeButtonFinder =
              find.widgetWithText(ElevatedButton, 'Fechar');
          expectVisibleAboveFold(tester, closeButtonFinder, viewport);
          expectVisibleAboveFold(tester, find.byIcon(Icons.close), viewport);

          await tester.tap(closeButtonFinder);
          await tester.pumpAndSettle();
          expect(find.text('Informações do Veículo'), findsNothing);
        },
      );
    }

    testWidgets(
      'estado vazio organizacional/placa e status Inativo a 360x640 e 1,6x',
      (tester) async {
        const viewport = Size(360, 640);
        final frota = buildFakeFrotaVazia();

        await openModalInSheet(
          tester,
          theme: TaskFlowTheme.light(),
          surfaceSize: viewport,
          textScale: 1.6,
          modal: buildFleetDetailsModalForTesting(frota: frota),
        );

        expect(tester.takeException(), isNull);
        expect(find.text('Não informado'), findsOneWidget);
        expect(find.byIcon(Icons.copy), findsNothing);
        expect(
          find.text('Nenhuma informação organizacional cadastrada'),
          findsOneWidget,
        );
        expect(find.text('Inativo'), findsOneWidget);
        expect(find.text('Em Manutenção'), findsNothing);
        expect(find.text('Observações'), findsNothing);
        expectVisibleAboveFold(
          tester,
          find.widgetWithText(ElevatedButton, 'Fechar'),
          viewport,
        );
      },
    );
  });

  group('UI-FROTA-001.01 — _FleetTasksModal no tema Claro', () {
    testWidgets(
      'desktop 1280x800 aplica tokens TFDS, preserva ações, paginação e botão fechar acima da dobra',
      (tester) async {
        const viewport = Size(1280, 800);
        final frota = buildFakeFrotaLonga();
        final task1 = buildFakeTaskLonga(id: 't-1', status: 'ANDA');
        final task2 = buildFakeTaskLonga(
          id: 't-2',
          status: 'CONC',
          tarefa: 'Inspeção final de comissionamento de transformador auxiliar',
          dayOffset: 1,
        );

        Task? sharedTask;
        Task? editedTask;

        await openModalInSheet(
          tester,
          theme: TaskFlowTheme.light(),
          surfaceSize: viewport,
          modal: buildFleetTasksModalForTesting(
            frota: frota,
            tasks: [task1, task2],
            startDate: DateTime(2026, 5, 1),
            endDate: DateTime(2026, 5, 31),
            onShareBuilder: (task) => () => sharedTask = task,
            onEdit: (task) => editedTask = task,
            onDuplicate: (_) {},
            onCreateSubtask: (_) {},
            onDelete: (_) {},
          ),
        );

        expect(tester.takeException(), isNull);
        expect(find.text('Atividades de ${frota.nome}'), findsOneWidget);
        expect(find.text('2 atividades no período'), findsOneWidget);
        expect(find.text('1 de 2'), findsOneWidget);
        expect(find.text(task1.tarefa), findsOneWidget);
        expect(find.text('${task1.tipo} • ${task1.executor}'), findsOneWidget);
        expect(find.text(task1.locais.join(', ')), findsOneWidget);
        expect(find.text(task1.executor), findsOneWidget);
        expect(find.text('ANDA'), findsOneWidget);
        expect(find.text('Início: '), findsOneWidget);
        expect(find.text('Fim: '), findsOneWidget);
        expect(find.text('Local: '), findsOneWidget);
        expect(find.text('Executor: '), findsOneWidget);

        final modalMaterial = tester.widget<Material>(
          find
              .ancestor(
                of: find.text('Atividades de ${frota.nome}'),
                matching: find.byType(Material),
              )
              .first,
        );
        expect(modalMaterial.color, TFSemanticColors.light().surface);

        expectVisibleAboveFold(tester, find.byIcon(Icons.close), viewport);

        await tester.tap(find.byIcon(Icons.share));
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        expect(sharedTask?.id, task1.id);

        await tester.tap(find.byIcon(Icons.more_vert));
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        expect(find.text('Editar'), findsOneWidget);
        expect(find.text('Duplicar'), findsOneWidget);
        expect(find.text('Inserir Subtarefa'), findsOneWidget);
        expect(find.text('Excluir'), findsOneWidget);
        await tester.tap(find.text('Editar'));
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        expect(editedTask?.id, task1.id);

        await tester.tap(find.byIcon(Icons.chevron_right));
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        expect(find.text('2 de 2'), findsOneWidget);
        expect(find.text(task2.tarefa), findsOneWidget);
        expect(find.text('CONC'), findsOneWidget);

        await tester.tap(find.byIcon(Icons.close));
        await tester.pumpAndSettle();
        expect(find.text('Atividades de ${frota.nome}'), findsNothing);
      },
    );

    for (final viewport in const [Size(360, 640), Size(390, 844)]) {
      testWidgets(
        'mobile ${viewport.width.toInt()}x${viewport.height.toInt()} a 1,6x com tarefas longas e 20 páginas sem overflow',
        (tester) async {
          final frota = buildFakeFrotaLonga();
          final tasks = List.generate(
            20,
            (index) => buildFakeTaskLonga(
              id: 't-$index',
              status: index.isEven ? 'EM ANDAMENTO CRÍTICO' : 'PROG',
              dayOffset: index % 10,
            ),
          );
          Task? subtaskParent;

          await openModalInSheet(
            tester,
            theme: TaskFlowTheme.light(),
            surfaceSize: viewport,
            textScale: 1.6,
            modal: buildFleetTasksModalForTesting(
              frota: frota,
              tasks: tasks,
              startDate: DateTime(2026, 5, 1),
              endDate: DateTime(2026, 5, 31),
              onEdit: (_) {},
              onDuplicate: (_) {},
              onCreateSubtask: (task) => subtaskParent = task,
              onDelete: (_) {},
            ),
          );

          expect(tester.takeException(), isNull);
          expect(find.text('20 atividades no período'), findsOneWidget);
          expect(find.text('1 de 20'), findsOneWidget);
          expect(find.text('EM ANDAMENTO CRÍTICO'), findsOneWidget);
          expect(find.text(tasks.first.tarefa), findsOneWidget);
          expect(find.text(tasks.first.locais.join(', ')), findsOneWidget);
          expect(find.text(tasks.first.executor), findsOneWidget);
          expectVisibleAboveFold(tester, find.byIcon(Icons.close), viewport);

          await tester.tap(find.byIcon(Icons.more_vert));
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull);
          expect(find.text('Inserir Subtarefa'), findsOneWidget);
          await tester.tap(find.text('Inserir Subtarefa'));
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull);
          expect(subtaskParent?.id, tasks.first.id);

          await tester.tap(find.byIcon(Icons.close));
          await tester.pumpAndSettle();
          expect(find.text('20 atividades no período'), findsNothing);
        },
      );
    }

    testWidgets(
      'estado vazio sem tarefas a 360x640 e 1,6x não lança exceção e mantém botão fechar acima da dobra',
      (tester) async {
        const viewport = Size(360, 640);
        final frota = buildFakeFrotaLonga();

        await openModalInSheet(
          tester,
          theme: TaskFlowTheme.light(),
          surfaceSize: viewport,
          textScale: 1.6,
          modal: buildFleetTasksModalForTesting(
            frota: frota,
            tasks: const [],
            startDate: DateTime(2026, 5, 1),
            endDate: DateTime(2026, 5, 31),
          ),
        );

        expect(tester.takeException(), isNull);
        expect(find.text('0 atividades no período'), findsOneWidget);
        expect(find.text('Nenhuma atividade no período'), findsOneWidget);
        expect(
          find.text('${frota.nome} não possui atividades no período selecionado'),
          findsOneWidget,
        );
        expectVisibleAboveFold(tester, find.byIcon(Icons.close), viewport);

        await tester.tap(find.byIcon(Icons.close));
        await tester.pumpAndSettle();
        expect(find.text('Nenhuma atividade no período'), findsNothing);
      },
    );

    testWidgets(
      'cartão no tema Claro sem executor omite separador • e preserva tipo e fallback Executor: —',
      (tester) async {
        const viewport = Size(390, 844);
        final frota = buildFakeFrotaLonga();
        final taskSemExecutor = buildFakeTaskLonga(
          id: 't-sem-executor',
          status: 'PROG',
          tipo: 'INS',
          executor: '',
        );

        await openModalInSheet(
          tester,
          theme: TaskFlowTheme.light(),
          surfaceSize: viewport,
          textScale: 1.6,
          modal: buildFleetTasksModalForTesting(
            frota: frota,
            tasks: [taskSemExecutor],
            startDate: DateTime(2026, 5, 1),
            endDate: DateTime(2026, 5, 31),
          ),
        );

        expect(tester.takeException(), isNull);
        expect(find.text('INS'), findsOneWidget);
        expect(find.textContaining('•'), findsNothing);
        expect(find.text('Executor: '), findsOneWidget);
        expect(find.text('—'), findsOneWidget);
      },
    );
  });

  group('Preservação dos temas Escuro e AXIA', () {
    for (final entry in <String, ThemeData>{
      'Escuro': TaskFlowTheme.dark(),
      'AXIA': TaskFlowTheme.axia(),
    }.entries) {
      testWidgets(
        '_FleetDetailsModal preserva apresentação legada no tema ${entry.key}',
        (tester) async {
          final frota = buildFakeFrotaLonga();

          await openModalInSheet(
            tester,
            theme: entry.value,
            surfaceSize: const Size(1280, 800),
            modal: buildFleetDetailsModalForTesting(frota: frota),
          );

          expect(tester.takeException(), isNull);
          expect(find.byType(CircleAvatar), findsOneWidget);
          expect(find.byIcon(Icons.close), findsNothing);
          expect(find.widgetWithText(ElevatedButton, 'Fechar'), findsOneWidget);
        },
      );

      testWidgets(
        '_FleetTasksModal preserva apresentação legada no tema ${entry.key}',
        (tester) async {
          final frota = buildFakeFrotaLonga();
          final task = buildFakeTaskLonga(id: 't-legacy', status: 'PROG');

          await openModalInSheet(
            tester,
            theme: entry.value,
            surfaceSize: const Size(1280, 800),
            modal: buildFleetTasksModalForTesting(
              frota: frota,
              tasks: [task],
              startDate: DateTime(2026, 5, 1),
              endDate: DateTime(2026, 5, 31),
            ),
          );

          expect(tester.takeException(), isNull);
          expect(find.text('1 atividade no período'), findsOneWidget);
          expect(find.text(task.tarefa), findsOneWidget);
          final closeIcon = tester.widget<IconButton>(
            find.widgetWithIcon(IconButton, Icons.close),
          );
          expect(closeIcon.tooltip, isNull);
        },
      );
    }
  });
}
