import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:task2026/design_system/taskflow_design_system.dart';
import 'package:task2026/features/warnings/warnings.dart';
import 'package:task2026/models/task.dart';
import 'package:task2026/services/task_service.dart';
import 'package:task2026/services/theme_service.dart';
import 'package:task2026/widgets/dashboard.dart';
import '../../helpers/real_font_loader.dart';

class _FakeTaskService extends Fake implements TaskService {}

const _longTipo =
    'Manutenção preventiva de proteção e automação de subestações';
const _longRegional =
    'Regional fictícia de instalações elétricas de alta tensão do Norte';
const _longExecutor =
    'Pessoa fictícia executora responsável por manutenção pesada';
const _longLocal =
    'Subestação fictícia de alta tensão do Norte - Setor de Transformação';
const _longCoordenador =
    'Responsável fictício pela programação integrada de atividades';

List<Task> _buildFixtureTasks() {
  final now = DateTime.now();
  return [
    Task(
      id: 'a',
      tarefa:
          'Vistoria fictícia estendida do disjuntor auxiliar de proteção na barra principal',
      status: 'PROG',
      tipo: _longTipo,
      regional: _longRegional,
      divisao: 'Divisão fictícia',
      coordenador: _longCoordenador,
      executores: const [_longExecutor],
      locais: const [_longLocal],
      dataInicio: now.subtract(const Duration(days: 5)),
      dataFim: now.add(const Duration(days: 2)),
    ),
    Task(
      id: 'b',
      tarefa:
          'Inspeção fictícia estendida de proteção automatizada com prazo vencido',
      status: 'ANDA',
      tipo: _longTipo,
      regional: _longRegional,
      divisao: 'Divisão fictícia',
      coordenador: _longCoordenador,
      executores: const [_longExecutor],
      locais: const [_longLocal],
      dataInicio: now.subtract(const Duration(days: 6)),
      dataFim: now.subtract(const Duration(days: 1)),
    ),
    Task(
      id: 'c',
      tarefa: 'Relé fictício concluído em conformidade operacional',
      status: 'CONC',
      tipo: _longTipo,
      regional: _longRegional,
      divisao: 'Divisão fictícia',
      coordenador: _longCoordenador,
      executores: const [_longExecutor],
      locais: const [_longLocal],
      dataInicio: now.subtract(const Duration(days: 5)),
      dataFim: now.subtract(const Duration(days: 1)),
    ),
    Task(
      id: 'd',
      tarefa: 'Ensaio fictício realizado parcialmente em painel de comando',
      status: 'RPAR',
      tipo: _longTipo,
      regional: _longRegional,
      divisao: 'Divisão fictícia',
      coordenador: _longCoordenador,
      executores: const [_longExecutor],
      locais: const [_longLocal],
      dataInicio: now.subtract(const Duration(days: 5)),
      dataFim: now.subtract(const Duration(days: 2)),
    ),
    Task(
      id: 'e',
      tarefa: 'Aferição fictícia cancelada por reprogramação de desligamento',
      status: 'CANC',
      tipo: _longTipo,
      regional: _longRegional,
      divisao: 'Divisão fictícia',
      coordenador: _longCoordenador,
      executores: const [_longExecutor],
      locais: const [_longLocal],
      dataInicio: now.subtract(const Duration(days: 5)),
      dataFim: now.subtract(const Duration(days: 2)),
    ),
    Task(
      id: 'f',
      tarefa:
          'Verificação fictícia programada sem executor designado na equipe',
      status: 'PROG',
      tipo: _longTipo,
      regional: _longRegional,
      divisao: 'Divisão fictícia',
      coordenador: '',
      executores: const [],
      locais: const [],
      dataInicio: now.subtract(const Duration(days: 5)),
      dataFim: now.add(const Duration(days: 3)),
    ),
  ];
}

