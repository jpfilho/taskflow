import 'dart:io';
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:task2026/config/supabase_config.dart';
import 'package:task2026/design_system/taskflow_design_system.dart';
import 'package:task2026/models/at.dart';
import 'package:task2026/models/nota_sap.dart';
import 'package:task2026/models/ordem.dart';
import 'package:task2026/models/si.dart';
import 'package:task2026/models/task.dart';
import 'package:task2026/widgets/at_selection_dialog.dart';
import 'package:task2026/widgets/nota_sap_selection_dialog.dart';
import 'package:task2026/widgets/ordem_selection_dialog.dart';
import 'package:task2026/widgets/si_selection_dialog.dart';
import 'package:task2026/widgets/tag_selector_dialog.dart';
import 'package:task2026/widgets/task_form_dialog.dart';
import 'package:task2026/widgets/task_selection_dialog.dart';
import 'package:task2026/widgets/task_view_dialog.dart';
import '../helpers/real_font_loader.dart';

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
  int settleWaitMs = 450,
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

  // Asserção obrigatória de isolamento de tema antes de qualquer captura.
  final actualBrightness = Theme.of(probeKey.currentContext!).brightness;
  expect(
    actualBrightness,
    expectedBrightness,
    reason: 'Falha de isolamento de tema em $uniqueId',
  );
  return key;
}

