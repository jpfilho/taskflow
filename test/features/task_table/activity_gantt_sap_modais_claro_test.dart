import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:task2026/design_system/taskflow_design_system.dart';
import 'package:task2026/models/at.dart';
import 'package:task2026/models/ordem.dart';
import 'package:task2026/models/si.dart';
import 'package:task2026/models/task.dart';
import 'package:task2026/models/task_table_column.dart';
import 'package:task2026/widgets/activity_gantt_view.dart';
import 'package:task2026/widgets/notas_sap_vinculadas_dialog.dart';
import 'package:task2026/widgets/sap_tolerancia_icon.dart';

/// Backend falso em memória para os testes offline dos submodais SAP.
///
/// Observação sobre alcance pelo `ActivityGanttView` completo:
/// `_ActivityGanttViewState` instancia diretamente `OrdemService()`,
/// `ATService()`, `SIService()` (e demais serviços) em inicializadores de campo,
/// e cada serviço acessa `Supabase.instance.client` na construção. Sem alterar
/// `ActivityGanttView`, os handlers privados (`_mostrarOrdens`, `_mostrarATs`,
/// `_mostrarSIs`) ou os serviços, o ponto de entrada real alcançável offline
/// segue a fixture de `activity_gantt_sap_counter_test.dart`:
/// - Ordens e ATs: `ActivityGanttSapCounterCell` acionando o backend falso e
///   abrindo `ActivityGanttOrdensDialog.mostrar` / `ActivityGanttATsDialog.mostrar`.
/// - SIs: `_buildSICell` permanece privado no Gantt; o teste aciona
///   `ActivityGanttSIsDialog.mostrar` a partir de um gatilho ligado ao backend falso.
class _FakeSapVinculosBackend {
  final Map<String, List<Ordem>> ordensByTaskId;
  final Map<String, List<AT>> atsByTaskId;
  final Map<String, List<SI>> sisByTaskId;

  const _FakeSapVinculosBackend({
    this.ordensByTaskId = const {},
    this.atsByTaskId = const {},
    this.sisByTaskId = const {},
  });

  Future<List<Ordem>> getOrdensPorTarefa(String taskId) async =>
      List<Ordem>.from(ordensByTaskId[taskId] ?? const <Ordem>[]);

  Future<List<AT>> getATsPorTarefa(String taskId) async =>
      List<AT>.from(atsByTaskId[taskId] ?? const <AT>[]);

  Future<List<SI>> getSIsPorTarefa(String taskId) async =>
      List<SI>.from(sisByTaskId[taskId] ?? const <SI>[]);
}

const Size _narrowViewport = Size(360, 640);
const double _largeTextScale = 1.6;

Task _buildTask({
  String id = 'task-3c-modais-1',
  String status = 'PROG',
  String tarefa =
      'Inspeção preventiva detalhada em subestação principal 230kV com ensaios de proteção, disjuntores e telecontrole integrado',
  DateTime? dataInicio,
  DateTime? dataFim,
}) {
  return Task(
    id: id,
    status: status,
    regional: 'REG-DEMO',
    divisao: 'DIV-DEMO',
    tipo: 'MAN',
    tarefa: tarefa,
    coordenador: 'Coord Fictício',
    dataInicio: dataInicio ?? DateTime(2026, 5, 10),
    dataFim: dataFim ?? DateTime(2026, 5, 15),
  );
}

void _configureNarrowViewport(WidgetTester tester) {
  tester.view.physicalSize = _narrowViewport;
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
}

List<String> _installMockClipboard(WidgetTester tester) {
  final copiedTexts = <String>[];
  TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
      .setMockMethodCallHandler(SystemChannels.platform, (call) async {
        if (call.method == 'Clipboard.setData') {
          final args = call.arguments as Map<dynamic, dynamic>;
          copiedTexts.add(args['text'] as String);
        }
        return null;
      });
  addTearDown(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(SystemChannels.platform, null);
  });
  return copiedTexts;
}

Future<void> _pumpClaroEstreito(
  WidgetTester tester, {
  required Widget child,
  double textScale = _largeTextScale,
}) async {
  _configureNarrowViewport(tester);
  await tester.pumpWidget(
    MaterialApp(
      theme: TaskFlowTheme.light(),
      builder: (context, appChild) {
        final media = MediaQuery.of(context);
        return MediaQuery(
          data: media.copyWith(textScaler: TextScaler.linear(textScale)),
          child: appChild!,
        );
      },
      home: Scaffold(body: Center(child: child)),
    ),
  );
  await tester.pump();
}

