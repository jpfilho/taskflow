import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:task2026/design_system/taskflow_design_system.dart';
import 'package:task2026/models/ordem.dart';
import 'package:task2026/services/theme_service.dart';
import 'package:task2026/widgets/ordem_view.dart';

String _formatDateFixture(DateTime date) {
  return '${date.day.toString().padLeft(2, '0')}/${date.month.toString().padLeft(2, '0')}/${date.year}';
}

Color _taskStatusColorFixture(String? status) {
  switch (status?.toUpperCase()) {
    case 'ANDA':
      return Colors.orange;
    case 'CONC':
      return Colors.green;
    case 'PROG':
      return Colors.blue;
    default:
      return Colors.grey;
  }
}

TFStatusSeverity _systemStatusSeverityFixture(String? status) {
  if (status == null) return TFStatusSeverity.neutral;
  final s = status.toUpperCase();
  if (s.contains('ENCE') || s.contains('ENTE') || s.contains('CONC') || s.contains('SCDM')) {
    return TFStatusSeverity.success;
  }
  if (s.contains('EXEC') || s.contains('CAPC')) return TFStatusSeverity.info;
  if (s.contains('ABER')) return TFStatusSeverity.warning;
  if (s.contains('DMNV') || s.contains('ERRD') || s.contains('CANC')) {
    return TFStatusSeverity.danger;
  }
  return TFStatusSeverity.neutral;
}

TFStatusSeverity _taskStatusSeverityFixture(String? status) {
  if (status == null) return TFStatusSeverity.neutral;
  switch (status.toUpperCase()) {
    case 'CONC':
      return TFStatusSeverity.success;
    case 'ANDA':
    case 'EXEC':
    case 'PROG':
      return TFStatusSeverity.info;
    case 'RPAR':
    case 'ABER':
      return TFStatusSeverity.warning;
    default:
      return TFStatusSeverity.neutral;
  }
}

List<Ordem> _buildFixtureOrdens() {
  return [
    Ordem(
      id: 'ord-1',
      ordem: '40009988776655-SUB-NORDESTE-EXT',
      inicioBase: DateTime(2026, 12, 14),
      fimBase: DateTime(2026, 12, 18),
      tolerancia: DateTime(2026, 12, 20),
      tipo: 'YPM1',
      statusSistema: 'ABER CAPC DMNV ERRD SCDM',
      denominacaoLocalInstalacao:
          '04T3.A - Transformador Principal de Potencia Setor Leste 500kV',
      denominacaoObjeto:
          'TRAFO POTENCIA TRIFASICO REGULADOR AUXILIAR UNIDADE NORTE',
      textoBreve:
          'Inspecao dos circuitos de protecao e sinalizacao da Unidade Norte com revisao dos disjuntores do setor oeste e titulo longo operacional',
      localInstalacao: 'SE-DEMO-NORTE-LINHA-001-COMPLEMENTO-LONGO',
      local: 'Unidade Norte de demonstracao - Patio 500kV',
      sala: 'Sala de protecao e controle',
      statusUsuario: 'AGPR',
      codigoSI: '00010001/26H',
      gpm: '210',
      dataImportacao: DateTime(2026, 12, 10),
    ),
    Ordem(
      id: 'ord-2',
      ordem: '400011223344',
      inicioBase: DateTime(2026, 12, 16),
      fimBase: DateTime(2026, 12, 19),
      tolerancia: DateTime(2026, 12, 28),
      tipo: 'CORR',
      statusSistema: 'EXEC',
      denominacaoLocalInstalacao: '02DJ1 - Disjuntor de Linha',
      denominacaoObjeto: 'DISJUNTOR SF6 230KV',
      textoBreve: 'Manutencao corretiva programada no comando do disjuntor',
      localInstalacao: 'SE-DEMO-SUL-LINHA-002',
      local: 'Unidade Sul de demonstracao',
      sala: 'Sala de comando',
      statusUsuario: 'PROG',
      codigoSI: '00010002/26H',
      gpm: '310',
      dataImportacao: DateTime(2026, 12, 11),
    ),
  ];
}