const Map<String, List<TaskWarning>> _sampleWarnings = {
  'a': [
    TaskWarning(
      taskId: 'a',
      warningCode: 'W1',
      severity: 'HIGH',
      message: 'Alerta fictício de status.',
      fixHint: 'Conferir o status da atividade fictícia.',
    ),
    TaskWarning(
      taskId: 'a',
      warningCode: 'W2',
      severity: 'MEDIUM',
      message: 'Alerta fictício de data.',
      fixHint: 'Conferir o período da atividade fictícia.',
    ),
  ],
  'b': [
    TaskWarning(
      taskId: 'b',
      warningCode: 'W5',
      severity: 'LOW',
      message: 'Alerta fictício de conferência.',
      fixHint: 'Conferir o registro fictício.',
    ),
  ],
};

void _setViewport(WidgetTester tester, double width, double height) {
  tester.view.physicalSize = Size(width, height);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
}

Widget _buildLightApp({
  required double textScale,
  required List<Task>? tasks,
  Map<String, List<TaskWarning>>? warnings,
}) {
  final theme = TaskFlowTheme.light();
  return MaterialApp(
    debugShowCheckedModeBanner: false,
    theme: theme.copyWith(textTheme: theme.textTheme.apply(fontFamily: 'Roboto')),
    builder: (ctx, child) => MediaQuery(
      data: MediaQuery.of(ctx).copyWith(textScaler: TextScaler.linear(textScale)),
      child: child!,
    ),
    home: Scaffold(
      body: Dashboard(
        taskService: _FakeTaskService(),
        filteredTasks: tasks,
        warningsByTaskId: warnings,
        activeTheme: AppTheme.light,
      ),
    ),
  );
}

Finder _indicatorCard(String title) =>
    find.ancestor(of: find.text(title), matching: find.byType(TFCard)).first;

Color _resolveEffectiveBackgroundColor(WidgetTester tester, Finder target) {
  final element = tester.element(target);
  final layers = <Color>[];

  element.visitAncestorElements((ancestor) {
    final widget = ancestor.widget;
    if (widget is DecoratedBox &&
        widget.position == DecorationPosition.background) {
      final decoration = widget.decoration;
      if (decoration is BoxDecoration && decoration.color != null) {
        layers.add(decoration.color!);
      } else if (decoration is ShapeDecoration && decoration.color != null) {
        layers.add(decoration.color!);
      }
    } else if (widget is ColoredBox) {
      layers.add(widget.color);
    } else if (widget is Material &&
        widget.type != MaterialType.transparency &&
        widget.color != null) {
      layers.add(widget.color!);
    }
    return true;
  });

  expect(
    layers,
    isNotEmpty,
    reason: 'Esperava encontrar uma superfície de fundo efetiva renderizada.',
  );

  var effective = const Color(0xFFFFFFFF);
  for (final layer in layers.reversed) {
    effective = Color.alphaBlend(layer, effective);
  }
  return effective;
}

double _contrastRatio(Color foreground, Color background) {
  final compositedForeground = Color.alphaBlend(foreground, background);
  final l1 = compositedForeground.computeLuminance();
  final l2 = background.computeLuminance();
  final lighter = l1 >= l2 ? l1 : l2;
  final darker = l1 >= l2 ? l2 : l1;
  return (lighter + 0.05) / (darker + 0.05);
}

Future<void> _tapVisible(WidgetTester tester, Finder target) async {
  expect(target, findsOneWidget);
  await tester.ensureVisible(target);
  await tester.pumpAndSettle();
  expect(target.hitTestable(), findsOneWidget);
  await tester.tap(target);
  await tester.pumpAndSettle();
}

Future<void> _expectInDialogList(
  WidgetTester tester,
  Finder containerFinder,
  String text,
) async {
  final target = find.descendant(
    of: containerFinder,
    matching: find.text(text),
  );
  if (target.evaluate().isEmpty) {
    final scrollable = find.descendant(
      of: containerFinder,
      matching: find.byType(Scrollable),
    );
    if (scrollable.evaluate().isNotEmpty) {
      await tester.scrollUntilVisible(
        target,
        160,
        scrollable: scrollable.first,
      );
      await tester.pumpAndSettle();
    }
  }
  expect(target, findsOneWidget);
}

