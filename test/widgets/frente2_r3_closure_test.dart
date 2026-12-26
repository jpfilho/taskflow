import 'dart:io';
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:task2026/config/supabase_config.dart';
import 'package:task2026/design_system/taskflow_design_system.dart';
import 'package:task2026/models/anexo.dart';
import 'package:task2026/models/at.dart';
import 'package:task2026/models/nota_sap.dart';
import 'package:task2026/models/ordem.dart';
import 'package:task2026/models/si.dart';
import 'package:task2026/models/task.dart';
import 'package:task2026/services/anexo_service.dart';
import 'package:task2026/widgets/anexos_section.dart';
import 'package:task2026/widgets/at_selection_dialog.dart';
import 'package:task2026/widgets/nota_sap_selection_dialog.dart';
import 'package:task2026/widgets/ordem_selection_dialog.dart';
import 'package:task2026/widgets/si_selection_dialog.dart';
import 'package:task2026/widgets/tag_selector_dialog.dart';
import 'package:task2026/widgets/task_form_dialog.dart';
import 'package:task2026/widgets/task_selection_dialog.dart';
import 'package:task2026/widgets/task_view_dialog.dart';
import '../helpers/real_font_loader.dart';

class _FakeAnexoService implements AnexoService {
  _FakeAnexoService({this.anexos = const [], this.error});

  final List<Anexo> anexos;
  final Object? error;

  @override
  Future<List<Anexo>> getAnexosByTaskId(
    String taskId, {
    bool propagarFalha = false,
  }) async {
    if (error != null) throw error!;
    return anexos;
  }

  @override
  String getPublicUrl(Anexo anexo) => '';

  @override
  Future<List<Anexo>> getAnexosByTask(String taskId) async {
    if (error != null) throw error!;
    return anexos;
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

ThemeData _withRealFonts(ThemeData base) {
  return base.copyWith(
    textTheme: base.textTheme.apply(fontFamily: 'Roboto'),
    primaryTextTheme: base.primaryTextTheme.apply(fontFamily: 'Roboto'),
  );
}

Future<void> _savePng(
  WidgetTester tester,
  GlobalKey key,
  String path,
) async {
  await tester.runAsync(() async {
    final boundary =
        key.currentContext!.findRenderObject() as RenderRepaintBoundary;
    final image = await boundary.toImage(pixelRatio: 1.0);
    final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
    final f = File(path);
    f.parent.createSync(recursive: true);
    await f.writeAsBytes(bytes!.buffer.asUint8List());
  });
}

Future<GlobalKey> _mountIsolated(
  WidgetTester tester, {
  required String uniqueId,
  required ThemeData theme,
  required Brightness expectedBrightness,
  required Size size,
  required Widget child,
  double textScale = 1.0,
  int settleWaitMs = 350,
}) async {
  await tester.pumpWidget(const SizedBox.shrink());
  await tester.pump();
  tester.view.devicePixelRatio = 1.0;
  tester.view.physicalSize = size;

  final key = GlobalKey(debugLabel: 'rb-$uniqueId');
  final probeKey = GlobalKey(debugLabel: 'probe-$uniqueId');

  await tester.pumpWidget(
    MaterialApp(
      key: ValueKey('app-$uniqueId'),
      debugShowCheckedModeBanner: false,
      theme: _withRealFonts(theme),
      builder: (context, widget) => MediaQuery(
        data: MediaQuery.of(context).copyWith(
          textScaler: TextScaler.linear(textScale),
        ),
        child: widget!,
      ),
      home: RepaintBoundary(
        key: key,
        child: Scaffold(
          body: Builder(
            key: probeKey,
            builder: (ctx) => child,
          ),
        ),
      ),
    ),
  );
  if (settleWaitMs > 0) {
    await tester.runAsync(
      () => Future.delayed(Duration(milliseconds: settleWaitMs)),
    );
  }
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 250));
  expect(Theme.of(probeKey.currentContext!).brightness, expectedBrightness);
  return key;
}

Future<void> _selectSapSubTab(
  WidgetTester tester,
  String menuLabel,
  String expectedTitle,
) async {
  await tester.tap(find.text('SAP'));
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 300));
  await tester.tap(find.text(menuLabel));
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 400));
  expect(
    find.textContaining(expectedTitle),
    findsWidgets,
    reason: 'Título exclusivo "$expectedTitle" não encontrado em SAP -> $menuLabel',
  );
}

