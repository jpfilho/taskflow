import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:task2026/design_system/taskflow_design_system.dart';
import 'package:task2026/models/task.dart';
import 'package:task2026/widgets/filter_bar.dart';
import 'package:task2026/widgets/multi_select_filter_dialog.dart';

import '../integracao_local/captura_r3.dart';

bool _robotoLoaded = false;

Future<bool> _loadLocalRobotoFont() async {
  final candidates = <String>[];
  final flutterRoot = Platform.environment['FLUTTER_ROOT'];
  if (flutterRoot != null && flutterRoot.isNotEmpty) {
    candidates.add(
      '$flutterRoot/bin/cache/artifacts/material_fonts/Roboto-Regular.ttf',
    );
  }

  Directory dir = File(Platform.resolvedExecutable).parent;
  for (var i = 0; i < 6; i++) {
    candidates.add('${dir.path}/material_fonts/Roboto-Regular.ttf');
    candidates.add(
      '${dir.path}/bin/cache/artifacts/material_fonts/Roboto-Regular.ttf',
    );
    final parent = dir.parent;
    if (parent.path == dir.path) break;
    dir = parent;
  }

  for (final path in candidates) {
    final file = File(path);
    if (file.existsSync()) {
      final bytes = file.readAsBytesSync();
      final loader = FontLoader('Roboto')
        ..addFont(Future.value(ByteData.sublistView(bytes)));
      await loader.load();
      return true;
    }
  }
  return false;
}

List<Task> _sampleTasks() {
  return [
    Task(
      id: 'task-1',
      status: 'Programada',
      regional: 'Unidade Norte',
      divisao: 'Divisão Leste',
      locais: const ['Subestação Alfa'],
      tipo: 'Inspeção',
      equipes: const ['Equipe Alpha'],
      executores: const ['Ana Silva'],
      frota: 'Frota 01',
      coordenador: 'Equipe de operações',
      tarefa: 'Inspeção preventiva alimentador 01',
      dataInicio: DateTime(2026, 6, 10),
      dataFim: DateTime(2026, 6, 12),
    ),
    Task(
      id: 'task-2',
      status: 'Em andamento',
      regional: 'Unidade Sul',
      divisao: 'Divisão Oeste',
      locais: const ['Subestação Beta'],
      tipo: 'Manutenção',
      equipes: const ['Equipe Beta'],
      executores: const ['Bruno Costa'],
      frota: 'Frota 02',
      coordenador: 'Coordenação Sul',
      tarefa: 'Manutenção corretiva disjuntor 02',
      dataInicio: DateTime(2026, 6, 11),
      dataFim: DateTime(2026, 6, 14),
    ),
  ];
}

const Map<String, String?> _activeInitialFilters = {
  'regional': 'Unidade Norte,Unidade Sul',
  'status': 'Programada,Em andamento',
  'coordenador': 'Equipe de operações',
};

const List<String> _activityFilterLabels = [
  'REGIONAL',
  'DIVISAO',
  'STATUS',
  'LOCAL',
  'TIPO',
  'EQUIPE',
  'EXECUTOR',
  'FROTA',
  'COORDENADOR',
];