Future<void> _selectSapSubTab(WidgetTester tester, String menuLabel) async {
  final sapFinder = find.text('SAP');
  expect(sapFinder, findsOneWidget, reason: 'Aba SAP não encontrada');
  await tester.tap(sapFinder);
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 350));

  final itemFinder = find.text(menuLabel);
  expect(
    itemFinder,
    findsOneWidget,
    reason: 'Item "$menuLabel" do menu SAP não abriu',
  );
  await tester.tap(itemFinder);
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 450));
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

  final fixtureTask = Task(
    id: 'task-r3-1',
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
      id: 'task-r3-2',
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
      id: 'task-r3-3',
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
    Task(
      id: 'task-r3-4',
      status: 'APR',
      regional: 'PI',
      divisao: 'NEPTRFMT',
      locais: const ['TSA'],
      tipo: 'MP',
      tarefa: 'TSA: Revisão do sistema de proteção diferencial 87T',
      executores: const ['BRUNO LIMA', 'FELIPE COSTA'],
      coordenador: 'PATRICIA',
      dataInicio: DateTime(2026, 12, 18, 8, 0),
      dataFim: DateTime(2026, 12, 19, 17, 0),
    ),
  ];

  final fixtureNotas = <NotaSAP>[
    NotaSAP(
      id: 'n-r3-1',
      nota: '100023456',
      tipo: 'NM',
      descricao: 'Substituição de para-raios fase A 74T2',
      local: 'TSD',
      statusUsuario: 'ABER',
    ),
    NotaSAP(
      id: 'n-r3-2',
      nota: '100023457',
      tipo: 'M2',
      descricao: 'Vazamento de óleo isolante no radiador 05T2',
      local: 'TSD',
      statusUsuario: 'PROG',
    ),
    NotaSAP(
      id: 'n-r3-3',
      nota: '100023458',
      tipo: 'M1',
      descricao: 'Ponto quente em grampo terminal seccionadora 29E1',
      local: 'THE',
      statusUsuario: 'ABER',
    ),
    NotaSAP(
      id: 'n-r3-4',
      nota: '100023459',
      tipo: 'NM',
      descricao: 'Inspeção de relé Buchholz transformador 01T1',
      local: 'TSA',
      statusUsuario: 'CONC',
    ),
  ];

  final fixtureOrdens = <Ordem>[
    Ordem(
      id: 'o-r3-1',
      ordem: '400098765',
      tipo: 'YPM1',
      textoBreve: 'Manutenção preventiva transformador 05T2',
      local: 'TSD',
      statusUsuario: 'LIB',
    ),
    Ordem(
      id: 'o-r3-2',
      ordem: '400098766',
      tipo: 'YPM2',
      textoBreve: 'Substituição de buchas 230kV bay T2',
      local: 'TSD',
      statusUsuario: 'ABER',
    ),
    Ordem(
      id: 'o-r3-3',
      ordem: '400098767',
      tipo: 'YPM1',
      textoBreve: 'Termografia e reaperto de conexões pátio 500kV',
      local: 'IMP',
      statusUsuario: 'PROG',
    ),
    Ordem(
      id: 'o-r3-4',
      ordem: '400098768',
      tipo: 'YPM3',
      textoBreve: 'Ensaios de proteção diferencial 87L LT 230kV',
      local: 'THE',
      statusUsuario: 'CONC',
    ),
  ];

  final fixtureSIs = <SI>[
    SI(
      id: 'si-r3-1',
      solicitacao: '00123456/26H',
      tipo: 'P',
      textoBreve: 'Desligamento programado LT 230kV TSD/TSA',
      local: 'TSD',
      statusSistema: 'APROV',
    ),
    SI(
      id: 'si-r3-2',
      solicitacao: '00123457/26H',
      tipo: 'U',
      textoBreve: 'Intervenção emergencial disjuntor 15L1',
      local: 'THE',
      statusSistema: 'EM ANALISE',
    ),
    SI(
      id: 'si-r3-3',
      solicitacao: '00123458/26H',
      tipo: 'P',
      textoBreve: 'Manutenção barramento principal 500kV',
      local: 'IMP',
      statusSistema: 'PROG',
    ),
    SI(
      id: 'si-r3-4',
      solicitacao: '00123459/26H',
      tipo: 'P',
      textoBreve: 'Ensaio funcional relé de distância 21',
      local: 'TSA',
      statusSistema: 'LIB',
    ),
  ];

  final fixtureATs = <AT>[
    AT(
      id: 'at-r3-1',
      autorzTrab: 'AT-2026-0099',
      textoBreve: 'Intervenção no barramento 230kV setor norte',
      local: 'TSD',
      statusSistema: 'LIB',
    ),
    AT(
      id: 'at-r3-2',
      autorzTrab: 'AT-2026-0100',
      textoBreve: 'Substituição de cadeia de isoladores torre 142',
      local: 'THE',
      statusSistema: 'ABER',
    ),
    AT(
      id: 'at-r3-3',
      autorzTrab: 'AT-2026-0101',
      textoBreve: 'Inspeção interna tanque transformador 02T1',
      local: 'IMP',
      statusSistema: 'PROG',
    ),
    AT(
      id: 'at-r3-4',
      autorzTrab: 'AT-2026-0102',
      textoBreve: 'Calibração de TC/TP vão de linha 500kV',
      local: 'TSA',
      statusSistema: 'CONC',
    ),
  ];

  const outDir = 'docs/design/taskflow-design-2.0/live_audit/frente2_r3/renders';

  testWidgets('R3-A: Experimento de larguras FORM-R3-A/B/C/D (700/900/1000/1100px)', (tester) async {
    await tester.runAsync(() async => loadRealTestFonts());
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final widths = <String, double>{
      'a_700': 700,
      'b_900': 900,
      'c_1000': 1000,
      'd_1100': 1100,
    };

    for (final w in widths.entries) {
      for (final sz in <String, Size>{
        '1440': const Size(1440, 900),
        '1366': const Size(1366, 768),
      }.entries) {
        final key = await _mountIsolated(
          tester,
          uniqueId: 'form-${w.key}-${sz.key}',
          theme: TaskFlowTheme.dark(),
          expectedBrightness: Brightness.dark,
          size: sz.value,
          settleWaitMs: 600,
          child: TaskFormDialog(
            task: fixtureTask,
            startDate: fixtureTask.dataInicio,
            endDate: fixtureTask.dataFim,
            maxDesktopWidth: w.value,
          ),
        );

        expect(find.text('Status *'), findsOneWidget);
        expect(find.text('SAP'), findsOneWidget);
        await _savePng(
          tester,
          key,
          '$outDir/r3_width_${w.key}_escuro_${sz.key}.png',
        );
      }
    }
  });

  testWidgets('R3-B: TaskViewDialog (3 temas) com contraste corrigido do botão Fechar', (tester) async {
    await tester.runAsync(() async => loadRealTestFonts());
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final themes = <String, (ThemeData, Brightness)>{
      'claro': (TaskFlowTheme.light(), Brightness.light),
      'escuro': (TaskFlowTheme.dark(), Brightness.dark),
      'axia': (TaskFlowTheme.axia(), Brightness.light),
    };

    for (final entry in themes.entries) {
      final key = await _mountIsolated(
        tester,
        uniqueId: 'view-${entry.key}',
        theme: entry.value.$1,
        expectedBrightness: entry.value.$2,
        size: const Size(1440, 900),
        settleWaitMs: 350,
        child: TaskViewDialog(task: fixtureTask),
      );
      expect(find.text('Fechar'), findsOneWidget);
      await _savePng(
        tester,
        key,
        '$outDir/r3_task_view_${entry.key}_1440.png',
      );
    }
  });

  testWidgets('R3-C: TaskFormDialog Criação e Edição (todas as abas reais, temas isolados e SAP popup)', (tester) async {
    await tester.runAsync(() async => loadRealTestFonts());
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final themes = <String, (ThemeData, Brightness)>{
      'claro': (TaskFlowTheme.light(), Brightness.light),
      'escuro': (TaskFlowTheme.dark(), Brightness.dark),
      'axia': (TaskFlowTheme.axia(), Brightness.light),
    };

    // Criação — Básicas nos 3 temas (1000px padrão)
    for (final entry in themes.entries) {
      final key = await _mountIsolated(
        tester,
        uniqueId: 'create-${entry.key}',
        theme: entry.value.$1,
        expectedBrightness: entry.value.$2,
        size: const Size(1440, 900),
        settleWaitMs: 650,
        child: TaskFormDialog(
          startDate: DateTime(2026, 12, 10),
          endDate: DateTime(2026, 12, 12),
        ),
      );
      expect(find.text('Criar Tarefa'), findsOneWidget);
      expect(find.text('Status *'), findsOneWidget);
      expect(find.text('Selecionar status...'), findsOneWidget);
      await _savePng(
        tester,
        key,
        '$outDir/r3_form_create_basicas_${entry.key}_1440.png',
      );
    }

    // Edição — todas as abas reais em Claro e Escuro
    for (final entry in <String, (ThemeData, Brightness)>{
      'claro': (TaskFlowTheme.light(), Brightness.light),
      'escuro': (TaskFlowTheme.dark(), Brightness.dark),
    }.entries) {
      final key = await _mountIsolated(
        tester,
        uniqueId: 'edit-tabs-${entry.key}',
        theme: entry.value.$1,
        expectedBrightness: entry.value.$2,
        size: const Size(1440, 900),
        settleWaitMs: 650,
        child: TaskFormDialog(
          task: fixtureTask,
          startDate: fixtureTask.dataInicio,
          endDate: fixtureTask.dataFim,
        ),
      );
      expect(find.text('Editar Tarefa'), findsOneWidget);
      expect(find.text('Status *'), findsOneWidget);
      await _savePng(
        tester,
        key,
        '$outDir/r3_form_edit_basicas_${entry.key}_1440.png',
      );

      final tabChecks = <(String label, String slug, String expectedText)>[
        ('Respons.', 'respons', 'Coordenador'),
        ('Frota', 'frota', 'Frota'),
        ('Datas', 'datas', 'Período 1'),
        ('Obs.', 'obs', 'Observações'),
        ('Anexos', 'anexos', 'Anexos'),
      ];
      for (final tab in tabChecks) {
        await tester.tap(find.text(tab.$1));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 450));
        expect(
          find.textContaining(tab.$3),
          findsWidgets,
          reason: 'Conteúdo esperado "${tab.$3}" não apareceu na aba ${tab.$1}',
        );
        await _savePng(
          tester,
          key,
          '$outDir/r3_form_edit_${tab.$2}_${entry.key}_1440.png',
        );
      }

      // Aba Grupo SAP — seleciona realmente "Notas SAP" e "Ordens" no popup!
      await _selectSapSubTab(tester, 'Notas SAP');
      expect(find.text('Notas SAP Vinculadas'), findsOneWidget);
      await _savePng(
        tester,
        key,
        '$outDir/r3_form_edit_sap_notas_${entry.key}_1440.png',
      );

      await _selectSapSubTab(tester, 'Ordens');
      expect(find.textContaining('Ordens'), findsWidgets);
      await _savePng(
        tester,
        key,
        '$outDir/r3_form_edit_sap_ordens_${entry.key}_1440.png',
      );
    }
  });

  testWidgets('R3-D: Os 6 seletores com múltiplos registros reais (Claro e Escuro)', (tester) async {
    await tester.runAsync(() async => loadRealTestFonts());
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    for (final entry in <String, (ThemeData, Brightness)>{
      'claro': (TaskFlowTheme.light(), Brightness.light),
      'escuro': (TaskFlowTheme.dark(), Brightness.dark),
    }.entries) {
      final selectors = <String, Widget>{
        'task': TaskSelectionDialog(
          tasks: fixtureTasks,
          notaSapNumero: '100023456',
        ),
        'nota': NotaSAPSelectionDialog(
          notas: fixtureNotas,
          taskTarefa: 'TSD: PMM trafo 05T2/TSD',
        ),
        'ordem': OrdemSelectionDialog(
          ordens: fixtureOrdens,
          taskTarefa: 'TSD: PMM trafo 05T2/TSD',
        ),
        'si': SISelectionDialog(
          sis: fixtureSIs,
          taskTarefa: 'TSD: PMM trafo 05T2/TSD',
        ),
        'at': ATSelectionDialog(
          ats: fixtureATs,
          taskTarefa: 'TSD: PMM trafo 05T2/TSD',
        ),
        'tag': const TagSelectorDialog(
          notasDisponiveis: [
            {
              'id': 'n-1',
              'sala': 'S1',
              'label': '100023456',
              'descricao': 'Substituição de para-raios 74T2',
            },
            {
              'id': 'n-2',
              'sala': 'S2',
              'label': '100023457',
              'descricao': 'Vazamento de óleo no radiador 05T2',
            },
            {
              'id': 'n-3',
              'sala': 'S3',
              'label': '100023458',
              'descricao': 'Ponto quente seccionadora 29E1',
            },
          ],
          ordensDisponiveis: [
            {
              'id': 'o-1',
              'sala': 'O1',
              'label': '400098765',
              'descricao': 'Preventiva trafo 05T2',
            },
          ],
        ),
      };

      for (final sel in selectors.entries) {
        final key = await _mountIsolated(
          tester,
          uniqueId: 'sel-${sel.key}-${entry.key}',
          theme: entry.value.$1,
          expectedBrightness: entry.value.$2,
          size: const Size(1440, 900),
          settleWaitMs: 250,
          child: sel.value,
        );
        expect(find.text('Cancelar'), findsOneWidget);
        final firstCheckbox = find.byType(Checkbox);
        if (firstCheckbox.evaluate().isNotEmpty) {
          await tester.tap(firstCheckbox.first);
          await tester.pump();
          await tester.pump(const Duration(milliseconds: 200));
        }
        await _savePng(
          tester,
          key,
          '$outDir/r3_selector_${sel.key}_${entry.key}_1440.png',
        );
      }
    }
  });
}