List<Map<String, dynamic>> _buildFixtureVinculos(Ordem ordem) {
  return [
    {
      'vinculo_id': 'vinc-1',
      'vinculado_em': DateTime(2026, 12, 12),
      'ordem': ordem,
      'tarefa': {
        'id': 'atividade-demonstracao',
        'tarefa':
            'Verificacao programada dos circuitos da sala de protecao e sinalizacao completa',
        'status': 'PROG',
      },
    },
  ];
}

class _OrdemCardsAuditHost extends StatelessWidget {
  final List<Ordem> ordens;
  final Map<String, List<Map<String, dynamic>>> programadasByOrdemId;
  final bool enableCreateTask;
  final ValueChanged<String>? onCopy;
  final ValueChanged<Ordem>? onCreateTask;
  final ValueChanged<Ordem>? onLinkTask;
  final ValueChanged<String?>? onOpenTask;

  const _OrdemCardsAuditHost({
    required this.ordens,
    required this.programadasByOrdemId,
    this.enableCreateTask = true,
    this.onCopy,
    this.onCreateTask,
    this.onLinkTask,
    this.onOpenTask,
  });

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: context.tfColors.background,
      body: ListView(
        key: const ValueKey('ordem_audit_list'),
        children: [
          for (final ordem in ordens)
            OrdemCardVisual(
              ordem: ordem,
              isProgramada: programadasByOrdemId.containsKey(ordem.id),
              programadasList: programadasByOrdemId[ordem.id],
              taskStatusColorResolver: _taskStatusColorFixture,
              systemStatusSeverityResolver: _systemStatusSeverityFixture,
              taskStatusSeverityResolver: _taskStatusSeverityFixture,
              formatDate: _formatDateFixture,
              onCopyOrdem: () => onCopy?.call(ordem.ordem),
              onCriarTarefa:
                  enableCreateTask ? () => onCreateTask?.call(ordem) : null,
              onVincularTarefa: () => onLinkTask?.call(ordem),
              onOpenTask: (taskId) => onOpenTask?.call(taskId),
            ),
          Padding(
            padding: const EdgeInsets.all(12),
            child: Align(
              alignment: Alignment.centerLeft,
              child: TextButton(
                key: const ValueKey('abrir_detalhe_auditoria_btn'),
                onPressed: () {
                  final principal = ordens.first;
                  showDialog<void>(
                    context: context,
                    builder: (_) => OrdemDetalhesDialog(
                      ordem: principal,
                      formatDate: _formatDateFixture,
                      onCopyOrdem: () => onCopy?.call(principal.ordem),
                    ),
                  );
                },
                child: const Text('Abrir detalhe para auditoria'),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

Future<void> _pumpAuditHost(
  WidgetTester tester, {
  required Size viewport,
  double textScale = 1.0,
  ThemeData? theme,
  bool enableCreateTask = true,
  ValueChanged<String>? onCopy,
  ValueChanged<Ordem>? onCreateTask,
  ValueChanged<Ordem>? onLinkTask,
  ValueChanged<String?>? onOpenTask,
}) async {
  tester.view.physicalSize = viewport;
  tester.view.devicePixelRatio = 1.0;
  addTearDown(() {
    tester.view.resetPhysicalSize();
    tester.view.resetDevicePixelRatio();
  });

  final ordens = _buildFixtureOrdens();
  final programadas = {
    ordens.first.id: _buildFixtureVinculos(ordens.first),
  };

  await tester.pumpWidget(
    MaterialApp(
      theme: theme ?? TaskFlowTheme.light(),
      builder: (context, child) {
        final media = MediaQuery.of(context);
        return MediaQuery(
          data: media.copyWith(textScaler: TextScaler.linear(textScale)),
          child: child!,
        );
      },
      home: _OrdemCardsAuditHost(
        ordens: ordens,
        programadasByOrdemId: programadas,
        enableCreateTask: enableCreateTask,
        onCopy: onCopy,
        onCreateTask: onCreateTask,
        onLinkTask: onLinkTask,
        onOpenTask: onOpenTask,
      ),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  setUpAll(() {
    TestWidgetsFlutterBinding.ensureInitialized();
  });

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await ThemeService.saveTheme(AppTheme.light);
  });

  group('OrdemCardVisual e OrdemDetalhesDialog (exclusivamente Claro)', () {
    testWidgets(
      '390x844 a 160%: cartão recolhido, expandido sem overflow nas ações, detalhe abre/fecha e rolagem',
      (tester) async {
        String? copiedOrdem;
        Ordem? createdOrdem;
        Ordem? linkedOrdem;
        String? openedTaskId;

        await _pumpAuditHost(
          tester,
          viewport: const Size(390, 844),
          textScale: 1.6,
          enableCreateTask: true,
          onCopy: (v) => copiedOrdem = v,
          onCreateTask: (o) => createdOrdem = o,
          onLinkTask: (o) => linkedOrdem = o,
          onOpenTask: (id) => openedTaskId = id,
        );

        expect(tester.takeException(), isNull);

        // Cartão recolhido: resumo, status, local e tarefa vinculada visíveis
        expect(find.byKey(const ValueKey('ordem_card_ord-1')), findsOneWidget);
        expect(
          find.text('Ordem: 40009988776655-SUB-NORDESTE-EXT'),
          findsOneWidget,
        );
        expect(find.text('ABER CAPC DMNV ERRD SCDM'), findsOneWidget);
        expect(
          find.text('Unidade Norte de demonstracao - Patio 500kV'),
          findsOneWidget,
        );
        expect(find.text('PROG'), findsOneWidget);
        expect(
          find.byKey(const ValueKey('ordem_card_actions_ord-1')),
          findsNothing,
        );

        // Alvo acessível no botão copiar e ação preservada
        final copyBtnFinder = find.byKey(const ValueKey('ordem_card_copy_ord-1'));
        final copySize = tester.getSize(copyBtnFinder);
        expect(copySize.width, greaterThanOrEqualTo(48));
        expect(copySize.height, greaterThanOrEqualTo(48));

        await tester.tap(copyBtnFinder);
        await tester.pump();
        expect(copiedOrdem, '40009988776655-SUB-NORDESTE-EXT');

        // Link da tarefa vinculada no resumo acessível e funcional
        final tarefaLinkFinder = find.byKey(
          const ValueKey('ordem_card_tarefa_link_ord-1'),
        );
        expect(tester.getSize(tarefaLinkFinder).height, greaterThanOrEqualTo(48));
        await tester.tap(tarefaLinkFinder);
        await tester.pump();
        expect(openedTaskId, 'atividade-demonstracao');

        // Expandir cartão (cenário que antes gerava overflow de 72px na Row)
        await tester.tap(find.text('Ordem: 40009988776655-SUB-NORDESTE-EXT'));
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);

        // Dados expandidos, ações existentes em Wrap e tarefas vinculadas preservadas
        expect(find.text('Denominação Local:'), findsOneWidget);
        expect(find.text('Local Instalação:'), findsOneWidget);
        expect(find.text('Tarefas Vinculadas (1)'), findsOneWidget);

        final actionsWrapFinder = find.byKey(
          const ValueKey('ordem_card_actions_ord-1'),
        );
        expect(actionsWrapFinder, findsOneWidget);
        expect(tester.widget(actionsWrapFinder), isA<Wrap>());

        final criarBtnFinder = find.byKey(
          const ValueKey('ordem_card_btn_criar_tarefa_ord-1'),
        );
        final vincularBtnFinder = find.byKey(
          const ValueKey('ordem_card_btn_vincular_ord-1'),
        );

        await tester.ensureVisible(criarBtnFinder);
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);

        expect(tester.getSize(criarBtnFinder).height, greaterThanOrEqualTo(48));
        expect(tester.getSize(vincularBtnFinder).height, greaterThanOrEqualTo(48));

        final criarBtn = tester.widget<ElevatedButton>(criarBtnFinder);
        expect(
          criarBtn.style?.backgroundColor?.resolve(<WidgetState>{}),
          TFPrimitiveColors.green700,
        );
        expect(
          criarBtn.style?.foregroundColor?.resolve(<WidgetState>{}),
          Colors.white,
        );

        await tester.tap(criarBtnFinder);
        await tester.pump();
        expect(createdOrdem?.id, 'ord-1');

        await tester.ensureVisible(vincularBtnFinder);
        await tester.pumpAndSettle();
        await tester.tap(vincularBtnFinder);
        await tester.pump();
        expect(linkedOrdem?.id, 'ord-1');

        // Rolagem até o segundo cartão e botão de abertura do detalhe
        final listScrollable = find.descendant(
          of: find.byKey(const ValueKey('ordem_audit_list')),
          matching: find.byType(Scrollable),
        );
        await tester.scrollUntilVisible(
          find.byKey(const ValueKey('ordem_card_ord-2')),
          240,
          scrollable: listScrollable,
        );
        await tester.pumpAndSettle();
        expect(find.text('Ordem: 400011223344'), findsOneWidget);

        await tester.scrollUntilVisible(
          find.byKey(const ValueKey('abrir_detalhe_auditoria_btn')),
          240,
          scrollable: listScrollable,
        );
        await tester.pumpAndSettle();

        // Abertura e fechamento do diálogo de detalhe a 160%
        await tester.tap(
          find.byKey(const ValueKey('abrir_detalhe_auditoria_btn')),
        );
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);

        expect(
          find.byKey(const ValueKey('ordem_detalhe_dialog_ord-1')),
          findsOneWidget,
        );
        expect(
          find.text('Detalhes da Ordem: 40009988776655-SUB-NORDESTE-EXT'),
          findsOneWidget,
        );
        expect(find.text('Data Importação:'), findsOneWidget);

        final dialogCopyFinder = find.byKey(
          const ValueKey('ordem_detalhe_copy_ord-1'),
        );
        final fecharBtnFinder = find.byKey(
          const ValueKey('ordem_detalhe_fechar_ord-1'),
        );
        expect(tester.getSize(dialogCopyFinder).height, greaterThanOrEqualTo(48));
        expect(tester.getSize(fecharBtnFinder).height, greaterThanOrEqualTo(48));

        await tester.tap(fecharBtnFinder);
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        expect(
          find.byKey(const ValueKey('ordem_detalhe_dialog_ord-1')),
          findsNothing,
        );

        // Voltar ao topo e recolher o primeiro cartão
        await tester.scrollUntilVisible(
          find.text('Ordem: 40009988776655-SUB-NORDESTE-EXT'),
          -240,
          scrollable: listScrollable,
        );
        await tester.pumpAndSettle();
        await tester.ensureVisible(
          find.text('Ordem: 40009988776655-SUB-NORDESTE-EXT'),
        );
        await tester.pumpAndSettle();
        await tester.tap(find.text('Ordem: 40009988776655-SUB-NORDESTE-EXT'));
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        expect(
          find.byKey(const ValueKey('ordem_card_actions_ord-1')),
          findsNothing,
        );
      },
    );

    testWidgets(
      '360x800 a 160%: cartão expandido com Criar Tarefa desabilitado e detalhe sem overflow',
      (tester) async {
        await _pumpAuditHost(
          tester,
          viewport: const Size(360, 800),
          textScale: 1.6,
          enableCreateTask: false,
        );

        expect(tester.takeException(), isNull);

        await tester.tap(find.text('Ordem: 40009988776655-SUB-NORDESTE-EXT'));
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);

        final criarBtnFinder = find.byKey(
          const ValueKey('ordem_card_btn_criar_tarefa_ord-1'),
        );
        await tester.ensureVisible(criarBtnFinder);
        await tester.pumpAndSettle();
        expect(tester.widget<ElevatedButton>(criarBtnFinder).onPressed, isNull);

        final listScrollable = find.descendant(
          of: find.byKey(const ValueKey('ordem_audit_list')),
          matching: find.byType(Scrollable),
        );
        await tester.scrollUntilVisible(
          find.byKey(const ValueKey('abrir_detalhe_auditoria_btn')),
          240,
          scrollable: listScrollable,
        );
        await tester.pumpAndSettle();

        await tester.tap(
          find.byKey(const ValueKey('abrir_detalhe_auditoria_btn')),
        );
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        expect(
          find.byKey(const ValueKey('ordem_detalhe_dialog_ord-1')),
          findsOneWidget,
        );

        await tester.tap(
          find.byKey(const ValueKey('ordem_detalhe_fechar_ord-1')),
        );
        await tester.pumpAndSettle();
        expect(
          find.byKey(const ValueKey('ordem_detalhe_dialog_ord-1')),
          findsNothing,
        );
      },
    );

    testWidgets(
      'Desktop 1280x800: cartão recolhido, expandido e diálogo de detalhe sem overflow',
      (tester) async {
        await _pumpAuditHost(
          tester,
          viewport: const Size(1280, 800),
          textScale: 1.0,
          enableCreateTask: true,
        );

        expect(tester.takeException(), isNull);
        expect(find.byKey(const ValueKey('ordem_card_ord-1')), findsOneWidget);
        expect(find.byKey(const ValueKey('ordem_card_ord-2')), findsOneWidget);

        await tester.tap(find.text('Ordem: 40009988776655-SUB-NORDESTE-EXT'));
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        expect(
          find.byKey(const ValueKey('ordem_card_actions_ord-1')),
          findsOneWidget,
        );
        expect(find.text('Criar Tarefa'), findsOneWidget);
        expect(find.text('Vincular a Tarefa'), findsOneWidget);

        final listScrollable = find.descendant(
          of: find.byKey(const ValueKey('ordem_audit_list')),
          matching: find.byType(Scrollable),
        );
        final abrirDetalheFinder = find.byKey(
          const ValueKey('abrir_detalhe_auditoria_btn'),
        );
        await tester.scrollUntilVisible(
          abrirDetalheFinder,
          240,
          scrollable: listScrollable,
        );
        await tester.pumpAndSettle();
        await tester.ensureVisible(abrirDetalheFinder);
        await tester.pumpAndSettle();
        expect(abrirDetalheFinder.hitTestable(), findsOneWidget);

        await tester.tap(abrirDetalheFinder);
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        expect(
          find.byKey(const ValueKey('ordem_detalhe_dialog_ord-1')),
          findsOneWidget,
        );

        await tester.tap(
          find.byKey(const ValueKey('ordem_detalhe_fechar_ord-1')),
        );
        await tester.pumpAndSettle();
        expect(
          find.byKey(const ValueKey('ordem_detalhe_dialog_ord-1')),
          findsNothing,
        );
      },
    );

    testWidgets(
      'Temas Escuro e AXIA preservam cartão e diálogo legados sem alterações do Claro',
      (tester) async {
        await ThemeService.saveTheme(AppTheme.dark);
        await _pumpAuditHost(
          tester,
          viewport: const Size(1280, 800),
          textScale: 1.0,
          theme: TaskFlowTheme.dark(),
        );
        expect(tester.takeException(), isNull);
        expect(find.byKey(const ValueKey('ordem_card_ord-1')), findsNothing);
        expect(
          find.text('Ordem: 40009988776655-SUB-NORDESTE-EXT'),
          findsOneWidget,
        );

        await tester.tap(
          find.byKey(const ValueKey('abrir_detalhe_auditoria_btn')),
        );
        await tester.pumpAndSettle();
        expect(
          find.byKey(const ValueKey('ordem_detalhe_dialog_ord-1')),
          findsNothing,
        );
        expect(find.byType(AlertDialog), findsOneWidget);
        await tester.tap(find.text('Fechar'));
        await tester.pumpAndSettle();

        await ThemeService.saveTheme(AppTheme.axia);
        await _pumpAuditHost(
          tester,
          viewport: const Size(1280, 800),
          textScale: 1.0,
          theme: TaskFlowTheme.axia(),
        );
        expect(tester.takeException(), isNull);
        expect(find.byKey(const ValueKey('ordem_card_ord-1')), findsNothing);
        expect(
          find.text('Ordem: 40009988776655-SUB-NORDESTE-EXT'),
          findsOneWidget,
        );

        await tester.tap(
          find.byKey(const ValueKey('abrir_detalhe_auditoria_btn')),
        );
        await tester.pumpAndSettle();
        expect(
          find.byKey(const ValueKey('ordem_detalhe_dialog_ord-1')),
          findsNothing,
        );
        expect(find.byType(AlertDialog), findsOneWidget);
        await tester.tap(find.text('Fechar'));
        await tester.pumpAndSettle();

        await ThemeService.saveTheme(AppTheme.light);
      },
    );
  });
}
