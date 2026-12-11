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
    id: 'task-r2-1',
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
    horasPrevistas: 18.5,
    horasExecutadas: 12.0,
    observacoes: 'Ensaio dielétrico e inspeção termográfica pós-manutenção.',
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
        dataFim: DateTime(2026, 12, 12, 17, 0),
        label: 'Execução',
        tipo: 'MP',
        tipoPeriodo: 'EXECUCAO',
      ),
    ],
  );

  final fixtureNota = NotaSAP(
    id: 'n-r2-1',
    nota: '100023456',
    tipo: 'NM',
    descricao: 'Substituição de para-raios 74T2',
    local: 'TSD',
    statusUsuario: 'ABER',
  );
  final fixtureOrdem = Ordem(
    id: 'o-r2-1',
    ordem: '400098765',
    tipo: 'YPM1',
    textoBreve: 'Manutenção preventiva transformador 05T2',
    local: 'TSD',
    statusUsuario: 'LIB',
  );
  final fixtureSI = SI(
    id: 'si-r2-1',
    solicitacao: '00123456/26H',
    tipo: 'P',
    textoBreve: 'Desligamento programado LT 230kV',
    local: 'TSD',
    statusSistema: 'APROV',
  );
  final fixtureAT = AT(
    id: 'at-r2-1',
    autorzTrab: 'AT-2026-0099',
    textoBreve: 'Intervenção no barramento 230kV',
    local: 'TSD',
    statusSistema: 'LIB',
  );

  const outDir = 'docs/design/taskflow-design-2.0/live_audit/frente2/renders';

  testWidgets('Gerar renders R2 com fonte real de TaskViewDialog e TaskFormDialog (Criação, Edição, todas as abas, 3 temas e resoluções)', (tester) async {
    await tester.runAsync(() async => loadRealTestFonts());
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    tester.view.devicePixelRatio = 1.0;

    // 1. TaskViewDialog completo nos 3 temas (1440x900)
    for (final entry in <String, ThemeData>{
      'claro': TaskFlowTheme.light(),
      'escuro': TaskFlowTheme.dark(),
      'axia': TaskFlowTheme.axia(),
    }.entries) {
      tester.view.physicalSize = const Size(1440, 900);
      final key = GlobalKey();
      await tester.pumpWidget(
        MaterialApp(
          debugShowCheckedModeBanner: false,
          theme: _withRealFonts(entry.value),
          home: RepaintBoundary(
            key: key,
            child: Scaffold(
              body: TaskViewDialog(task: fixtureTask),
            ),
          ),
        ),
      );
      await tester.pump(const Duration(milliseconds: 350));
      await _savePng(tester, key, '$outDir/r2_task_view_${entry.key}_1440.png');
    }

    // 2. TaskFormDialog — Criação (Básicas) nos 3 temas (1440x900)
    for (final entry in <String, ThemeData>{
      'claro': TaskFlowTheme.light(),
      'escuro': TaskFlowTheme.dark(),
      'axia': TaskFlowTheme.axia(),
    }.entries) {
      tester.view.physicalSize = const Size(1440, 900);
      final key = GlobalKey();
      await tester.pumpWidget(
        MaterialApp(
          debugShowCheckedModeBanner: false,
          theme: _withRealFonts(entry.value),
          home: RepaintBoundary(
            key: key,
            child: Scaffold(
              body: TaskFormDialog(
                startDate: DateTime(2026, 12, 10),
                endDate: DateTime(2026, 12, 12),
              ),
            ),
          ),
        ),
      );
      await tester.runAsync(() => Future.delayed(const Duration(milliseconds: 900)));
      await tester.pump();
      await _savePng(tester, key, '$outDir/r2_form_create_basicas_${entry.key}_1440.png');
    }

    // 3. TaskFormDialog — Edição: todas as abas no Tema Escuro e Tema Claro (1440x900) + Responsividade (1366x768 e 1920x1080)
    for (final themeEntry in <String, ThemeData>{
      'claro': TaskFlowTheme.light(),
      'escuro': TaskFlowTheme.dark(),
    }.entries) {
      tester.view.physicalSize = const Size(1440, 900);
      final key = GlobalKey();
      await tester.pumpWidget(
        MaterialApp(
          debugShowCheckedModeBanner: false,
          theme: _withRealFonts(themeEntry.value),
          home: RepaintBoundary(
            key: key,
            child: Scaffold(
              body: TaskFormDialog(
                task: fixtureTask,
                startDate: fixtureTask.dataInicio,
                endDate: fixtureTask.dataFim,
              ),
            ),
          ),
        ),
      );
      await tester.runAsync(() => Future.delayed(const Duration(milliseconds: 900)));
      await tester.pump();
      await _savePng(tester, key, '$outDir/r2_form_edit_basicas_${themeEntry.key}_1440.png');

      for (final tab in <List<String>>[
        ['Respons.', 'respons'],
        ['Frota', 'frota'],
        ['Datas', 'datas'],
        ['Obs.', 'obs'],
        ['Anexos', 'anexos'],
        ['SAP', 'sap'],
      ]) {
        await tester.tap(find.text(tab[0]));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 400));
        await _savePng(tester, key, '$outDir/r2_form_edit_${tab[1]}_${themeEntry.key}_1440.png');
      }
    }

    // Responsividade 1366x768 e 1920x1080 (Tema Escuro)
    for (final sizeEntry in <String, Size>{
      '1366': const Size(1366, 768),
      '1920': const Size(1920, 1080),
    }.entries) {
      tester.view.physicalSize = sizeEntry.value;
      final key = GlobalKey();
      await tester.pumpWidget(
        MaterialApp(
          debugShowCheckedModeBanner: false,
          theme: _withRealFonts(TaskFlowTheme.dark()),
          home: RepaintBoundary(
            key: key,
            child: Scaffold(
              body: TaskFormDialog(
                task: fixtureTask,
                startDate: fixtureTask.dataInicio,
                endDate: fixtureTask.dataFim,
              ),
            ),
          ),
        ),
      );
      await tester.runAsync(() => Future.delayed(const Duration(milliseconds: 900)));
      await tester.pump();
      await _savePng(tester, key, '$outDir/r2_form_edit_basicas_escuro_${sizeEntry.key}.png');
    }

    // 4. Os 6 Seletores da Frente 1C com fonte real Roboto (Tema Claro e Escuro)
    for (final themeEntry in <String, ThemeData>{
      'claro': TaskFlowTheme.light(),
      'escuro': TaskFlowTheme.dark(),
    }.entries) {
      tester.view.physicalSize = const Size(1440, 900);
      final selectors = <String, Widget>{
        'task': TaskSelectionDialog(
          tasks: [fixtureTask],
          notaSapNumero: '100023456',
        ),
        'nota': NotaSAPSelectionDialog(
          notas: [fixtureNota],
          taskTarefa: 'TSD: PMM trafo 05T2/TSD',
        ),
        'ordem': OrdemSelectionDialog(
          ordens: [fixtureOrdem],
          taskTarefa: 'TSD: PMM trafo 05T2/TSD',
        ),
        'si': SISelectionDialog(
          sis: [fixtureSI],
          taskTarefa: 'TSD: PMM trafo 05T2/TSD',
        ),
        'at': ATSelectionDialog(
          ats: [fixtureAT],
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
          ],
          ordensDisponiveis: [],
        ),
      };
      for (final sel in selectors.entries) {
        final key = GlobalKey();
        await tester.pumpWidget(
          MaterialApp(
            debugShowCheckedModeBanner: false,
            theme: _withRealFonts(themeEntry.value),
            home: RepaintBoundary(
              key: key,
              child: Scaffold(body: sel.value),
            ),
          ),
        );
        await tester.pump(const Duration(milliseconds: 350));
        await _savePng(tester, key, '$outDir/r2_selector_${sel.key}_${themeEntry.key}_1440.png');
      }
    }
  });
}