void main() {
  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    _robotoLoaded = await _loadLocalRobotoFont();
  });

  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  Future<void> pumpActivitiesFilterBar(
    WidgetTester tester, {
    required double width,
    required double height,
    required double textScale,
    required ValueChanged<Map<String, String?>> onFiltersChanged,
    ThemeData? theme,
    Map<String, String?>? initialFilters = _activeInitialFilters,
    bool initialFilterOnlyWithWarnings = true,
    ValueChanged<bool>? onWarningsChanged,
    bool initialShowGantt = true,
    VoidCallback? onToggleGantt,
    bool fleetMode = false,
    Map<String, List<String>>? fleetFilterOptions,
    bool teamMode = false,
    Map<String, List<String>>? teamFilterOptions,
    List<Task>? visibleTasks,
  }) async {
    tester.view.devicePixelRatio = 1.0;
    tester.view.physicalSize = Size(width, height);
    addTearDown(tester.view.reset);

    bool filterOnlyWithWarnings = initialFilterOnlyWithWarnings;
    bool showGantt = initialShowGantt;

    final baseTheme = theme ?? TaskFlowTheme.light();
    final effectiveTheme = _robotoLoaded
        ? baseTheme.copyWith(
            textTheme: baseTheme.textTheme.apply(fontFamily: 'Roboto'),
          )
        : baseTheme;

    await tester.pumpWidget(
      MaterialApp(
        theme: effectiveTheme,
        debugShowCheckedModeBanner: false,
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context).copyWith(
            textScaler: TextScaler.linear(textScale),
          ),
          child: child!,
        ),
        home: Scaffold(
          body: StatefulBuilder(
            builder: (context, setState) {
              return Column(
                children: [
                  FilterBar(
                    onFiltersChanged: onFiltersChanged,
                    initialFilters: initialFilters,
                    onSortChanged: (_, _) {},
                    onFilterOnlyWithWarnings: (value) {
                      onWarningsChanged?.call(value);
                      setState(() {
                        filterOnlyWithWarnings = value;
                      });
                    },
                    filterOnlyWithWarnings: filterOnlyWithWarnings,
                    warningsCountInTable: 19,
                    warningsTotalCount: 26,
                    onToggleGantt: () {
                      onToggleGantt?.call();
                      setState(() {
                        showGantt = !showGantt;
                      });
                    },
                    showGantt: showGantt,
                    currentViewMode: 'split',
                    visibleTasks: visibleTasks ?? _sampleTasks(),
                    fleetMode: fleetMode,
                    fleetFilterOptions: fleetFilterOptions,
                    teamMode: teamMode,
                    teamFilterOptions: teamFilterOptions,
                  ),
                ],
              );
            },
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  }

  group('FilterBar Atividades — Tema Claro responsivo', () {
    for (final viewport in [
      (name: '360x800 @ 160%', width: 360.0, height: 800.0, scale: 1.6),
      (name: '390x844 @ 160%', width: 390.0, height: 844.0, scale: 1.6),
    ]) {
      testWidgets(
        'mobile ${viewport.name}: sem overflow, expande, seleciona, desativa alertas e limpa',
        (tester) async {
          final callbackPayloads = <Map<String, String?>>[];
          final warningEvents = <bool>[];
          var ganttTaps = 0;

          await pumpActivitiesFilterBar(
            tester,
            width: viewport.width,
            height: viewport.height,
            textScale: viewport.scale,
            onFiltersChanged: callbackPayloads.add,
            onWarningsChanged: warningEvents.add,
            onToggleGantt: () => ganttTaps++,
          );

          // Alvos principais precisam estar acessíveis e receber toque
          final filtrosFinder = find.text('Filtros');
          final limparFinder = find.text('Limpar');
          expect(filtrosFinder.hitTestable(), findsOneWidget);
          expect(limparFinder.hitTestable(), findsOneWidget);
          expect(find.text('Minhas Tarefas'), findsOneWidget);
          expect(find.text('Alertas'), findsOneWidget);
          expect(find.text('19'), findsOneWidget);
          expect(find.text('Gantt'), findsOneWidget);

          // Expandir filtros
          await tester.tap(filtrosFinder);
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull);

          for (final label in _activityFilterLabels) {
            expect(find.text(label), findsOneWidget);
          }
          expect(find.text('2 selecionado(s)'), findsNWidgets(2));
          expect(find.text('Equipe de operações'), findsOneWidget);

          // Abrir filtro, selecionar opção e validar debounce (150 ms) + payload
          await tester.tap(find.text('TIPO'));
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull);
          expect(find.byType(MultiSelectFilterDialog), findsOneWidget);

          await tester.tap(find.text('Inspeção'));
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull);

          await tester.tap(find.text('Aplicar'));
          await tester.pump();
          expect(tester.takeException(), isNull);
          expect(callbackPayloads, isEmpty);

          // Abaixo do debounce de 150 ms: ainda não disparou
          await tester.pump(const Duration(milliseconds: 100));
          expect(tester.takeException(), isNull);
          expect(callbackPayloads, isEmpty);

          // Ultrapassando 150 ms: dispara exatamente uma vez
          await tester.pump(const Duration(milliseconds: 60));
          expect(tester.takeException(), isNull);
          expect(callbackPayloads, hasLength(1));

          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull);
          expect(callbackPayloads, hasLength(1));
          expect(callbackPayloads.last['tipo'], 'Inspeção');
          expect(
            callbackPayloads.last['regional'],
            'Unidade Norte,Unidade Sul',
          );
          expect(
            callbackPayloads.last['status'],
            'Programada,Em andamento',
          );
          expect(
            callbackPayloads.last['coordenador'],
            'Equipe de operações',
          );

          // Desativar e reativar alertas + alternar Gantt
          await tester.tap(find.text('Alertas'));
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull);
          expect(warningEvents, [false]);

          await tester.tap(find.text('Alertas'));
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull);
          expect(warningEvents, [false, true]);

          await tester.tap(find.text('Gantt'));
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull);
          expect(ganttTaps, 1);

          // Limpar filtros e observar debounce + payload limpo + alertas desativados
          expect(limparFinder.hitTestable(), findsOneWidget);
          await tester.tap(limparFinder);
          await tester.pump();
          expect(tester.takeException(), isNull);
          expect(warningEvents.last, isFalse);
          expect(callbackPayloads, hasLength(1));

          await tester.pump(const Duration(milliseconds: 100));
          expect(tester.takeException(), isNull);
          expect(callbackPayloads, hasLength(1));

          await tester.pump(const Duration(milliseconds: 60));
          expect(tester.takeException(), isNull);
          expect(callbackPayloads, hasLength(2));

          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull);
          expect(
            callbackPayloads.last.values.every((value) => value == null),
            isTrue,
          );
        },
      );
    }

    for (final viewport in [
      (name: '768x900 @ 160%', width: 768.0, height: 900.0, scale: 1.6),
      (name: '1440x900 @ 100%', width: 1440.0, height: 900.0, scale: 1.0),
    ]) {
      testWidgets(
        'tablet/desktop ${viewport.name}: sem overflow, seleciona filtro, desativa alertas e limpa',
        (tester) async {
          final callbackPayloads = <Map<String, String?>>[];
          final warningEvents = <bool>[];

          await pumpActivitiesFilterBar(
            tester,
            width: viewport.width,
            height: viewport.height,
            textScale: viewport.scale,
            onFiltersChanged: callbackPayloads.add,
            onWarningsChanged: warningEvents.add,
          );

          // Limpar e Alertas acessíveis
          final limparFinder = find.text('Limpar');
          expect(limparFinder.hitTestable(), findsOneWidget);
          expect(find.text('Alertas'), findsOneWidget);
          expect(find.text('19'), findsOneWidget);

          // Desativar alertas
          await tester.ensureVisible(find.text('Alertas'));
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull);
          await tester.tap(find.text('Alertas'));
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull);
          expect(warningEvents, [false]);

          // Selecionar filtro TIPO (com rolagem horizontal se necessário)
          await tester.ensureVisible(find.text('TIPO'));
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull);
          await tester.tap(find.text('TIPO'));
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull);
          expect(find.byType(MultiSelectFilterDialog), findsOneWidget);

          await tester.tap(find.text('Manutenção'));
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull);

          await tester.tap(find.text('Aplicar'));
          await tester.pump();
          expect(tester.takeException(), isNull);
          expect(callbackPayloads, isEmpty);

          await tester.pump(const Duration(milliseconds: 100));
          expect(tester.takeException(), isNull);
          expect(callbackPayloads, isEmpty);

          await tester.pump(const Duration(milliseconds: 60));
          expect(tester.takeException(), isNull);
          expect(callbackPayloads, hasLength(1));

          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull);
          expect(callbackPayloads.last['tipo'], 'Manutenção');
          expect(
            callbackPayloads.last['regional'],
            'Unidade Norte,Unidade Sul',
          );
          expect(
            callbackPayloads.last['status'],
            'Programada,Em andamento',
          );
          expect(
            callbackPayloads.last['coordenador'],
            'Equipe de operações',
          );

          // Limpar filtros e observar debounce + payload limpo
          expect(limparFinder.hitTestable(), findsOneWidget);
          await tester.tap(limparFinder);
          await tester.pump();
          expect(tester.takeException(), isNull);
          expect(callbackPayloads, hasLength(1));

          await tester.pump(const Duration(milliseconds: 100));
          expect(tester.takeException(), isNull);
          expect(callbackPayloads, hasLength(1));

          await tester.pump(const Duration(milliseconds: 60));
          expect(tester.takeException(), isNull);
          expect(callbackPayloads, hasLength(2));

          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull);
          expect(warningEvents.last, isFalse);
          expect(
            callbackPayloads.last.values.every((value) => value == null),
            isTrue,
          );
        },
      );
    }
  });

  group('Preservação de temas e modos existentes', () {
    testWidgets('preserva modo Equipes intacto', (tester) async {
      final filtrosEmitidos = <Map<String, String?>>[];
      await pumpActivitiesFilterBar(
        tester,
        width: 1440,
        height: 900,
        textScale: 1.0,
        onFiltersChanged: filtrosEmitidos.add,
        initialFilters: const {'empresa': 'Empresa A'},
        teamMode: true,
        teamFilterOptions: const {
          'divisoes': ['Divisão Leste'],
          'empresas': ['Empresa A'],
          'equipes': ['Equipe Alpha'],
          'executores': ['Ana Silva'],
          'funcoes': ['Técnico'],
          'matriculas': ['1001'],
          'nomes': ['Ana Silva'],
          'coordenadores': ['Coordenação'],
        },
      );

      expect(find.text('Buscar...'), findsOneWidget);
      expect(find.text('DIVISÃO'), findsOneWidget);
      expect(find.text('EMPRESA'), findsOneWidget);
      expect(find.text('FUNÇÃO'), findsOneWidget);
      expect(find.text('MATRÍCULA'), findsOneWidget);
      expect(find.text('Alertas'), findsNothing);
      final limpar = find.text('Limpar (1)');
      await tester.ensureVisible(limpar);
      await tester.tap(limpar);
      await tester.pumpAndSettle(const Duration(milliseconds: 160));
      expect(limpar, findsNothing);
      expect(filtrosEmitidos.single.values, everyElement(isNull));
    });

    testWidgets('preserva modo Frota intacto', (tester) async {
      await pumpActivitiesFilterBar(
        tester,
        width: 1440,
        height: 900,
        textScale: 1.0,
        onFiltersChanged: (_) {},
        initialFilters: null,
        fleetMode: true,
        fleetFilterOptions: const {
          'regionals': ['Unidade Norte'],
          'divisoes': ['Divisão Leste'],
          'segmentos': ['Transmissão'],
          'propriedades': ['Própria'],
          'tipos': ['Caminhão'],
          'frotas': ['Frota 01'],
          'equipes': ['Equipe Alpha'],
          'executores': ['Ana Silva'],
          'coordenadores': ['Coordenação'],
        },
      );

      expect(find.text('REGIONAL'), findsOneWidget);
      expect(find.text('SEGMENTO'), findsOneWidget);
      expect(find.text('PROPRIEDADE'), findsOneWidget);
      expect(find.text('FROTA'), findsOneWidget);
      expect(find.text('Alertas'), findsNothing);
    });

    for (final width in [1440.0, 1920.0]) {
      testWidgets('Limpar remove o tipo Pickup da Frota em ${width.toInt()} px', (
        tester,
      ) async {
        final filtrosEmitidos = <Map<String, String?>>[];
        await prepararCapturaR3(tester);
        await pumpActivitiesFilterBar(
          tester,
          width: width,
          height: 900,
          textScale: 1,
          onFiltersChanged: filtrosEmitidos.add,
          initialFilters: null,
          fleetMode: true,
          fleetFilterOptions: const {'tipos': ['Pickup', 'Caminhão']},
        );

        await tester.tap(find.text('TIPO'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Pickup'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Aplicar'));
        await tester.pumpAndSettle(const Duration(milliseconds: 160));
        expect(filtrosEmitidos.single['tipo'], 'Pickup');

        final limpar = find.text('Limpar (1)');
        await tester.ensureVisible(limpar);
        const capturar = bool.fromEnvironment('TASKFLOW_CAPTURAS_R3');
        if (capturar && width == 1440) {
          tester.view.physicalSize = Size(width, 64);
          await tester.pump();
          await capturarR3(tester, 'frota-pickup-aplicado', pasta: 'r9');
        }
        await tester.tap(limpar);
        await tester.pumpAndSettle(const Duration(milliseconds: 160));

        expect(limpar, findsNothing);
        expect(find.text('Pickup'), findsNothing);
        expect(filtrosEmitidos, hasLength(2));
        expect(filtrosEmitidos.last.values, everyElement(isNull));
        if (capturar && width == 1440) {
          await capturarR3(tester, 'frota-filtros-limpos', pasta: 'r9');
        }
      });
    }

    testWidgets('preserva tema Escuro sem aplicar layout exclusivo do Claro', (
      tester,
    ) async {
      await pumpActivitiesFilterBar(
        tester,
        width: 1440,
        height: 900,
        textScale: 1.0,
        theme: TaskFlowTheme.dark(),
        onFiltersChanged: (_) {},
      );

      expect(find.text('REGIONAL'), findsOneWidget);
      expect(find.text('19'), findsOneWidget);
      expect(find.text('Alertas'), findsNothing);
    });

    testWidgets('preserva tema AXIA sem aplicar layout exclusivo do Claro', (
      tester,
    ) async {
      await pumpActivitiesFilterBar(
        tester,
        width: 1440,
        height: 900,
        textScale: 1.0,
        theme: TaskFlowTheme.axia(),
        onFiltersChanged: (_) {},
      );

      expect(find.text('REGIONAL'), findsOneWidget);
      expect(find.text('19'), findsOneWidget);
      expect(find.text('Alertas'), findsNothing);
    });
  });
}