class _FilterableDashboardHarness extends StatefulWidget {
  final List<Task> allTasks;
  final Map<String, List<TaskWarning>> globalWarnings;

  const _FilterableDashboardHarness({
    required this.allTasks,
    required this.globalWarnings,
  });

  @override
  State<_FilterableDashboardHarness> createState() =>
      _FilterableDashboardHarnessState();
}

class _FilterableDashboardHarnessState
    extends State<_FilterableDashboardHarness> {
  String _selectedFilter = 'todos';

  List<Task> get _filteredTasks {
    switch (_selectedFilter) {
      case 'apenas-a':
        return widget.allTasks.where((t) => t.id == 'a').toList();
      case 'sem-alerta':
        return widget.allTasks.where((t) => t.id == 'c').toList();
      case 'vazio':
        return const <Task>[];
      case 'todos':
      default:
        return widget.allTasks;
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Column(
        children: [
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                TextButton(
                  onPressed: () => setState(() => _selectedFilter = 'todos'),
                  child: const Text('Todos'),
                ),
                TextButton(
                  onPressed: () => setState(() => _selectedFilter = 'apenas-a'),
                  child: const Text('Apenas A'),
                ),
                TextButton(
                  onPressed: () => setState(() => _selectedFilter = 'sem-alerta'),
                  child: const Text('Sem alerta'),
                ),
                TextButton(
                  onPressed: () => setState(() => _selectedFilter = 'vazio'),
                  child: const Text('Vazio'),
                ),
              ],
            ),
          ),
          Expanded(
            child: Dashboard(
              taskService: _FakeTaskService(),
              filteredTasks: _filteredTasks,
              warningsByTaskId: widget.globalWarnings,
              activeTheme: AppTheme.light,
            ),
          ),
        ],
      ),
    );
  }
}

const String _kFictitiousSupabaseUrl = 'http://127.0.0.1:54321';
const String _kFictitiousSupabaseAnonKey =
    'fictitious-offline-test-anon-key-not-a-real-secret';

bool _supabaseInitializedForTests = false;

bool _isSupabaseInstanceReady() {
  try {
    final _ = Supabase.instance.client;
    return true;
  } catch (_) {
    return false;
  }
}

http.Client _createBlockedSupabaseHttpClient() {
  return MockClient((request) async {
    final path = request.url.path;
    final method = request.method.toUpperCase();
    final acceptHeader = request.headers.entries
        .firstWhere(
          (entry) => entry.key.toLowerCase() == 'accept',
          orElse: () => const MapEntry<String, String>('', ''),
        )
        .value
        .toLowerCase();

    const jsonHeaders = <String, String>{
      'content-type': 'application/json; charset=utf-8',
    };

    if (method == 'HEAD') {
      return http.Response(
        '',
        200,
        headers: const <String, String>{
          'content-type': 'application/json; charset=utf-8',
          'content-range': '*/0',
        },
      );
    }

    if (path.contains('/rest/v1/')) {
      if (acceptHeader.contains('application/vnd.pgrst.object+json')) {
        return http.Response(
          '{"code":"PGRST116","details":"The result contains 0 rows","hint":null,"message":"JSON object requested, multiple (or no) rows returned"}',
          406,
          headers: jsonHeaders,
        );
      }

      return http.Response(
        '[]',
        200,
        headers: const <String, String>{
          'content-type': 'application/json; charset=utf-8',
          'content-range': '*/0',
        },
      );
    }

    if (path.contains('/storage/v1/')) {
      return http.Response('[]', 200, headers: jsonHeaders);
    }

    return http.Response('{}', 200, headers: jsonHeaders);
  });
}