void _expectRectInsideNarrowViewport(WidgetTester tester, Finder finder) {
  expect(finder, findsOneWidget);
  final rect = tester.getRect(finder);
  expect(rect.left, greaterThanOrEqualTo(0));
  expect(rect.top, greaterThanOrEqualTo(0));
  expect(rect.right, lessThanOrEqualTo(_narrowViewport.width));
  expect(rect.bottom, lessThanOrEqualTo(_narrowViewport.height));
}

void _expectOrderedLabels(WidgetTester tester, List<String> expectedLabels) {
  double? previousTop;
  for (final label in expectedLabels) {
    final finder = find.text(label);
    expect(
      finder,
      findsOneWidget,
      reason: 'Campo "$label" deve estar presente no detalhe expandido',
    );
    final top = tester.getTopLeft(finder).dy;
    if (previousTop != null) {
      expect(
        top,
        greaterThan(previousTop),
        reason: 'Campo "$label" deve manter a ordem vertical original',
      );
    }
    previousTop = top;
  }
}

Finder _dialogBodyScrollable() => find.descendant(
  of: find.byType(ListView),
  matching: find.byType(Scrollable),
);

Future<void> _pumpThemeDesktop(
  WidgetTester tester, {
  required ThemeData theme,
  required Widget child,
}) async {
  tester.view.physicalSize = const Size(1024, 768);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  await tester.pumpWidget(
    MaterialApp(
      theme: theme,
      home: Scaffold(body: Center(child: child)),
    ),
  );
  await tester.pump();
}

Finder _legacyHeaderGradientFinder(String title, List<Color> expectedColors) {
  return find.ancestor(
    of: find.text(title),
    matching: find.byWidgetPredicate((widget) {
      if (widget is! Container || widget.decoration is! BoxDecoration) {
        return false;
      }
      final gradient = (widget.decoration! as BoxDecoration).gradient;
      if (gradient is! LinearGradient) return false;
      return gradient.colors.length == expectedColors.length &&
          gradient.colors[0] == expectedColors[0] &&
          gradient.colors[1] == expectedColors[1];
    }),
  );
}

Future<void> _runExpectingLegacyListTileDiagnostic(
  WidgetTester tester,
  Future<void> Function() body,
) async {
  final capturedErrors = <FlutterErrorDetails>[];
  final originalOnError = FlutterError.onError;
  FlutterError.onError = (details) {
    capturedErrors.add(details);
  };
  try {
    await body();
  } finally {
    FlutterError.onError = originalOnError;
  }

  expect(tester.takeException(), isNull);
  expect(
    capturedErrors,
    isNotEmpty,
    reason:
        'Montagem legada deve reproduzir o diagnóstico comprovado de ListTile dentro de DecoratedBox',
  );
  for (final details in capturedErrors) {
    final error = details.exception;
    final message = details.exceptionAsString();
    expect(
      error is FlutterError || error is AssertionError,
      isTrue,
      reason: 'Erro inesperado no legado: $message',
    );
    expect(
      message,
      allOf(
        contains('ListTile'),
        contains('DecoratedBox'),
        isNot(contains('overflowed')),
      ),
      reason:
          'Qualquer erro diferente do diagnóstico de ListTile dentro de DecoratedBox deve reprovar: $message',
    );
  }
}

