import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:task2026/design_system/taskflow_design_system.dart';
import 'package:task2026/features/apoios_operacionais/domain/enums/task_apoio_enums.dart';
import 'package:task2026/features/apoios_operacionais/domain/models/task_apoio_periodo.dart';
import 'package:task2026/features/apoios_operacionais/domain/models/task_apoio_requisito_recurso.dart';
import 'package:task2026/features/apoios_operacionais/domain/models/task_apoio_solicitacao.dart';
import 'package:task2026/features/apoios_operacionais/domain/models/task_apoio_tipo.dart';
import 'package:task2026/features/apoios_operacionais/presentation/widgets/task_apoio_solicitar_dialog.dart';
import 'package:task2026/services/theme_service.dart';

void main() {
  const regionaisFixture = [
    TaskApoioUnidadeOpcao(
      id: 'reg-norte',
      nome: 'Regional Metropolitana Norte',
    ),
    TaskApoioUnidadeOpcao(
      id: 'reg-sul',
      nome: 'Regional Operacional Sul',
    ),
  ];

  const divisoesFixture = [
    TaskApoioUnidadeOpcao(
      id: 'div-norte-manut',
      nome: 'Divisão de Manutenção de Linhas',
      parentId: 'reg-norte',
    ),
    TaskApoioUnidadeOpcao(
      id: 'div-sul-sub',
      nome: 'Divisão de Subestações e Automação',
      parentId: 'reg-sul',
    ),
  ];

  const segmentosFixture = [
    TaskApoioUnidadeOpcao(
      id: 'seg-norte-lt',
      nome: 'Segmento Linha Viva 230kV',
      parentId: 'div-norte-manut',
    ),
    TaskApoioUnidadeOpcao(
      id: 'seg-sul-se',
      nome: 'Segmento Proteção e Controle SE',
      parentId: 'div-sul-sub',
    ),
  ];

  const tiposFixture = [
    TaskApoioTipo(
      id: 'tipo-munck',
      codigo: 'MUNCK',
      nome: 'Caminhão Munck / Guindaste',
      exigeRecursoFrota: true,
    ),
    TaskApoioTipo(
      id: 'tipo-equipe',
      codigo: 'EQUIPE',
      nome: 'Equipe Especializada de Apoio',
      exigeRecursoEquipe: true,
    ),
  ];

  final dataInicioFixture = DateTime(2026, 6, 15, 8, 30);
  final dataFimFixture = DateTime(2026, 6, 15, 17, 0);

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await ThemeService.saveTheme(AppTheme.light);
  });

  tearDown(() async {
    await ThemeService.saveTheme(AppTheme.light);
  });

  Future<void> abrirDialogo(
    WidgetTester tester, {
    required Size surfaceSize,
    required ThemeData theme,
    double textScale = 1.6,
    EdgeInsets viewInsets = EdgeInsets.zero,
    DateTime? dataInicioSugerida,
    DateTime? dataFimSugerida,
    List<TaskApoioUnidadeOpcao> segmentos = segmentosFixture,
    Future<List<TaskApoioUnidadeOpcao>> Function(String divisaoId)?
        onCarregarSegmentosPorDivisao,
    TaskApoioSolicitacao? solicitacaoParaEditar,
    bool isRascunhoPreSalvamento = false,
    void Function(TaskApoioSolicitacao? result)? onResult,
  }) async {
    tester.view.physicalSize = surfaceSize;
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      MaterialApp(
        theme: theme,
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
                  final res = await showDialog<TaskApoioSolicitacao>(
                    context: context,
                    builder: (_) => TaskApoioSolicitarDialog(
                      taskSolicitanteId: 'task-ficticia-01',
                      taskSolicitanteTitulo: 'Inspeção de subestação fictícia',
                      taskSolicitanteOrdem: 'OM-9001',
                      regionalSolicitanteId: 'reg-norte',
                      divisaoSolicitanteId: 'div-norte-manut',
                      segmentoSolicitanteId: 'seg-norte-lt',
                      usuarioSolicitanteId: 'usr-ficticio-01',
                      dataInicioSugerida:
                          dataInicioSugerida ?? dataInicioFixture,
                      dataFimSugerida: dataFimSugerida ?? dataFimFixture,
                      localSugerido: 'Subestação Fictícia Norte',
                      tiposApoio: tiposFixture,
                      regionais: regionaisFixture,
                      divisoes: divisoesFixture,
                      segmentos: segmentos,
                      onCarregarSegmentosPorDivisao:
                          onCarregarSegmentosPorDivisao,
                      solicitacaoParaEditar: solicitacaoParaEditar,
                      isRascunhoPreSalvamento: isRascunhoPreSalvamento,
                    ),
                  );
                  onResult?.call(res);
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

  for (final largura in [360.0, 390.0]) {
    testWidgets(
      'Claro largura local ${largura.toInt()} a texto 1.6 exibe campos essenciais, datas legíveis, Opções adicionais e ações sem overflow',
      (tester) async {
        await abrirDialogo(
          tester,
          surfaceSize: Size(largura, 800),
          theme: TaskFlowTheme.light(),
        );

        expect(tester.takeException(), isNull);
        expect(find.byType(AlertDialog), findsOneWidget);
        expect(find.text('Solicitar Apoio Operacional'), findsOneWidget);

        // Campos essenciais presentes
        expect(find.text('Regional de destino *'), findsOneWidget);
        expect(find.text('Divisão de destino *'), findsOneWidget);
        expect(find.text('Segmento de destino *'), findsOneWidget);
        expect(find.text('Tipo de apoio *'), findsOneWidget);
        expect(find.text('Descrição da necessidade *'), findsOneWidget);

        // Datas completas sem truncamento com ellipsis
        final inicioFinder = find.text('Início: 15/06/2026 08:30');
        final fimFinder = find.text('Fim: 15/06/2026 17:00');
        await tester.ensureVisible(inicioFinder);
        await tester.ensureVisible(fimFinder);
        expect(inicioFinder, findsOneWidget);
        expect(fimFinder, findsOneWidget);
        expect(tester.widget<Text>(inicioFinder).overflow, isNull);
        expect(tester.widget<Text>(fimFinder).overflow, isNull);

        // Criticidade
        await tester.ensureVisible(find.text('Essencial'));
        expect(find.text('Essencial'), findsOneWidget);
        expect(find.text('Complementar'), findsOneWidget);

        // Botões de ação acessíveis (altura >= 44) e dentro da viewport
        final cancelBtn = find.widgetWithText(OutlinedButton, 'Cancelar');
        final confirmBtn = find.widgetWithText(
          FilledButton,
          'Enviar solicitação',
        );
        expect(cancelBtn, findsOneWidget);
        expect(confirmBtn, findsOneWidget);
        expect(tester.getSize(cancelBtn).height, greaterThanOrEqualTo(44));
        expect(tester.getSize(confirmBtn).height, greaterThanOrEqualTo(44));
        expect(tester.getBottomRight(confirmBtn).dy, lessThanOrEqualTo(800));

        // Expandir Opções adicionais abaixo da dobra
        final opcoesToggle = find.text('Opções adicionais (opcional)');
        await tester.ensureVisible(opcoesToggle);
        await tester.tap(opcoesToggle);
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);

        final tipoVeiculo = find.widgetWithText(
          TextFormField,
          'Tipo de veículo / equipamento',
        );
        final qtdField = find.widgetWithText(TextFormField, 'Qtd.');
        await tester.ensureVisible(tipoVeiculo);
        await tester.ensureVisible(qtdField);
        expect(tipoVeiculo, findsOneWidget);
        expect(qtdField, findsOneWidget);

        // No Claro compacto, Tipo de veículo e Qtd. ficam empilhados para preservar leitura
        expect(
          tester.getTopLeft(qtdField).dy,
          greaterThan(tester.getBottomLeft(tipoVeiculo).dy - 1),
        );

        await tester.ensureVisible(
          find.widgetWithText(TextFormField, 'Observações complementares'),
        );
        expect(
          find.widgetWithText(TextFormField, 'Observações complementares'),
          findsOneWidget,
        );
        expect(tester.takeException(), isNull);
      },
    );
  }

  testWidgets(
    'Claro 360 a texto 1.6 com teclado aberto mantém conteúdo rolável e ações acima do teclado',
    (tester) async {
      for (final altura in [800.0, 640.0]) {
        await abrirDialogo(
          tester,
          surfaceSize: Size(360, altura),
          theme: TaskFlowTheme.light(),
          viewInsets: const EdgeInsets.only(bottom: 300),
        );

        expect(tester.takeException(), isNull);

        final cancelBtn = find.widgetWithText(OutlinedButton, 'Cancelar');
        final confirmBtn = find.widgetWithText(
          FilledButton,
          'Enviar solicitação',
        );
        expect(cancelBtn, findsOneWidget);
        expect(confirmBtn, findsOneWidget);

        // Botões permanecem visíveis acima da área do teclado
        expect(
          tester.getBottomRight(confirmBtn).dy,
          lessThanOrEqualTo(altura - 300),
        );

        // Conteúdo abaixo da dobra continua acessível por rolagem
        final opcoesToggle = find.text('Opções adicionais (opcional)');
        await tester.ensureVisible(opcoesToggle);
        await tester.pumpAndSettle();
        expect(opcoesToggle, findsOneWidget);
        expect(tester.takeException(), isNull);

        // Fecha diálogo antes da próxima iteração
        await tester.tap(cancelBtn);
        await tester.pumpAndSettle();
      }
    },
  );

  testWidgets(
    'Preserva hierarquia Regional/Divisão/Segmento com carregamento assíncrono, validação e modelo retornado pelo Navigator',
    (tester) async {
      final divisoesCarregadas = <String>[];
      TaskApoioSolicitacao? resultado;

      await abrirDialogo(
        tester,
        surfaceSize: const Size(360, 800),
        theme: TaskFlowTheme.light(),
        segmentos: const [],
        onCarregarSegmentosPorDivisao: (divisaoId) async {
          divisoesCarregadas.add(divisaoId);
          return segmentosFixture
              .where((s) => s.parentId == divisaoId)
              .toList();
        },
        onResult: (res) => resultado = res,
      );

      expect(divisoesCarregadas, contains('div-norte-manut'));

      // Submeter sem segmento e sem descrição exibe validação e não fecha o diálogo
      await tester.tap(
        find.widgetWithText(FilledButton, 'Enviar solicitação'),
      );
      await tester.pumpAndSettle();
      expect(find.text('Selecione o segmento de destino'), findsOneWidget);
      expect(find.text('Informe o que é necessário'), findsOneWidget);
      expect(resultado, isNull);

      // Troca Regional -> atualiza Divisão -> recarrega Segmentos da nova Divisão
      final regionalDropdown = find
          .byType(DropdownButtonFormField<String>)
          .at(0);
      await tester.ensureVisible(regionalDropdown);
      await tester.tap(regionalDropdown);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Regional Operacional Sul').last);
      await tester.pumpAndSettle();

      expect(divisoesCarregadas, contains('div-sul-sub'));
      expect(find.text('Divisão de Subestações e Automação'), findsOneWidget);

      // Seleciona Segmento da nova Divisão
      final segmentoDropdown = find
          .byType(DropdownButtonFormField<String>)
          .at(2);
      await tester.ensureVisible(segmentoDropdown);
      await tester.tap(segmentoDropdown);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Segmento Proteção e Controle SE').last);
      await tester.pumpAndSettle();

      // Preenche descrição
      final descricaoField = find.widgetWithText(
        TextFormField,
        'Descrição da necessidade *',
      );
      await tester.ensureVisible(descricaoField);
      await tester.enterText(
        descricaoField,
        'Caminhão Munck fictício para manutenção na SE',
      );
      await tester.pump();

      // Alterna criticidade para Complementar
      final complementarChip = find.text('Complementar');
      await tester.ensureVisible(complementarChip);
      await tester.tap(complementarChip);
      await tester.pumpAndSettle();

      // Expande e preenche Opções adicionais
      final opcoesToggle = find.text('Opções adicionais (opcional)');
      await tester.ensureVisible(opcoesToggle);
      await tester.tap(opcoesToggle);
      await tester.pumpAndSettle();

      final tipoVeiculo = find.widgetWithText(
        TextFormField,
        'Tipo de veículo / equipamento',
      );
      await tester.ensureVisible(tipoVeiculo);
      await tester.enterText(tipoVeiculo, 'Caminhão Munck 12t');

      final qtdField = find.widgetWithText(TextFormField, 'Qtd.');
      await tester.ensureVisible(qtdField);
      await tester.enterText(qtdField, '2');

      final capacidadeField = find.widgetWithText(
        TextFormField,
        'Capacidade necessária (ex.: 12t)',
      );
      await tester.ensureVisible(capacidadeField);
      await tester.enterText(capacidadeField, '12t');

      final operadorSwitch = find.text('Necessita operador alocado');
      await tester.ensureVisible(operadorSwitch);
      await tester.tap(operadorSwitch);
      await tester.pumpAndSettle();

      // Confirma envio
      await tester.tap(
        find.widgetWithText(FilledButton, 'Enviar solicitação'),
      );
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
      expect(resultado, isNotNull);
      expect(resultado!.regionalDestinoId, 'reg-sul');
      expect(resultado!.divisaoDestinoId, 'div-sul-sub');
      expect(resultado!.segmentoDestinoId, 'seg-sul-se');
      expect(resultado!.tipoApoioId, 'tipo-munck');
      expect(resultado!.criticidade, TaskApoioCriticidade.complementar);
      expect(
        resultado!.descricao,
        'Caminhão Munck fictício para manutenção na SE',
      );
      expect(resultado!.dataInicioSolicitada, dataInicioFixture.toUtc());
      expect(resultado!.dataFimSolicitada, dataFimFixture.toUtc());
      expect(resultado!.requisitosRecursos, isNotNull);
      expect(resultado!.requisitosRecursos!.tipoVeiculo, 'Caminhão Munck 12t');
      expect(resultado!.requisitosRecursos!.quantidadeVeiculos, 2);
      expect(resultado!.requisitosRecursos!.capacidadeMinima, '12t');
      expect(resultado!.requisitosRecursos!.exigeOperador, isTrue);
      expect(resultado!.requisitosRecursos!.exigeVeiculo, isTrue);
      expect(resultado!.requisitosRecursos!.especificacaoEstruturada, isTrue);
    },
  );

  testWidgets(
    'Validador de datas inválidas traz erro de validação para o topo visível mesmo após rolagem',
    (tester) async {
      TaskApoioSolicitacao? resultado;

      await abrirDialogo(
        tester,
        surfaceSize: const Size(360, 800),
        theme: TaskFlowTheme.light(),
        dataInicioSugerida: DateTime(2026, 6, 16, 14, 0),
        dataFimSugerida: DateTime(2026, 6, 15, 9, 0),
        onResult: (res) => resultado = res,
      );

      // Seleciona segmento e descrição válidos
      final segmentoDropdown = find
          .byType(DropdownButtonFormField<String>)
          .at(2);
      await tester.ensureVisible(segmentoDropdown);
      await tester.tap(segmentoDropdown);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Segmento Linha Viva 230kV').last);
      await tester.pumpAndSettle();

      final descricaoField = find.widgetWithText(
        TextFormField,
        'Descrição da necessidade *',
      );
      await tester.ensureVisible(descricaoField);
      await tester.enterText(
        descricaoField,
        'Necessidade fictícia com intervalo invertido',
      );
      await tester.pump();

      // Rola até o fim do formulário (abaixo da dobra)
      final opcoesToggle = find.text('Opções adicionais (opcional)');
      await tester.ensureVisible(opcoesToggle);
      await tester.tap(opcoesToggle);
      await tester.pumpAndSettle();
      await tester.ensureVisible(
        find.widgetWithText(TextFormField, 'Observações complementares'),
      );
      await tester.pumpAndSettle();

      // Confirma: validador rejeita data fim anterior à data início e rola para exibir o erro
      await tester.tap(
        find.widgetWithText(FilledButton, 'Enviar solicitação'),
      );
      await tester.pumpAndSettle();

      expect(resultado, isNull);
      final erroFinder = find.text(
        'Data fim solicitada não pode ser anterior à data início.',
      );
      expect(erroFinder, findsOneWidget);
      final cancelBtn = find.widgetWithText(OutlinedButton, 'Cancelar');
      expect(tester.getTopLeft(erroFinder).dy, greaterThanOrEqualTo(0));
      expect(
        tester.getBottomLeft(erroFinder).dy,
        lessThanOrEqualTo(tester.getTopLeft(cancelBtn).dy),
      );
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'Cancelar e confirmar respondem ao teclado (Enter e Espaço) em Claro 390 a texto 1.6',
    (tester) async {
      var callbackExecutado = false;
      TaskApoioSolicitacao? resultado;

      await abrirDialogo(
        tester,
        surfaceSize: const Size(390, 800),
        theme: TaskFlowTheme.light(),
        onResult: (res) {
          callbackExecutado = true;
          resultado = res;
        },
      );

      // Aciona Cancelar via foco + Enter
      final cancelBtn = find.widgetWithText(OutlinedButton, 'Cancelar');
      final cancelFocus = Focus.of(
        tester.element(
          find.descendant(of: cancelBtn, matching: find.text('Cancelar')),
        ),
      );
      cancelFocus.requestFocus();
      await tester.pump();
      expect(cancelFocus.hasPrimaryFocus, isTrue);

      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.pumpAndSettle();
      expect(callbackExecutado, isTrue);
      expect(resultado, isNull);
      expect(find.byType(AlertDialog), findsNothing);

      // Reabre com dados preenchidos para confirmar via foco + Espaço
      callbackExecutado = false;
      await abrirDialogo(
        tester,
        surfaceSize: const Size(390, 800),
        theme: TaskFlowTheme.light(),
        solicitacaoParaEditar: TaskApoioSolicitacao(
          id: 'sol-kbd-1',
          idempotencyKey: 'idem-kbd-1',
          taskSolicitanteId: 'task-ficticia-01',
          taskSolicitanteTituloSnapshot: 'Inspeção de subestação fictícia',
          regionalSolicitanteId: 'reg-norte',
          divisaoSolicitanteId: 'div-norte-manut',
          regionalDestinoId: 'reg-norte',
          divisaoDestinoId: 'div-norte-manut',
          segmentoDestinoId: 'seg-norte-lt',
          tipoApoioId: 'tipo-munck',
          descricao: 'Confirmação pelo teclado',
          dataInicioSolicitada: dataInicioFixture.toUtc(),
          dataFimSolicitada: dataFimFixture.toUtc(),
          solicitanteUsuarioId: 'usr-ficticio-01',
        ),
        onResult: (res) {
          callbackExecutado = true;
          resultado = res;
        },
      );

      final confirmBtn = find.widgetWithText(
        FilledButton,
        'Enviar solicitação',
      );
      final confirmFocus = Focus.of(
        tester.element(
          find.descendant(
            of: confirmBtn,
            matching: find.text('Enviar solicitação'),
          ),
        ),
      );
      confirmFocus.requestFocus();
      await tester.pump();
      expect(confirmFocus.hasPrimaryFocus, isTrue);

      await tester.sendKeyEvent(LogicalKeyboardKey.space);
      await tester.pumpAndSettle();
      expect(callbackExecutado, isTrue);
      expect(resultado, isNotNull);
      expect(resultado!.id, 'sol-kbd-1');
      expect(resultado!.descricao, 'Confirmação pelo teclado');
    },
  );

  testWidgets(
    'Preserva modo edição e rascunho pré-salvamento no Claro 360 a texto 1.6',
    (tester) async {
      TaskApoioSolicitacao? resultado;
      final periodoExistente = TaskApoioPeriodo(
        id: 'per-1',
        solicitacaoId: 'sol-edit-1',
        origemPeriodo: TaskApoioOrigemPeriodo.solicitacao,
        dataInicio: dataInicioFixture.toUtc(),
        dataFim: dataFimFixture.toUtc(),
      );

      final editFixture = TaskApoioSolicitacao(
        id: 'sol-edit-1',
        idempotencyKey: 'idem-edit-1',
        taskSolicitanteId: 'task-ficticia-01',
        taskSolicitanteTituloSnapshot: 'Inspeção de subestação fictícia',
        regionalSolicitanteId: 'reg-norte',
        divisaoSolicitanteId: 'div-norte-manut',
        regionalDestinoId: 'reg-norte',
        divisaoDestinoId: 'div-norte-manut',
        segmentoDestinoId: 'seg-norte-lt',
        tipoApoioId: 'tipo-equipe',
        criticidade: TaskApoioCriticidade.complementar,
        prioridade: TaskApoioPrioridade.urgente,
        descricao: 'Edição fictícia preservada',
        locaisAtendimento: 'Local(id: 1, local: Subestação Alfa)',
        dataInicioSolicitada: dataInicioFixture.toUtc(),
        dataFimSolicitada: dataFimFixture.toUtc(),
        solicitanteUsuarioId: 'usr-ficticio-01',
        versao: 3,
        status: TaskApoioStatus.emAnalise,
        periodos: [periodoExistente],
        requisitosRecursos: const TaskApoioRequisitoRecurso(
          tipoVeiculo: 'Cesto Aéreo',
          quantidadeVeiculos: 1,
          exigeVeiculo: true,
          exigeOperador: true,
          especificacaoEstruturada: true,
        ),
      );

      await abrirDialogo(
        tester,
        surfaceSize: const Size(360, 800),
        theme: TaskFlowTheme.light(),
        solicitacaoParaEditar: editFixture,
        isRascunhoPreSalvamento: true,
        onResult: (res) => resultado = res,
      );

      expect(tester.takeException(), isNull);
      expect(find.text('Editar Solicitação de Apoio'), findsOneWidget);
      expect(
        find.text('Rascunho: será enviado após salvar a atividade principal'),
        findsOneWidget,
      );
      expect(
        find.widgetWithText(FilledButton, 'Adicionar rascunho'),
        findsOneWidget,
      );

      await tester.tap(
        find.widgetWithText(FilledButton, 'Adicionar rascunho'),
      );
      await tester.pumpAndSettle();

      expect(resultado, isNotNull);
      expect(resultado!.id, 'sol-edit-1');
      expect(resultado!.idempotencyKey, 'idem-edit-1');
      expect(resultado!.versao, 3);
      expect(resultado!.status, TaskApoioStatus.emAnalise);
      expect(resultado!.syncStatus, TaskApoioSyncStatus.pendenteSync);
      expect(resultado!.prioridade, TaskApoioPrioridade.urgente);
      expect(resultado!.criticidade, TaskApoioCriticidade.complementar);
      expect(resultado!.locaisAtendimento, 'Subestação Alfa');
      expect(resultado!.periodos, hasLength(1));
      expect(resultado!.requisitosRecursos?.tipoVeiculo, 'Cesto Aéreo');
    },
  );

  testWidgets(
    'Preserva layout original em Escuro, AXIA e Claro largo (sem ativar modo compacto Claro)',
    (tester) async {
      // Escuro
      await ThemeService.saveTheme(AppTheme.dark);
      await abrirDialogo(
        tester,
        surfaceSize: const Size(360, 800),
        theme: TaskFlowTheme.dark(),
        textScale: 1.0,
      );
      expect(find.widgetWithText(TFButton, 'Cancelar'), findsOneWidget);
      expect(
        find.widgetWithText(TFButton, 'Enviar solicitação'),
        findsOneWidget,
      );
      expect(
        find.widgetWithText(FilledButton, 'Enviar solicitação'),
        findsNothing,
      );
      final darkDialog = tester.widget<AlertDialog>(find.byType(AlertDialog));
      expect(darkDialog.backgroundColor, isNull);
      expect(
        darkDialog.insetPadding,
        const EdgeInsets.symmetric(horizontal: 16, vertical: 24),
      );
      await tester.tap(find.widgetWithText(TFButton, 'Cancelar'));
      await tester.pumpAndSettle();

      // AXIA
      await ThemeService.saveTheme(AppTheme.axia);
      await abrirDialogo(
        tester,
        surfaceSize: const Size(360, 800),
        theme: TaskFlowTheme.axia(),
        textScale: 1.0,
      );
      expect(find.widgetWithText(TFButton, 'Cancelar'), findsOneWidget);
      expect(
        find.widgetWithText(TFButton, 'Enviar solicitação'),
        findsOneWidget,
      );
      expect(
        find.widgetWithText(FilledButton, 'Enviar solicitação'),
        findsNothing,
      );
      final axiaDialog = tester.widget<AlertDialog>(find.byType(AlertDialog));
      expect(axiaDialog.backgroundColor, isNull);
      await tester.tap(find.widgetWithText(TFButton, 'Cancelar'));
      await tester.pumpAndSettle();

      // Claro largo (>= TFBreakpoints.xs)
      await ThemeService.saveTheme(AppTheme.light);
      await abrirDialogo(
        tester,
        surfaceSize: const Size(800, 800),
        theme: TaskFlowTheme.light(),
        textScale: 1.0,
      );
      expect(find.widgetWithText(TFButton, 'Cancelar'), findsOneWidget);
      expect(
        find.widgetWithText(TFButton, 'Enviar solicitação'),
        findsOneWidget,
      );
      expect(
        find.widgetWithText(FilledButton, 'Enviar solicitação'),
        findsNothing,
      );
    },
  );

  testWidgets(
    'Ativa layout compacto Claro com base na largura local (360) mesmo em viewport larga',
    (tester) async {
      tester.view.physicalSize = const Size(1280, 800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      await ThemeService.saveTheme(AppTheme.light);

      await tester.pumpWidget(
        MaterialApp(
          theme: TaskFlowTheme.light(),
          builder: (context, child) {
            final mq = MediaQuery.of(context);
            return MediaQuery(
              data: mq.copyWith(textScaler: const TextScaler.linear(1.6)),
              child: child!,
            );
          },
          home: Scaffold(
            body: Center(
              child: SizedBox(
                width: 360,
                height: 800,
                child: TaskApoioSolicitarDialog(
                  taskSolicitanteId: 'task-ficticia-02',
                  taskSolicitanteTitulo: 'Atividade fictícia local 360',
                  regionalSolicitanteId: 'reg-norte',
                  divisaoSolicitanteId: 'div-norte-manut',
                  usuarioSolicitanteId: 'usr-ficticio-02',
                  dataInicioSugerida: dataInicioFixture,
                  dataFimSugerida: dataFimFixture,
                  tiposApoio: tiposFixture,
                  regionais: regionaisFixture,
                  divisoes: divisoesFixture,
                  segmentos: segmentosFixture,
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
      expect(find.widgetWithText(OutlinedButton, 'Cancelar'), findsOneWidget);
      expect(
        find.widgetWithText(FilledButton, 'Enviar solicitação'),
        findsOneWidget,
      );
      expect(find.widgetWithText(TFButton, 'Enviar solicitação'), findsNothing);
    },
  );
}