Future<void> _ensureFictitiousSupabaseInitialized() async {
  if (_supabaseInitializedForTests || _isSupabaseInstanceReady()) {
    _supabaseInitializedForTests = true;
    return;
  }

  SharedPreferences.setMockInitialValues(<String, Object>{});
  await Supabase.initialize(
    url: _kFictitiousSupabaseUrl,
    anonKey: _kFictitiousSupabaseAnonKey,
    httpClient: _createBlockedSupabaseHttpClient(),
    authOptions: const FlutterAuthClientOptions(
      autoRefreshToken: false,
    ),
    debug: false,
  );
  _supabaseInitializedForTests = true;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() async {
    await _ensureFictitiousSupabaseInitialized();
  });

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await ThemeService.saveTheme(AppTheme.light);
  });

  group('Dashboard Atividades — Tema Claro responsivo e acessível', () {
    for (final (width, height, scale) in const [
      (320.0, 640.0, 2.0),
      (390.0, 844.0, 1.6),
      (768.0, 1024.0, 1.6),
      (1440.0, 900.0, 1.0),
    ]) {
      testWidgets(
        'exibe KPIs, severidades, listas, consolidado e distribuições sem overflow em ${width.toInt()}x${height.toInt()} a ${(scale * 100).round()}%',
        (tester) async {
          _setViewport(tester, width, height);
          await tester.runAsync(loadRealTestFonts);
          final tasks = _buildFixtureTasks();
          final diagnostics = <String>[];
          final priorOnError = FlutterError.onError;

          FlutterError.onError = (details) {
            final msg = details.exceptionAsString();
            if (msg.contains('RenderFlex overflowed') ||
                msg.contains(
                  'ListTile background color or ink splashes may be invisible',
                )) {
              diagnostics.add(msg.split('\n').first);
              return;
            }
            priorOnError?.call(details);
          };

          try {
            await tester.pumpWidget(
              _buildLightApp(
                textScale: scale,
                tasks: tasks,
                warnings: _sampleWarnings,
              ),
            );
            await tester.pumpAndSettle();

            // 6 KPIs completos e semântica de alertas preservada
            expect(
              find.descendant(of: _indicatorCard('Total'), matching: find.text('6')),
              findsOneWidget,
            );
            expect(
              find.descendant(
                of: _indicatorCard('Em Andamento'),
                matching: find.text('1'),
              ),
              findsOneWidget,
            );
            expect(
              find.descendant(
                of: _indicatorCard('Concluídas'),
                matching: find.text('2'),
              ),
              findsOneWidget,
            );
            expect(
              find.descendant(
                of: _indicatorCard('Programadas'),
                matching: find.text('2'),
              ),
              findsOneWidget,
            );
            expect(
              find.descendant(
                of: _indicatorCard('Canceladas'),
                matching: find.text('1'),
              ),
              findsOneWidget,
            );
            expect(
              find.descendant(
                of: _indicatorCard('Alertas Ativos'),
                matching: find.text('2'),
              ),
              findsOneWidget,
            );

            // Subtítulo completo de severidade sem truncamento e com contraste WCAG AA (>= 4,5:1)
            const expectedSeveritySubtitle = 'Alta: 1  Média: 1  Baixa: 1';
            final severityFinder = find.descendant(
              of: _indicatorCard('Alertas Ativos'),
              matching: find.text(expectedSeveritySubtitle),
            );
            expect(severityFinder, findsOneWidget);
            final severityParagraph =
                tester.renderObject<RenderParagraph>(severityFinder);
            expect(severityParagraph.didExceedMaxLines, isFalse);
            final renderedSubtitleColor = severityParagraph.text.style?.color;
            expect(renderedSubtitleColor, isNotNull);
            expect(
              renderedSubtitleColor,
              tester.element(severityFinder).tfColors.textSecondary,
            );
            final subtitleTextBackground =
                severityParagraph.text.style?.backgroundColor;
            final ancestorBackground = _resolveEffectiveBackgroundColor(
              tester,
              severityFinder,
            );
            final effectiveCardBackground = subtitleTextBackground != null
                ? Color.alphaBlend(subtitleTextBackground, ancestorBackground)
                : ancestorBackground;
            expect(
              _contrastRatio(renderedSubtitleColor!, effectiveCardBackground),
              greaterThanOrEqualTo(4.5),
            );

            // Abertura e fechamento da lista de Concluídas (inclui CONC + RPAR)
            await _tapVisible(tester, _indicatorCard('Concluídas'));
            final dialogFinder = find.byType(AlertDialog);
            expect(dialogFinder, findsOneWidget);
            await _expectInDialogList(tester, dialogFinder, tasks[2].tarefa);

            // Etiquetas de datas na lista sem corte horizontal/truncamento
            final expectedInicio =
                'Início: ${tasks[2].dataInicio.day}/${tasks[2].dataInicio.month}/${tasks[2].dataInicio.year}';
            final expectedFim =
                'Fim: ${tasks[2].dataFim.day}/${tasks[2].dataFim.month}/${tasks[2].dataFim.year}';
            final inicioTag = find.descendant(
              of: dialogFinder,
              matching: find.text(expectedInicio),
            );
            final fimTag = find.descendant(
              of: dialogFinder,
              matching: find.text(expectedFim),
            );
            expect(inicioTag, findsAtLeastNWidgets(1));
            expect(fimTag, findsAtLeastNWidgets(1));
            expect(
              tester.renderObject<RenderParagraph>(inicioTag.first).didExceedMaxLines,
              isFalse,
            );
            expect(
              tester.renderObject<RenderParagraph>(fimTag.first).didExceedMaxLines,
              isFalse,
            );

            await _expectInDialogList(tester, dialogFinder, tasks[3].tarefa);
            expect(
              find.descendant(
                of: dialogFinder,
                matching: find.text(tasks[0].tarefa),
              ),
              findsNothing,
            );

            await _tapVisible(
              tester,
              find.descendant(of: dialogFinder, matching: find.text('Fechar')),
            );
            expect(dialogFinder, findsNothing);

            // Abertura e fechamento da lista de Programadas
            await _tapVisible(tester, _indicatorCard('Programadas'));
            expect(dialogFinder, findsOneWidget);
            await _expectInDialogList(tester, dialogFinder, tasks[0].tarefa);
            await _expectInDialogList(tester, dialogFinder, tasks[5].tarefa);
            expect(
              find.descendant(
                of: dialogFinder,
                matching: find.text(tasks[2].tarefa),
              ),
              findsNothing,
            );
            await _tapVisible(
              tester,
              find.descendant(of: dialogFinder, matching: find.text('Fechar')),
            );
            expect(dialogFinder, findsNothing);

            // Abertura e fechamento do consolidado de Alertas Ativos sem aviso de ListTile
            await _tapVisible(tester, _indicatorCard('Alertas Ativos'));
            final warningsContainer = width < 600
                ? find.byType(BottomSheet)
                : find.byType(AlertDialog);
            expect(warningsContainer, findsOneWidget);
            await _expectInDialogList(tester, warningsContainer, tasks[0].tarefa);
            await _expectInDialogList(tester, warningsContainer, tasks[1].tarefa);
            expect(
              find.descendant(of: warningsContainer, matching: find.text('a')),
              findsNothing,
            );
            expect(
              find.descendant(of: warningsContainer, matching: find.text('b')),
              findsNothing,
            );
            await _tapVisible(
              tester,
              find.descendant(
                of: warningsContainer,
                matching: find.byTooltip('Fechar'),
              ),
            );
            expect(warningsContainer, findsNothing);

            // Alertas rápidos: Atrasadas e Sem executor
            await _tapVisible(tester, find.text('Atrasadas: 1'));
            expect(dialogFinder, findsOneWidget);
            expect(
              find.descendant(
                of: dialogFinder,
                matching: find.text(tasks[1].tarefa),
              ),
              findsOneWidget,
            );
            expect(
              find.descendant(
                of: dialogFinder,
                matching: find.text(tasks[2].tarefa),
              ),
              findsNothing,
            );
            await _tapVisible(
              tester,
              find.descendant(of: dialogFinder, matching: find.text('Fechar')),
            );
            expect(dialogFinder, findsNothing);

            await _tapVisible(tester, find.text('Sem executor: 1'));
            expect(dialogFinder, findsOneWidget);
            expect(
              find.descendant(
                of: dialogFinder,
                matching: find.text(tasks[5].tarefa),
              ),
              findsOneWidget,
            );
            expect(
              find.descendant(
                of: dialogFinder,
                matching: find.text(tasks[2].tarefa),
              ),
              findsNothing,
            );
            await _tapVisible(
              tester,
              find.descendant(of: dialogFinder, matching: find.text('Fechar')),
            );
            expect(dialogFinder, findsNothing);

            // Distribuição por Status: Realizado Parcialmente sem truncamento
            final rparLabel = find.text('Realizado Parcialmente');
            await tester.ensureVisible(rparLabel);
            await tester.pumpAndSettle();
            expect(rparLabel, findsOneWidget);
            expect(
              tester.renderObject<RenderParagraph>(rparLabel).didExceedMaxLines,
              isFalse,
            );

            // Distribuição por Tipo e Regional com rótulos longos sem truncamento ou overflow
            final tipoLabel = find.text(_longTipo);
            await tester.ensureVisible(tipoLabel);
            await tester.pumpAndSettle();
            expect(tipoLabel, findsOneWidget);
            expect(
              tester.renderObject<RenderParagraph>(tipoLabel).didExceedMaxLines,
              isFalse,
            );

            final regionalLabel = find.text(_longRegional);
            await tester.ensureVisible(regionalLabel);
            await tester.pumpAndSettle();
            expect(regionalLabel, findsOneWidget);
            expect(
              tester.renderObject<RenderParagraph>(regionalLabel).didExceedMaxLines,
              isFalse,
            );

            // Ranking Claro preservado
            final topExecutores = find.text('Top Executores');
            await tester.ensureVisible(topExecutores);
            await tester.pumpAndSettle();
            expect(topExecutores, findsOneWidget);
          } finally {
            FlutterError.onError = priorOnError;
          }

          expect(diagnostics, isEmpty, reason: diagnostics.join('\n'));
        },
      );
    }
  });

  group('Dashboard Atividades — Interseção de alertas, filtros e estado vazio', () {
    for (final (width, height, scale) in const [
      (320.0, 640.0, 2.0),
      (1440.0, 900.0, 1.0),
    ]) {
      testWidgets(
        'troca efetiva de filtros em ${width.toInt()}x${height.toInt()} a ${(scale * 100).round()}% atualiza KPI de tarefas distintas, severidades, consolidado e bloqueia abertura sem alertas',
        (tester) async {
          _setViewport(tester, width, height);
          await tester.runAsync(loadRealTestFonts);
          final tasks = _buildFixtureTasks();

          // Mapa global contém tarefa 'a' (3 alertas: 2 HIGH, 1 MEDIUM),
          // tarefa 'b' (1 alerta: 1 LOW) e tarefa 'fora-do-recorte' (1 HIGH)
          const globalWarnings = <String, List<TaskWarning>>{
            'a': [
              TaskWarning(
                taskId: 'a',
                warningCode: 'W1',
                severity: 'HIGH',
                message: 'Alerta fictício 1.',
                fixHint: 'Ajustar item 1.',
              ),
              TaskWarning(
                taskId: 'a',
                warningCode: 'W2',
                severity: 'HIGH',
                message: 'Alerta fictício 2.',
                fixHint: 'Ajustar item 2.',
              ),
              TaskWarning(
                taskId: 'a',
                warningCode: 'W3',
                severity: 'MEDIUM',
                message: 'Alerta fictício 3.',
                fixHint: 'Ajustar item 3.',
              ),
            ],
            'b': [
              TaskWarning(
                taskId: 'b',
                warningCode: 'W5',
                severity: 'LOW',
                message: 'Alerta fictício 4.',
                fixHint: 'Ajustar item 4.',
              ),
            ],
            'fora-do-recorte': [
              TaskWarning(
                taskId: 'fora-do-recorte',
                warningCode: 'W9',
                severity: 'HIGH',
                message: 'Alerta fora do recorte.',
                fixHint: 'Não deve ser contabilizado.',
              ),
            ],
          };

          final theme = TaskFlowTheme.light();
          await tester.pumpWidget(
            MaterialApp(
              debugShowCheckedModeBanner: false,
              theme: theme.copyWith(
                textTheme: theme.textTheme.apply(fontFamily: 'Roboto'),
              ),
              builder: (ctx, child) => MediaQuery(
                data: MediaQuery.of(ctx).copyWith(
                  textScaler: TextScaler.linear(scale),
                ),
                child: child!,
              ),
              home: _FilterableDashboardHarness(
                allTasks: tasks,
                globalWarnings: globalWarnings,
              ),
            ),
          );
          await tester.pumpAndSettle();

          final warningsContainer = width < 600
              ? find.byType(BottomSheet)
              : find.byType(AlertDialog);
          final dialog = find.byType(AlertDialog);

          // 1) Recorte inicial: 2 tarefas distintas ('a' e 'b'), 4 alertas por severidade (2 HIGH, 1 MEDIUM, 1 LOW); ignora 'fora-do-recorte'
          expect(
            find.descendant(
              of: _indicatorCard('Alertas Ativos'),
              matching: find.text('2'),
            ),
            findsOneWidget,
          );
          expect(
            find.descendant(
              of: _indicatorCard('Alertas Ativos'),
              matching: find.text('Alta: 2  Média: 1  Baixa: 1'),
            ),
            findsOneWidget,
          );

          // 2) Troca efetiva de filtro para apenas tarefa 'a'
          await _tapVisible(tester, find.text('Apenas A'));
          expect(
            find.descendant(of: _indicatorCard('Total'), matching: find.text('1')),
            findsOneWidget,
          );
          expect(
            find.descendant(
              of: _indicatorCard('Alertas Ativos'),
              matching: find.text('1'),
            ),
            findsOneWidget,
          );
          expect(
            find.descendant(
              of: _indicatorCard('Alertas Ativos'),
              matching: find.text('Alta: 2  Média: 1  Baixa: 0'),
            ),
            findsOneWidget,
          );

          await _tapVisible(tester, _indicatorCard('Alertas Ativos'));
          expect(warningsContainer, findsOneWidget);
          await _expectInDialogList(tester, warningsContainer, tasks[0].tarefa);
          expect(
            find.descendant(
              of: warningsContainer,
              matching: find.text(tasks[1].tarefa),
            ),
            findsNothing,
          );
          expect(
            find.descendant(of: warningsContainer, matching: find.text('b')),
            findsNothing,
          );
          expect(
            find.descendant(
              of: warningsContainer,
              matching: find.text('fora-do-recorte'),
            ),
            findsNothing,
          );
          await _tapVisible(
            tester,
            find.descendant(
              of: warningsContainer,
              matching: find.byTooltip('Fechar'),
            ),
          );
          expect(warningsContainer, findsNothing);

          // 3) Troca efetiva de filtro para tarefa sem alertas ('c')
          await _tapVisible(tester, find.text('Sem alerta'));
          expect(
            find.descendant(of: _indicatorCard('Total'), matching: find.text('1')),
            findsOneWidget,
          );
          expect(
            find.descendant(
              of: _indicatorCard('Concluídas'),
              matching: find.text('1'),
            ),
            findsOneWidget,
          );
          expect(
            find.descendant(
              of: _indicatorCard('Alertas Ativos'),
              matching: find.text('0'),
            ),
            findsOneWidget,
          );
          expect(find.textContaining('Alta:'), findsNothing);
          expect(
            find.ancestor(
              of: find.text('Alertas Ativos'),
              matching: find.byType(InkWell),
            ),
            findsNothing,
          );

          // Toque em Alertas Ativos zerado não abre diálogo/sheet alheio
          await tester.ensureVisible(_indicatorCard('Alertas Ativos'));
          await tester.pumpAndSettle();
          await tester.tap(
            _indicatorCard('Alertas Ativos'),
            warnIfMissed: false,
          );
          await tester.pumpAndSettle();
          expect(find.byType(AlertDialog), findsNothing);
          expect(find.byType(BottomSheet), findsNothing);

          // 4) Troca efetiva de filtro para recorte vazio ([])
          await _tapVisible(tester, find.text('Vazio'));
          expect(
            find.descendant(of: _indicatorCard('Total'), matching: find.text('0')),
            findsOneWidget,
          );
          expect(
            find.descendant(
              of: _indicatorCard('Alertas Ativos'),
              matching: find.text('0'),
            ),
            findsOneWidget,
          );
          expect(find.textContaining('Alta:'), findsNothing);
          expect(
            find.ancestor(
              of: find.text('Alertas Ativos'),
              matching: find.byType(InkWell),
            ),
            findsNothing,
          );

          await tester.ensureVisible(_indicatorCard('Alertas Ativos'));
          await tester.pumpAndSettle();
          await tester.tap(
            _indicatorCard('Alertas Ativos'),
            warnIfMissed: false,
          );
          await tester.pumpAndSettle();
          expect(find.byType(AlertDialog), findsNothing);
          expect(find.byType(BottomSheet), findsNothing);

          // Lista de tarefas aberta com recorte vazio exibe estado vazio
          await _tapVisible(tester, _indicatorCard('Total'));
          expect(dialog, findsOneWidget);
          expect(
            find.descendant(
              of: dialog,
              matching: find.text('Nenhuma tarefa encontrada.'),
            ),
            findsOneWidget,
          );
          await _tapVisible(
            tester,
            find.descendant(of: dialog, matching: find.text('Fechar')),
          );
          expect(dialog, findsNothing);
        },
      );
    }

    testWidgets(
      'renderiza estado vazio TFEmptyState quando filteredTasks é null',
      (tester) async {
        _setViewport(tester, 390, 844);
        await tester.runAsync(loadRealTestFonts);
        await tester.pumpWidget(
          _buildLightApp(
            textScale: 1.6,
            tasks: null,
            warnings: _sampleWarnings,
          ),
        );
        await tester.pumpAndSettle();

        expect(find.byType(TFEmptyState), findsOneWidget);
        expect(find.text('Nenhuma tarefa disponível'), findsOneWidget);
        expect(
          find.text('Aplique filtros para ver as estatísticas.'),
          findsOneWidget,
        );
      },
    );
  });

  group('Dashboard Atividades — Preservação de Escuro e AXIA', () {
    testWidgets(
      'mantém grade legada em Escuro e AXIA enquanto aplica interseção de alertas',
      (tester) async {
        _setViewport(tester, 1440, 900);
        await tester.runAsync(loadRealTestFonts);
        final tasks = _buildFixtureTasks();

        for (final (mode, theme) in [
          (AppTheme.dark, TaskFlowTheme.dark()),
          (AppTheme.axia, TaskFlowTheme.axia()),
        ]) {
          await ThemeService.saveTheme(mode);
          await tester.pumpWidget(
            MaterialApp(
              debugShowCheckedModeBanner: false,
              theme: theme,
              home: Scaffold(
                body: Dashboard(
                  taskService: _FakeTaskService(),
                  filteredTasks: [tasks.first],
                  warningsByTaskId: _sampleWarnings,
                  activeTheme: mode,
                ),
              ),
            ),
          );
          await tester.pumpAndSettle();

          expect(tester.takeException(), isNull);
          expect(find.byType(GridView), findsOneWidget);
          expect(
            find.descendant(
              of: _indicatorCard('Alertas Ativos'),
              matching: find.text('1'),
            ),
            findsOneWidget,
          );
          final severityFinder = find.descendant(
            of: _indicatorCard('Alertas Ativos'),
            matching: find.text('Alta: 1  Média: 1  Baixa: 0'),
          );
          expect(severityFinder, findsOneWidget);
          expect(
            tester.renderObject<RenderParagraph>(severityFinder).text.style?.color,
            tester.element(severityFinder).tfColors.textMuted,
          );
        }
      },
    );
  });
}
