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
import '../helpers/real_font_loader.dart';

ThemeData _withRealFonts(ThemeData base) => base.copyWith(
      textTheme: base.textTheme.apply(fontFamily: 'Roboto'),
      primaryTextTheme: base.primaryTextTheme.apply(fontFamily: 'Roboto'),
    );

Future<void> _savePng(WidgetTester tester, GlobalKey key, String path) async {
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

Future<GlobalKey> _mount(
  WidgetTester tester, {
  required String id,
  required Widget child,
  int waitMs = 200,
}) async {
  await tester.pumpWidget(const SizedBox.shrink());
  await tester.pump();
  tester.view.devicePixelRatio = 1.0;
  tester.view.physicalSize = const Size(1440, 900);
  final key = GlobalKey(debugLabel: 'rb-$id');
  await tester.pumpWidget(
    MaterialApp(
      key: ValueKey('app-$id'),
      debugShowCheckedModeBanner: false,
      theme: _withRealFonts(TaskFlowTheme.dark()),
      home: RepaintBoundary(key: key, child: Scaffold(body: child)),
    ),
  );
  if (waitMs > 0) {
    await tester.runAsync(() => Future.delayed(Duration(milliseconds: waitMs)));
  }
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 250));
  return key;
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

  final fixtureTask = Task(
    id: 'task-delta-1',
    status: 'PRO',
    regional: 'PI',
    divisao: 'NEPTRFMT',
    locais: const ['TSD', 'TSA'],
    tipo: 'MP',
    tarefa: 'TSD: PMM trafo 05T2/TSD - Substituição de para-raios',
    executores: const ['JOÃO PEDRO', 'MARCOS PAULO'],
    coordenador: 'LEONARDO',
    dataInicio: DateTime(2026, 12, 10, 8, 0),
    dataFim: DateTime(2026, 12, 12, 17, 0),
    precisaSi: true,
  );

  testWidgets('DELTA-1: 4 seletores com EXATAMENTE 2 checkboxes marcados (settled)', (tester) async {
    await tester.runAsync(() async => loadRealTestFonts());
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final selectors = <String, Widget>{
      'nota': NotaSAPSelectionDialog(notas: fixtureNotas, taskTarefa: 'TSD: PMM trafo 05T2/TSD'),
      'ordem': OrdemSelectionDialog(ordens: fixtureOrdens, taskTarefa: 'TSD: PMM trafo 05T2/TSD'),
      'si': SISelectionDialog(sis: fixtureSIs, taskTarefa: 'TSD: PMM trafo 05T2/TSD'),
      'at': ATSelectionDialog(ats: fixtureATs, taskTarefa: 'TSD: PMM trafo 05T2/TSD'),
    };

    for (final s in selectors.entries) {
      final key = await _mount(tester, id: 'delta-${s.key}', child: s.value);
      final boxes = find.byType(Checkbox);
      await tester.tap(boxes.at(1));
      await tester.pumpAndSettle();
      await tester.tap(boxes.at(2));
      await tester.pumpAndSettle();

      // Verifica exatamente 2 checkboxes de linha com value == true (índice 0 é tristate header)
      final rowValues = tester
          .widgetList<Checkbox>(boxes)
          .skip(1)
          .map((c) => c.value)
          .toList();
      expect(
        rowValues.where((v) => v == true).length,
        2,
        reason: 'Esperava 2 checkboxes marcados em ${s.key}, obtido: $rowValues',
      );
      await _savePng(tester, key, '$outDir/r3c_selector_${s.key}_misto_escuro_1440.png');
    }
  });

  testWidgets('DELTA-2: TagSelectorDialog confirma escolha e retorno (NOTA)', (tester) async {
    await tester.runAsync(() async => loadRealTestFonts());
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    Map<String, dynamic>? result;
    await _mount(
      tester,
      id: 'tag-return',
      child: Builder(
        builder: (ctx) => Center(
          child: ElevatedButton(
            onPressed: () async {
              result = await showDialog<Map<String, dynamic>>(
                context: ctx,
                builder: (_) => const TagSelectorDialog(
                  notasDisponiveis: [
                    {'id': 'n-1', 'sala': 'S1', 'label': '100023456', 'descricao': 'Para-raios 74T2'},
                    {'id': 'n-2', 'sala': 'S2', 'label': '100023457', 'descricao': 'Radiador 05T2'},
                  ],
                  ordensDisponiveis: [
                    {'id': 'o-1', 'sala': 'O1', 'label': '400098765', 'descricao': 'Preventiva trafo 05T2'},
                  ],
                ),
              );
            },
            child: const Text('ABRIR_TAG'),
          ),
        ),
      ),
    );
    await tester.tap(find.text('ABRIR_TAG'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('NOTA'));
    await tester.pumpAndSettle();
    final selectButtons = find.descendant(
      of: find.byType(DataTable),
      matching: find.byType(ElevatedButton),
    );
    expect(selectButtons, findsWidgets);
    await tester.tap(selectButtons.first);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Confirmar'));
    await tester.pumpAndSettle();

    expect(result, isNotNull);
    expect(result!['ref_type'], 'NOTA');
    expect(result!['ref_id'], 'n-1');
    expect(result!['ref_label'], '100023456');
  });

  testWidgets('DELTA-3: TaskFormDialog aba Anexos (dentro do form) e SAP preenchido (notasSAPIniciais)', (tester) async {
    await tester.runAsync(() async => loadRealTestFonts());
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final key = await _mount(
      tester,
      id: 'form-delta-sap',
      waitMs: 650,
      child: TaskFormDialog(
        task: fixtureTask,
        startDate: fixtureTask.dataInicio,
        endDate: fixtureTask.dataFim,
        notasSAPIniciais: [fixtureNotas[0], fixtureNotas[1]],
      ),
    );

    // Aba Anexos dentro do formulário
    await tester.tap(find.text('Anexos'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 450));
    await _savePng(tester, key, '$outDir/r3d_form_aba_anexos_escuro_1440.png');

    // Aba SAP -> Notas SAP com vínculos iniciais
    await tester.tap(find.text('SAP'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    await tester.tap(find.text('Notas SAP'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 450));
    expect(find.text('Notas SAP Vinculadas'), findsOneWidget);
    await _savePng(tester, key, '$outDir/r3d_form_sap_notas_preenchido_escuro_1440.png');
  });
}