void main() {
  group(
    'ActivityGanttOrdensDialog — entrada real via ActivityGanttSapCounterCell no Claro estreito (1,6×)',
    () {
      testWidgets(
        'abre com backend falso, preserva badges, tolerância, fallbacks, ordem, rolagem, cópia e Fechar sem overflow',
        (tester) async {
          final copiedTexts = _installMockClipboard(tester);
          final task = _buildTask(
            dataInicio: DateTime(2026, 5, 10),
            dataFim: DateTime(2026, 5, 15),
          );

          const longTextoBreve =
              'Manutenção preventiva completa no banco de transformadores principais com inspeção termográfica detalhada e testes de isolação';
          const longLocalInstalacao =
              'H-S-DEMO-RB1K01-4TR1-TR01-SUBESTACAO-NORTE-SETOR-ALTA-TENSAO';
          const longSala =
              'Sala de Comando e Proteção Integrada Bloco Principal Norte 02';
          const fallbackDescricao =
              'TRANSFORMADOR_POTENCIA_DEMO_FALLBACK_DENOMINACAO_OBJETO_EXTENSA';
          const fallbackLocal =
              '04T3.A - Transformador Principal Subestação Leste Bloco B';

          final backend = _FakeSapVinculosBackend(
            ordensByTaskId: {
              task.id: [
                Ordem(
                  id: 'ord-1',
                  ordem: 'ORD-2026-9001-ATRASADA-CRITICA',
                  tipo: 'PREV',
                  statusSistema: 'ABER CAPC DMNV MSPR',
                  statusUsuario: 'REGI',
                  textoBreve: longTextoBreve,
                  denominacaoLocalInstalacao:
                      '01T1.A - Banco de Transformação Principal',
                  denominacaoObjeto:
                      'TRAFO POTENCIA DEMO UNIDADE PRINCIPAL 230KV',
                  localInstalacao: longLocalInstalacao,
                  sala: longSala,
                  local: 'SE-DEMO-NORTE',
                  codigoSI: 'SI-2026-7701',
                  gpm: '210',
                  inicioBase: DateTime(2026, 5, 1),
                  fimBase: DateTime(2026, 5, 6),
                  tolerancia: DateTime(2026, 5, 8),
                ),
                Ordem(
                  id: 'ord-2',
                  ordem: 'ORD-2026-9002-FALLBACK',
                  tipo: 'CORR',
                  statusSistema: 'MSPN LIBR',
                  statusUsuario: 'EMAM',
                  textoBreve: '   ',
                  denominacaoLocalInstalacao: fallbackLocal,
                  denominacaoObjeto: fallbackDescricao,
                  localInstalacao: '',
                  local: 'SE-DEMO-LESTE',
                  tolerancia: DateTime(2026, 5, 20),
                ),
                Ordem(
                  id: 'ord-3',
                  ordem: 'ORD-2026-9003-ENCERRADA',
                  tipo: 'INSP',
                  statusSistema: 'ENCE MECE',
                  statusUsuario: 'CONC',
                  textoBreve: 'Ordem encerrada não deve sinalizar tolerância',
                  local: 'SE-DEMO-SUL',
                  tolerancia: DateTime(2026, 5, 5),
                ),
                Ordem(
                  id: 'ord-4',
                  ordem: 'ORD-2026-9004-ROLAGEM-FINAL',
                  tipo: 'PREV',
                  statusSistema: 'ABER',
                  statusUsuario: 'ANLS',
                  textoBreve: 'Item final para validar rolagem vertical',
                  local: 'SE-DEMO-OESTE',
                ),
              ],
            },
          );

          await _pumpClaroEstreito(
            tester,
            child: Builder(
              builder: (cellContext) => ActivityGanttSapCounterCell(
                task: task,
                width: TaskTableColumn.ordem.width(true),
                isMobile: true,
                icon: Icons.list_alt,
                count: 4,
                openCount: 3,
                useTolerance: true,
                menorTolerancia: DateTime(2026, 5, 8),
                onTap: () async {
                  final ordens = await backend.getOrdensPorTarefa(task.id);
                  if (!cellContext.mounted || ordens.isEmpty) return;
                  await ActivityGanttOrdensDialog.mostrar(
                    cellContext,
                    ordens: ordens,
                    task: task,
                  );
                },
              ),
            ),
          );

          await tester.tap(find.byType(ActivityGanttSapCounterCell));
          await tester.pumpAndSettle();

          expect(tester.takeException(), isNull);
          expect(find.byType(ActivityGanttOrdensDialog), findsOneWidget);
          expect(find.text('Ordens Vinculadas'), findsOneWidget);
          expect(find.byType(VinculadasStatusBadges), findsOneWidget);
          expect(
            find.descendant(
              of: find.byType(VinculadasStatusBadges),
              matching: find.text('4'),
            ),
            findsOneWidget,
          );
          expect(find.text('Em aberto: 3 (75%)'), findsOneWidget);
          expect(find.text('Concluídas: 1 (25%)'), findsOneWidget);

          // Preserva identidade navy no cabeçalho Claro.
          final navyHeader = find.ancestor(
            of: find.text('Ordens Vinculadas'),
            matching: find.byWidgetPredicate(
              (widget) =>
                  widget is Container &&
                  widget.color == TFPrimitiveColors.navy800,
            ),
          );
          expect(navyHeader, findsOneWidget);

          // Regra de tolerância: apenas ordem aberta após tolerância recebe badge e borda danger.
          expect(
            find.text('Após tolerância (08/05/2026) +7 d'),
            findsOneWidget,
          );
          expect(
            find.byTooltip(
              'Fim da tarefa (15/05/2026) é 7 dia(s) após a tolerância',
            ),
            findsOneWidget,
          );
          final dangerBorderCard = find.ancestor(
            of: find.text('Ordem: ORD-2026-9001-ATRASADA-CRITICA'),
            matching: find.byWidgetPredicate((widget) {
              if (widget is! Container || widget.decoration is! BoxDecoration) {
                return false;
              }
              final border = (widget.decoration! as BoxDecoration).border;
              return border is Border &&
                  border.top.color == TFPrimitiveColors.red600 &&
                  border.top.width == 1.5;
            }),
          );
          expect(dangerBorderCard, findsOneWidget);

          // Botões Fechar alcançáveis dentro da viewport estreita (topo e rodapé).
          _expectRectInsideNarrowViewport(tester, find.byTooltip('Fechar'));
          _expectRectInsideNarrowViewport(tester, find.text('Fechar'));

          // Copia número da ordem.
          await tester.tap(find.byTooltip('Copiar ordem').first);
          await tester.pump();
          await tester.pump(const Duration(milliseconds: 250));
          expect(copiedTexts, contains('ORD-2026-9001-ATRASADA-CRITICA'));
          expect(find.text('Ordem copiada!'), findsOneWidget);

          // Expande o primeiro card e confirma ordem exata dos 14 campos sem truncamento.
          await tester.tap(find.text('Ordem: ORD-2026-9001-ATRASADA-CRITICA'));
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull);

          _expectOrderedLabels(tester, const [
            'Tipo',
            'Status Sistema',
            'Status Usuário',
            'Texto Breve',
            'Denominação Local',
            'Denominação Objeto',
            'Local Instalação',
            'Sala',
            'Local',
            'Código SI',
            'GPM',
            'Início Base',
            'Fim Base',
            'Tolerância',
          ]);

          final expandedTextoBreveWidgets = tester
              .widgetList<Text>(find.text(longTextoBreve))
              .toList();
          expect(expandedTextoBreveWidgets, isNotEmpty);
          expect(
            expandedTextoBreveWidgets.every((t) => t.maxLines == null),
            isTrue,
          );
          expect(find.text('01/05/2026'), findsOneWidget);
          expect(find.text('06/05/2026'), findsOneWidget);
          expect(find.text('08/05/2026'), findsOneWidget);

          // Recolhe card 1 para inspecionar fallbacks e rolagem até o último item.
          await tester.tap(find.text('Ordem: ORD-2026-9001-ATRASADA-CRITICA'));
          await tester.pumpAndSettle();

          await tester.scrollUntilVisible(
            find.text('Ordem: ORD-2026-9002-FALLBACK'),
            160,
            scrollable: _dialogBodyScrollable(),
          );
          await tester.pumpAndSettle();
          expect(find.text(fallbackDescricao), findsOneWidget);
          expect(find.text(fallbackLocal), findsOneWidget);
          // Data de tolerância visível direto no card fechado sem expandir.
          expect(find.text('Tolerância: 20/05/2026'), findsOneWidget);

          await tester.scrollUntilVisible(
            find.text('Ordem: ORD-2026-9004-ROLAGEM-FINAL'),
            180,
            scrollable: _dialogBodyScrollable(),
          );
          await tester.pumpAndSettle();
          expect(
            find.text('Ordem: ORD-2026-9004-ROLAGEM-FINAL'),
            findsOneWidget,
          );
          expect(tester.takeException(), isNull);

          // Mesmo após rolar, Fechar permanece visível e fecha o modal.
          _expectRectInsideNarrowViewport(tester, find.text('Fechar'));
          await tester.tap(find.text('Fechar'));
          await tester.pumpAndSettle();
          expect(find.byType(ActivityGanttOrdensDialog), findsNothing);
        },
      );
    },
  );

  group(
    'ActivityGanttATsDialog — entrada real via ActivityGanttSapCounterCell no Claro estreito (1,6×)',
    () {
      testWidgets(
        'abre com backend falso, valida textos longos, ordem dos 10 campos, rolagem, cópia e Fechar',
        (tester) async {
          final copiedTexts = _installMockClipboard(tester);
          final task = _buildTask(id: 'task-3c-at-1');

          const longAtTextoBreve =
              'Autorização de trabalho para intervenção em barramento de média tensão com bloqueio, aterramento temporário e verificação de ausência de tensão';

          final backend = _FakeSapVinculosBackend(
            atsByTaskId: {
              task.id: [
                AT(
                  id: 'at-1',
                  autorzTrab: 'AT-2026-0001-BARRAMENTO-PRINCIPAL',
                  edificacao: 'H-S-DEMO-EDIFICACAO-PRINCIPAL-NORTE',
                  statusSistema: 'PREP LIBR ENCE-PARCIAL',
                  statusUsuario: 'CRSI',
                  textoBreve: longAtTextoBreve,
                  localInstalacao: 'H-S-DEMO-RB4T03-BARRAMENTO-138KV',
                  cntrTrab: 'MNSE.FTZ.EQUIPE-PROTECAO',
                  cen: 'HL8C',
                  si: '00001299/26H',
                  dataInicio: DateTime(2026, 5, 11),
                  dataFim: DateTime(2026, 5, 14),
                ),
                for (var i = 2; i <= 6; i++)
                  AT(
                    id: 'at-$i',
                    autorzTrab: 'AT-2026-000$i-ROLAGEM',
                    statusSistema: i == 2 ? '   ' : 'CRI.',
                    textoBreve: 'Autorização de trabalho fictícia $i',
                  ),
              ],
            },
          );

          await _pumpClaroEstreito(
            tester,
            child: Builder(
              builder: (cellContext) => ActivityGanttSapCounterCell(
                task: task,
                width: TaskTableColumn.at.width(true),
                isMobile: true,
                icon: Icons.assignment,
                count: 6,
                openCount: 5,
                onTap: () async {
                  final ats = await backend.getATsPorTarefa(task.id);
                  if (!cellContext.mounted || ats.isEmpty) return;
                  await ActivityGanttATsDialog.mostrar(
                    cellContext,
                    ats: ats,
                    task: task,
                  );
                },
              ),
            ),
          );

          await tester.tap(find.byType(ActivityGanttSapCounterCell));
          await tester.pumpAndSettle();

          expect(tester.takeException(), isNull);
          expect(find.byType(ActivityGanttATsDialog), findsOneWidget);
          expect(find.text('ATs Vinculadas'), findsOneWidget);
          expect(find.text('Status: PREP LIBR ENCE-PARCIAL'), findsOneWidget);

          final navyHeader = find.ancestor(
            of: find.text('ATs Vinculadas'),
            matching: find.byWidgetPredicate(
              (widget) =>
                  widget is Container &&
                  widget.color == TFPrimitiveColors.navy800,
            ),
          );
          expect(navyHeader, findsOneWidget);

          _expectRectInsideNarrowViewport(tester, find.byTooltip('Fechar'));
          _expectRectInsideNarrowViewport(tester, find.text('Fechar'));

          // Copia número da AT.
          await tester.tap(find.byTooltip('Copiar AT').first);
          await tester.pump();
          await tester.pump(const Duration(milliseconds: 250));
          expect(copiedTexts, contains('AT-2026-0001-BARRAMENTO-PRINCIPAL'));
          expect(find.text('AT copiada!'), findsOneWidget);

          // Expande o primeiro card e valida os 10 campos na ordem exata.
          await tester.tap(find.text('AT: AT-2026-0001-BARRAMENTO-PRINCIPAL'));
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull);

          _expectOrderedLabels(tester, const [
            'Edificação',
            'Status Sistema',
            'Status Usuário',
            'Texto Breve',
            'Local Instalação',
            'Centro Trabalho',
            'Cen',
            'SI',
            'Data Início',
            'Data Fim',
          ]);
          expect(find.text(longAtTextoBreve), findsOneWidget);
          expect(find.text('11/05/2026'), findsOneWidget);
          expect(find.text('14/05/2026'), findsOneWidget);

          // Recolhe e rola até o último card.
          await tester.tap(find.text('AT: AT-2026-0001-BARRAMENTO-PRINCIPAL'));
          await tester.pumpAndSettle();

          await tester.scrollUntilVisible(
            find.text('AT: AT-2026-0006-ROLAGEM'),
            180,
            scrollable: _dialogBodyScrollable(),
          );
          await tester.pumpAndSettle();
          expect(find.text('AT: AT-2026-0006-ROLAGEM'), findsOneWidget);
          expect(tester.takeException(), isNull);

          await tester.tap(find.text('Fechar'));
          await tester.pumpAndSettle();
          expect(find.byType(ActivityGanttATsDialog), findsNothing);
        },
      );
    },
  );

  group(
    'ActivityGanttSIsDialog — submodal real com backend falso no Claro estreito (1,6×)',
    () {
      testWidgets(
        'abre com backend falso, preserva resumoPeriodo, ordem dos 13 campos, rolagem, cópia e Fechar pelo topo',
        (tester) async {
          final copiedTexts = _installMockClipboard(tester);
          final task = _buildTask(id: 'task-3c-si-1');

          const longSiTextoBreve =
              'Solicitação de intervenção programada com desligamento coordenado de alimentador, manobras operacionais e recomposição assistida';

          final backend = _FakeSapVinculosBackend(
            sisByTaskId: {
              task.id: [
                SI(
                  id: 'si-1',
                  solicitacao: '00001299/26H-INTERVENCAO-PRINCIPAL',
                  tipo: 'T5',
                  statusSistema: 'PREP LIBR',
                  statusUsuario: 'CRSI',
                  textoBreve: longSiTextoBreve,
                  localInstalacao: 'H-S-DEMO-SE-CENTRAL-ALIMENTADOR-07',
                  criadoPor: 'OPERADOR.FICTICIO.PLANEJAMENTO',
                  cntrTrab: 'MNSE.TSA.MANUTENCAO',
                  cen: 'HF5C',
                  atribAT: 'AT-2026-0001-BARRAMENTO-PRINCIPAL',
                  dataInicio: DateTime(2026, 5, 12),
                  horaInicio: '08:30:00',
                  dataFim: DateTime(2026, 5, 13),
                  horaFim: '17:45:00',
                ),
                for (var i = 2; i <= 6; i++)
                  SI(
                    id: 'si-$i',
                    solicitacao: '0000130$i/26H-ROLAGEM',
                    tipo: 'T1',
                    dataInicio: DateTime(2026, 5, 10 + i),
                    horaInicio: '00:00:00',
                    textoBreve: 'SI fictícia para rolagem $i',
                  ),
              ],
            },
          );

          await _pumpClaroEstreito(
            tester,
            child: Builder(
              builder: (buttonContext) => TFButton(
                label: 'Abrir SIs',
                onPressed: () async {
                  final sis = await backend.getSIsPorTarefa(task.id);
                  if (!buttonContext.mounted || sis.isEmpty) return;
                  await ActivityGanttSIsDialog.mostrar(
                    buttonContext,
                    sis: sis,
                    task: task,
                  );
                },
              ),
            ),
          );

          await tester.tap(find.text('Abrir SIs'));
          await tester.pumpAndSettle();

          expect(tester.takeException(), isNull);
          expect(find.byType(ActivityGanttSIsDialog), findsOneWidget);
          expect(find.text('SIs Vinculadas'), findsOneWidget);
          expect(
            find.text(
              'Tipo: T5 · Início: 12/05/2026 08:30 · Fim: 13/05/2026 17:45',
            ),
            findsOneWidget,
          );

          final navyHeader = find.ancestor(
            of: find.text('SIs Vinculadas'),
            matching: find.byWidgetPredicate(
              (widget) =>
                  widget is Container &&
                  widget.color == TFPrimitiveColors.navy800,
            ),
          );
          expect(navyHeader, findsOneWidget);

          _expectRectInsideNarrowViewport(tester, find.byTooltip('Fechar'));
          _expectRectInsideNarrowViewport(tester, find.text('Fechar'));

          // Copia número da SI.
          await tester.tap(find.byTooltip('Copiar SI').first);
          await tester.pump();
          await tester.pump(const Duration(milliseconds: 250));
          expect(copiedTexts, contains('00001299/26H-INTERVENCAO-PRINCIPAL'));
          expect(find.text('SI copiada!'), findsOneWidget);

          // Expande o primeiro card e valida os 13 campos na ordem exata.
          await tester.tap(find.text('SI: 00001299/26H-INTERVENCAO-PRINCIPAL'));
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull);

          _expectOrderedLabels(tester, const [
            'Tipo',
            'Status Sistema',
            'Status Usuário',
            'Texto Breve',
            'Local Instalação',
            'Criado Por',
            'Centro Trabalho',
            'Cen',
            'Atrib AT',
            'Data Início',
            'Hora Início',
            'Data Fim',
            'Hora Fim',
          ]);
          expect(find.text(longSiTextoBreve), findsOneWidget);
          expect(find.text('12/05/2026'), findsOneWidget);
          expect(find.text('08:30'), findsOneWidget);
          expect(find.text('13/05/2026'), findsOneWidget);
          expect(find.text('17:45'), findsOneWidget);

          // Recolhe e rola até o último item.
          await tester.tap(find.text('SI: 00001299/26H-INTERVENCAO-PRINCIPAL'));
          await tester.pumpAndSettle();

          await tester.scrollUntilVisible(
            find.text('SI: 00001306/26H-ROLAGEM'),
            180,
            scrollable: _dialogBodyScrollable(),
          );
          await tester.pumpAndSettle();
          expect(find.text('SI: 00001306/26H-ROLAGEM'), findsOneWidget);
          // Confirma regra de SI.horaInicioFormatada ignorando '00:00:00'.
          expect(find.text('Tipo: T1 · Início: 16/05/2026'), findsOneWidget);
          expect(tester.takeException(), isNull);

          // Fecha pelo botão superior de Fechar.
          _expectRectInsideNarrowViewport(tester, find.byTooltip('Fechar'));
          await tester.tap(find.byTooltip('Fechar'));
          await tester.pumpAndSettle();
          expect(find.byType(ActivityGanttSIsDialog), findsNothing);
        },
      );
    },
  );

  group(
    'Preservação do comportamento legado nos temas Escuro e AXIA',
    () {
      final nonClaroThemes = <({String name, ThemeData theme})>[
        (name: 'Escuro', theme: TaskFlowTheme.dark()),
        (name: 'AXIA', theme: TaskFlowTheme.axia()),
      ];

      for (final entry in nonClaroThemes) {
        testWidgets(
          '${entry.name}: Ordens mantém cabeçalho laranja, ForaToleranciaBadge, sem rodapé Fechar e preserva callback de cópia',
          (tester) async {
            final task = _buildTask(
              id: 'task-legacy-ord-${entry.name}',
              dataInicio: DateTime(2026, 5, 10),
              dataFim: DateTime(2026, 5, 15),
            );
            final copyCalls = <(String, String)>[];
            final backend = _FakeSapVinculosBackend(
              ordensByTaskId: {
                task.id: [
                  Ordem(
                    id: 'ord-leg-1',
                    ordem: 'ORD-LEG-1001',
                    tipo: 'PREV',
                    statusSistema: 'ABER MSPR',
                    statusUsuario: 'REGI',
                    textoBreve: 'Inspeção de rotina',
                    localInstalacao: 'SE-DEMO-01',
                    tolerancia: DateTime(2026, 5, 12),
                  ),
                ],
              },
            );

            await _runExpectingLegacyListTileDiagnostic(tester, () async {
              await _pumpThemeDesktop(
                tester,
                theme: entry.theme,
                child: Builder(
                  builder: (cellContext) => ActivityGanttSapCounterCell(
                    task: task,
                    width: TaskTableColumn.ordem.width(false),
                    icon: Icons.list_alt,
                    count: 1,
                    openCount: 1,
                    useTolerance: true,
                    menorTolerancia: DateTime(2026, 5, 12),
                    onTap: () async {
                      final ordens = await backend.getOrdensPorTarefa(task.id);
                      if (!cellContext.mounted || ordens.isEmpty) return;
                      await ActivityGanttOrdensDialog.mostrar(
                        cellContext,
                        ordens: ordens,
                        task: task,
                        onCopy: (texto, msg) async {
                          copyCalls.add((texto, msg));
                        },
                      );
                    },
                  ),
                ),
              );

              await tester.tap(find.byType(ActivityGanttSapCounterCell));
              await tester.pumpAndSettle();

              expect(find.byType(ActivityGanttOrdensDialog), findsOneWidget);
              expect(
                _legacyHeaderGradientFinder('Ordens Vinculadas', [
                  Colors.orange[600]!,
                  Colors.orange[400]!,
                ]),
                findsOneWidget,
              );
              expect(
                tester.widget<Text>(find.text('Tarefa: ${task.tarefa}')).style?.color,
                Colors.white.withAlpha((255 * 0.9).round()),
              );
              expect(
                find.byWidgetPredicate(
                  (w) => w is Container && w.color == TFPrimitiveColors.navy800,
                ),
                findsNothing,
              );
              expect(find.byType(ForaToleranciaBadge), findsOneWidget);
              expect(find.text('Fechar'), findsNothing);
              expect(find.byTooltip('Fechar'), findsNothing);

              await tester.tap(find.byTooltip('Copiar ordem'));
              await tester.pump();
              expect(copyCalls, [('ORD-LEG-1001', 'Ordem copiada!')]);

              await tester.tap(find.byIcon(Icons.close));
              await tester.pumpAndSettle();
              expect(find.byType(ActivityGanttOrdensDialog), findsNothing);
            });
          },
        );

        testWidgets(
          '${entry.name}: ATs mantém cabeçalho roxo, composição legada sem rodapé Fechar e preserva callback de cópia',
          (tester) async {
            final task = _buildTask(id: 'task-legacy-at-${entry.name}');
            final copyCalls = <(String, String)>[];
            final backend = _FakeSapVinculosBackend(
              atsByTaskId: {
                task.id: [
                  AT(
                    id: 'at-leg-1',
                    autorzTrab: 'AT-LEG-2001',
                    statusSistema: 'PREP',
                    textoBreve: 'AT legada fictícia',
                  ),
                ],
              },
            );

            await _runExpectingLegacyListTileDiagnostic(tester, () async {
              await _pumpThemeDesktop(
                tester,
                theme: entry.theme,
                child: Builder(
                  builder: (cellContext) => ActivityGanttSapCounterCell(
                    task: task,
                    width: TaskTableColumn.at.width(false),
                    icon: Icons.assignment,
                    count: 1,
                    openCount: 1,
                    onTap: () async {
                      final ats = await backend.getATsPorTarefa(task.id);
                      if (!cellContext.mounted || ats.isEmpty) return;
                      await ActivityGanttATsDialog.mostrar(
                        cellContext,
                        ats: ats,
                        task: task,
                        onCopy: (texto, msg) async {
                          copyCalls.add((texto, msg));
                        },
                      );
                    },
                  ),
                ),
              );

              await tester.tap(find.byType(ActivityGanttSapCounterCell));
              await tester.pumpAndSettle();

              expect(find.byType(ActivityGanttATsDialog), findsOneWidget);
              expect(
                _legacyHeaderGradientFinder('ATs Vinculadas', [
                  Colors.purple[600]!,
                  Colors.purple[400]!,
                ]),
                findsOneWidget,
              );
              expect(
                tester.widget<Text>(find.text('Tarefa: ${task.tarefa}')).style?.color,
                Colors.white.withAlpha((255 * 0.9).round()),
              );
              expect(
                find.byWidgetPredicate(
                  (w) => w is Container && w.color == TFPrimitiveColors.navy800,
                ),
                findsNothing,
              );
              expect(find.text('Fechar'), findsNothing);
              expect(find.byIcon(Icons.copy), findsOneWidget);

              await tester.tap(find.byTooltip('Copiar AT'));
              await tester.pump();
              expect(copyCalls, [('AT-LEG-2001', 'AT copiada!')]);

              await tester.tap(find.byIcon(Icons.close));
              await tester.pumpAndSettle();
              expect(find.byType(ActivityGanttATsDialog), findsNothing);
            });
          },
        );

        testWidgets(
          '${entry.name}: SIs mantém cabeçalho teal, composição legada sem rodapé Fechar e preserva callback de cópia',
          (tester) async {
            final task = _buildTask(id: 'task-legacy-si-${entry.name}');
            final copyCalls = <(String, String)>[];
            final backend = _FakeSapVinculosBackend(
              sisByTaskId: {
                task.id: [
                  SI(
                    id: 'si-leg-1',
                    solicitacao: 'SI-LEG-3001',
                    tipo: 'T5',
                    dataInicio: DateTime(2026, 5, 12),
                    horaInicio: '08:00:00',
                  ),
                ],
              },
            );

            await _runExpectingLegacyListTileDiagnostic(tester, () async {
              await _pumpThemeDesktop(
                tester,
                theme: entry.theme,
                child: Builder(
                  builder: (buttonContext) => TFButton(
                    label: 'Abrir SIs',
                    onPressed: () async {
                      final sis = await backend.getSIsPorTarefa(task.id);
                      if (!buttonContext.mounted || sis.isEmpty) return;
                      await ActivityGanttSIsDialog.mostrar(
                        buttonContext,
                        sis: sis,
                        task: task,
                        onCopy: (texto, msg) async {
                          copyCalls.add((texto, msg));
                        },
                      );
                    },
                  ),
                ),
              );

              await tester.tap(find.text('Abrir SIs'));
              await tester.pumpAndSettle();

              expect(find.byType(ActivityGanttSIsDialog), findsOneWidget);
              expect(
                _legacyHeaderGradientFinder('SIs Vinculadas', [
                  Colors.teal[600]!,
                  Colors.teal[400]!,
                ]),
                findsOneWidget,
              );
              expect(
                tester.widget<Text>(find.text('Tarefa: ${task.tarefa}')).style?.color,
                Colors.white.withAlpha((255 * 0.9).round()),
              );
              expect(
                find.byWidgetPredicate(
                  (w) => w is Container && w.color == TFPrimitiveColors.navy800,
                ),
                findsNothing,
              );
              expect(find.text('Fechar'), findsNothing);
              expect(find.byIcon(Icons.info), findsNWidgets(2));

              await tester.tap(find.byTooltip('Copiar SI'));
              await tester.pump();
              expect(copyCalls, [('SI-LEG-3001', 'SI copiada!')]);

              await tester.tap(find.byIcon(Icons.close));
              await tester.pumpAndSettle();
              expect(find.byType(ActivityGanttSIsDialog), findsNothing);
            });
          },
        );
      }
    },
  );
}