void main() {
  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    SharedPreferences.setMockInitialValues({});
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
      const MethodChannel('com.llfbandit.app_links/events'),
      (call) async => null,
    );
    try {
      await SupabaseConfig.initialize();
    } catch (_) {}
  });

  const outDir = 'docs/design/taskflow-design-2.0/live_audit/frente2_r3/renders';

  final fixtureTask = Task(
    id: 'task-r3c-1',
    status: 'PRO',
    regional: 'PI',
    divisao: 'NEPTRFMT',
    locais: const ['TSD', 'TSA'],
    tipo: 'MP',
    tarefa: 'TSD: PMM trafo 05T2/TSD - Substituição de para-raios e inspeção',
    executores: const ['JOÃO PEDRO', 'MARCOS PAULO', 'CARLOS EDUARDO'],
    coordenador: 'LEONARDO',
    dataInicio: DateTime(2026, 12, 10, 8, 0),
    dataFim: DateTime(2026, 12, 12, 17, 0),
    horasPrevistas: 24.0,
    horasExecutadas: 16.5,
    observacoes:
        'Ensaio dielétrico, medição de resistência de isolamento e inspeção termográfica pós-manutenção no barramento 230kV.',
    precisaSi: true,
    ganttSegments: [
      GanttSegment(
        dataInicio: DateTime(2026, 12, 10, 8, 0),
        dataFim: DateTime(2026, 12, 10, 12, 0),
        label: 'Deslocamento',
        tipo: 'MP',
        tipoPeriodo: 'DESLOCAMENTO',
      ),
      GanttSegment(
        dataInicio: DateTime(2026, 12, 10, 13, 0),
        dataFim: DateTime(2026, 12, 11, 17, 0),
        label: 'Execução',
        tipo: 'MP',
        tipoPeriodo: 'EXECUCAO',
      ),
      GanttSegment(
        dataInicio: DateTime(2026, 12, 12, 8, 0),
        dataFim: DateTime(2026, 12, 12, 17, 0),
        label: 'Planejamento',
        tipo: 'MP',
        tipoPeriodo: 'PLANEJAMENTO',
      ),
    ],
  );

  final fixtureTasks = <Task>[
    fixtureTask,
    Task(
      id: 'task-r3c-2',
      status: 'EXE',
      regional: 'PI',
      divisao: 'NEPTRFMT',
      locais: const ['THE'],
      tipo: 'MC',
      tarefa: 'THE: Correção de ponto quente em seccionadora 230kV',
      executores: const ['ANA CLARA', 'RAFAEL SOUZA'],
      coordenador: 'MARIANA',
      dataInicio: DateTime(2026, 12, 14, 8, 0),
      dataFim: DateTime(2026, 12, 14, 17, 0),
    ),
    Task(
      id: 'task-r3c-3',
      status: 'CON',
      regional: 'MA',
      divisao: 'NEPTRFMT',
      locais: const ['IMP'],
      tipo: 'IN',
      tarefa: 'IMP: Inspeção termográfica periódica pátio 500kV',
      executores: const ['LUCAS ALMEIDA'],
      coordenador: 'LEONARDO',
      dataInicio: DateTime(2026, 12, 15, 8, 0),
      dataFim: DateTime(2026, 12, 16, 17, 0),
    ),
  ];

  final fixtureNotas = <NotaSAP>[
    NotaSAP(id: 'n1', nota: '100023456', tipo: 'NM', descricao: 'Substituição de para-raios fase A 74T2', local: 'TSD', statusUsuario: 'ABER'),
    NotaSAP(id: 'n2', nota: '100023457', tipo: 'M2', descricao: 'Vazamento de óleo isolante no radiador 05T2', local: 'TSD', statusUsuario: 'PROG'),
    NotaSAP(id: 'n3', nota: '100023458', tipo: 'M1', descricao: 'Ponto quente em grampo terminal seccionadora 29E1', local: 'THE', statusUsuario: 'ABER'),
    NotaSAP(id: 'n4', nota: '100023459', tipo: 'NM', descricao: 'Inspeção de relé Buchholz transformador 01T1', local: 'TSA', statusUsuario: 'CONC'),
  ];

  final fixtureOrdens = <Ordem>[
    Ordem(id: 'o1', ordem: '400098765', tipo: 'YPM1', textoBreve: 'Manutenção preventiva transformador 05T2', local: 'TSD', statusUsuario: 'LIB'),
    Ordem(id: 'o2', ordem: '400098766', tipo: 'YPM2', textoBreve: 'Substituição de buchas 230kV bay T2', local: 'TSD', statusUsuario: 'ABER'),
    Ordem(id: 'o3', ordem: '400098767', tipo: 'YPM1', textoBreve: 'Termografia e reaperto de conexões pátio 500kV', local: 'IMP', statusUsuario: 'PROG'),
    Ordem(id: 'o4', ordem: '400098768', tipo: 'YPM3', textoBreve: 'Ensaios de proteção diferencial 87L LT 230kV', local: 'THE', statusUsuario: 'CONC'),
  ];

  final fixtureSIs = <SI>[
    SI(id: 'si1', solicitacao: '00123456/26H', tipo: 'P', textoBreve: 'Desligamento programado LT 230kV TSD/TSA', local: 'TSD', statusSistema: 'APROV'),
    SI(id: 'si2', solicitacao: '00123457/26H', tipo: 'U', textoBreve: 'Intervenção emergencial disjuntor 15L1', local: 'THE', statusSistema: 'EM ANALISE'),
    SI(id: 'si3', solicitacao: '00123458/26H', tipo: 'P', textoBreve: 'Manutenção barramento principal 500kV', local: 'IMP', statusSistema: 'PROG'),
    SI(id: 'si4', solicitacao: '00123459/26H', tipo: 'P', textoBreve: 'Ensaio funcional relé de distância 21', local: 'TSA', statusSistema: 'LIB'),
  ];

  final fixtureATs = <AT>[
    AT(id: 'at1', autorzTrab: 'AT-2026-0099', textoBreve: 'Intervenção no barramento 230kV setor norte', local: 'TSD', statusSistema: 'LIB'),
    AT(id: 'at2', autorzTrab: 'AT-2026-0100', textoBreve: 'Substituição de cadeia de isoladores torre 142', local: 'THE', statusSistema: 'ABER'),
    AT(id: 'at3', autorzTrab: 'AT-2026-0101', textoBreve: 'Inspeção interna tanque transformador 02T1', local: 'IMP', statusSistema: 'PROG'),
    AT(id: 'at4', autorzTrab: 'AT-2026-0102', textoBreve: 'Calibração de TC/TP vão de linha 500kV', local: 'TSA', statusSistema: 'CONC'),
  ];

  testWidgets('R3C-1: AnexosSection determinístico (vazio, preenchido e erro) sem spinner', (tester) async {
    await tester.runAsync(() async => loadRealTestFonts());
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final cases = <String, _FakeAnexoService>{
      'vazio': _FakeAnexoService(anexos: const []),
      'preenchido': _FakeAnexoService(
        anexos: [
          Anexo(
            id: 'ax-1',
            taskId: 'task-r3c-1',
            nomeArquivo: 'relatorio_termografia_05T2.pdf',
            tipoArquivo: 'documento',
            caminhoArquivo: 'tasks/task-r3c-1/relatorio_termografia_05T2.pdf',
            tamanhoBytes: 452100,
          ),
          Anexo(
            id: 'ax-2',
            taskId: 'task-r3c-1',
            nomeArquivo: 'planilha_ensaios_74T2.xlsx',
            tipoArquivo: 'documento',
            caminhoArquivo: 'tasks/task-r3c-1/planilha_ensaios_74T2.xlsx',
            tamanhoBytes: 1284000,
          ),
        ],
      ),
      'erro': _FakeAnexoService(error: Exception('Falha simulada ao carregar anexos')),
    };

    for (final c in cases.entries) {
      final key = await _mountIsolated(
        tester,
        uniqueId: 'anexos-${c.key}',
        theme: TaskFlowTheme.dark(),
        expectedBrightness: Brightness.dark,
        size: const Size(1440, 900),
        settleWaitMs: 150,
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: AnexosSection(
            taskId: 'task-r3c-1',
            isEditing: true,
            anexoService: c.value,
          ),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      expect(
        find.byType(CircularProgressIndicator),
        findsNothing,
        reason: 'Spinner não pode estar presente em Anexos (${c.key})',
      );
      if (c.key == 'preenchido') {
        expect(find.text('relatorio_termografia_05T2.pdf'), findsWidgets);
        expect(find.text('planilha_ensaios_74T2.xlsx'), findsWidgets);
      } else if (c.key == 'erro') {
        expect(find.textContaining('Erro ao carregar anexos'), findsOneWidget);
      } else {
        expect(find.text('Nenhum arquivo anexado'), findsOneWidget);
      }
      await _savePng(tester, key, '$outDir/r3c_anexos_${c.key}_escuro_1440.png');
    }
  });

  testWidgets('R3C-2: TaskSelectionDialog via Radio<Task> valida contador, botão e retorno', (tester) async {
    await tester.runAsync(() async => loadRealTestFonts());
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    // 1) Render direto para capturar PNG nítido do Radio<Task> selecionado
    final directKey = await _mountIsolated(
      tester,
      uniqueId: 'task-radio-direct',
      theme: TaskFlowTheme.dark(),
      expectedBrightness: Brightness.dark,
      size: const Size(1440, 900),
      settleWaitMs: 200,
      child: TaskSelectionDialog(
        tasks: fixtureTasks,
        notaSapNumero: '100023456',
      ),
    );
    expect(find.textContaining('0 tarefas selecionadas'), findsOneWidget);
    await tester.tap(find.byType(Radio<Task>).first);
    await tester.pumpAndSettle();
    expect(find.textContaining('1 tarefa'), findsWidgets);
    await _savePng(tester, directKey, '$outDir/r3c_selector_task_radio_escuro_1440.png');

    // 2) Valida retorno real via showDialog<Task>
    Task? returnedTask;
    await _mountIsolated(
      tester,
      uniqueId: 'task-radio',
      theme: TaskFlowTheme.dark(),
      expectedBrightness: Brightness.dark,
      size: const Size(1440, 900),
      settleWaitMs: 100,
      child: Builder(
        builder: (ctx) => Center(
          child: ElevatedButton(
            onPressed: () async {
              returnedTask = await showDialog<Task>(
                context: ctx,
                builder: (_) => TaskSelectionDialog(
                  tasks: fixtureTasks,
                  notaSapNumero: '100023456',
                ),
              );
            },
            child: const Text('ABRIR'),
          ),
        ),
      ),
    );
    await tester.tap(find.text('ABRIR'));
    await tester.pumpAndSettle();
    await tester.tap(find.byType(Radio<Task>).first);
    await tester.pumpAndSettle();
    final btn = tester.widget<ElevatedButton>(
      find.widgetWithText(ElevatedButton, 'Vincular Selecionados'),
    );
    expect(btn.onPressed, isNotNull);
    await tester.tap(find.text('Vincular Selecionados'));
    await tester.pumpAndSettle();
    expect(returnedTask, isNotNull);
  });

  testWidgets('R3C-3: Seletores Checkbox misto (2 marcados / 2 desmarcados) + Tag GERAL/NOTA/ORDEM', (tester) async {
    await tester.runAsync(() async => loadRealTestFonts());
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final checkboxSelectors = <String, Widget>{
      'nota': NotaSAPSelectionDialog(notas: fixtureNotas, taskTarefa: 'TSD: PMM trafo 05T2/TSD'),
      'ordem': OrdemSelectionDialog(ordens: fixtureOrdens, taskTarefa: 'TSD: PMM trafo 05T2/TSD'),
      'si': SISelectionDialog(sis: fixtureSIs, taskTarefa: 'TSD: PMM trafo 05T2/TSD'),
      'at': ATSelectionDialog(ats: fixtureATs, taskTarefa: 'TSD: PMM trafo 05T2/TSD'),
    };

    for (final s in checkboxSelectors.entries) {
      final key = await _mountIsolated(
        tester,
        uniqueId: 'mixed-${s.key}',
        theme: TaskFlowTheme.dark(),
        expectedBrightness: Brightness.dark,
        size: const Size(1440, 900),
        settleWaitMs: 200,
        child: s.value,
      );
      final boxes = find.byType(Checkbox);
      // Índice 0 é "selecionar todos"; marca apenas linhas 1 e 2 (misto!).
      expect(boxes.evaluate().length, greaterThanOrEqualTo(5));
      await tester.tap(boxes.at(1));
      await tester.pump();
      await tester.tap(boxes.at(2));
      await tester.pump(const Duration(milliseconds: 200));
      expect(find.textContaining('(2)'), findsWidgets);
      await _savePng(tester, key, '$outDir/r3c_selector_${s.key}_misto_escuro_1440.png');
    }

    // TagSelectorDialog: GERAL, NOTA e ORDEM
    for (final tagMode in <String>['GERAL', 'NOTA', 'ORDEM']) {
      final key = await _mountIsolated(
        tester,
        uniqueId: 'tag-$tagMode',
        theme: TaskFlowTheme.dark(),
        expectedBrightness: Brightness.dark,
        size: const Size(1440, 900),
        settleWaitMs: 200,
        child: const TagSelectorDialog(
          notasDisponiveis: [
            {'id': 'n-1', 'sala': 'S1', 'label': '100023456', 'descricao': 'Para-raios 74T2'},
            {'id': 'n-2', 'sala': 'S2', 'label': '100023457', 'descricao': 'Radiador 05T2'},
          ],
          ordensDisponiveis: [
            {'id': 'o-1', 'sala': 'O1', 'label': '400098765', 'descricao': 'Preventiva trafo 05T2'},
          ],
        ),
      );
      if (tagMode != 'GERAL') {
        await tester.tap(find.text(tagMode));
        await tester.pump(const Duration(milliseconds: 250));
      }
      await _savePng(
        tester,
        key,
        '$outDir/r3c_selector_tag_${tagMode.toLowerCase()}_escuro_1440.png',
      );
    }
  });

  testWidgets('R3C-4: Subabas SAP (Notas/Ordens/SIs/ATs), AXIA Planejamento, 1920x1080 e 1366x768 zoom 125%', (tester) async {
    await tester.runAsync(() async => loadRealTestFonts());
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    // Subabas SAP no TaskFormDialog (1000 px)
    final sapKey = await _mountIsolated(
      tester,
      uniqueId: 'sap-all',
      theme: TaskFlowTheme.dark(),
      expectedBrightness: Brightness.dark,
      size: const Size(1440, 900),
      settleWaitMs: 600,
      child: TaskFormDialog(
        task: fixtureTask,
        startDate: fixtureTask.dataInicio,
        endDate: fixtureTask.dataFim,
      ),
    );
    await _selectSapSubTab(tester, 'Notas SAP', 'Notas SAP Vinculadas');
    await _savePng(tester, sapKey, '$outDir/r3c_form_edit_sap_notas_escuro_1440.png');
    await _selectSapSubTab(tester, 'Ordens', 'Ordens Vinculadas');
    await _savePng(tester, sapKey, '$outDir/r3c_form_edit_sap_ordens_escuro_1440.png');
    await _selectSapSubTab(tester, 'SIs', 'SIs');
    await _savePng(tester, sapKey, '$outDir/r3c_form_edit_sap_sis_escuro_1440.png');
    await _selectSapSubTab(tester, 'ATs', 'ATs');
    await _savePng(tester, sapKey, '$outDir/r3c_form_edit_sap_ats_escuro_1440.png');

    // TaskViewDialog AXIA (badge Planejamento com contraste >= 4.5:1)
    final axiaViewKey = await _mountIsolated(
      tester,
      uniqueId: 'view-axia',
      theme: TaskFlowTheme.axia(),
      expectedBrightness: Brightness.light,
      size: const Size(1440, 900),
      settleWaitMs: 300,
      child: TaskViewDialog(task: fixtureTask),
    );
    expect(find.text('Planejamento'), findsWidgets);
    await _savePng(tester, axiaViewKey, '$outDir/r3c_task_view_axia_1440.png');

    // 1920x1080
    final k1920 = await _mountIsolated(
      tester,
      uniqueId: 'form-1920',
      theme: TaskFlowTheme.dark(),
      expectedBrightness: Brightness.dark,
      size: const Size(1920, 1080),
      settleWaitMs: 600,
      child: TaskFormDialog(
        task: fixtureTask,
        startDate: fixtureTask.dataInicio,
        endDate: fixtureTask.dataFim,
      ),
    );
    await _savePng(tester, k1920, '$outDir/r3c_form_edit_basicas_escuro_1920.png');

    // 1366x768 com zoom 125% (claro e escuro) + alcance de Apoios Operacionais
    for (final entry in <String, (ThemeData, Brightness)>{
      'claro': (TaskFlowTheme.light(), Brightness.light),
      'escuro': (TaskFlowTheme.dark(), Brightness.dark),
    }.entries) {
      final zk = await _mountIsolated(
        tester,
        uniqueId: 'zoom125-${entry.key}',
        theme: entry.value.$1,
        expectedBrightness: entry.value.$2,
        size: const Size(1366, 768),
        textScale: 1.25,
        settleWaitMs: 600,
        child: TaskFormDialog(
          startDate: DateTime(2026, 12, 10),
          endDate: DateTime(2026, 12, 12),
        ),
      );
      expect(find.text('Apoios Operacionais (opcional)'), findsOneWidget);
      await tester.ensureVisible(find.text('Apoios Operacionais (opcional)'));
      await tester.pump(const Duration(milliseconds: 250));
      await _savePng(
        tester,
        zk,
        '$outDir/r3c_form_create_basicas_1366_zoom125_${entry.key}.png',
      );
    }
  });
}
