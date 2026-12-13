import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:task2026/design_system/foundations/tf_colors.dart';
import 'package:task2026/models/nota_sap.dart';
import 'package:task2026/models/nota_sap_analise.dart';
import 'package:task2026/models/nota_sap_analise_evidencia.dart';
import 'package:task2026/services/nota_sap_analise_service.dart';
import 'package:task2026/services/theme_service.dart';
import 'package:task2026/widgets/nota_workspace/nota_workspace_analysis_tab.dart';

class _FakeNotaSapAnaliseService extends Fake implements NotaSapAnaliseService {
  _FakeNotaSapAnaliseService({
    List<NotaSapAnaliseEvidencia> evidencias = const [],
  }) : _evidencias = evidencias;

  final List<NotaSapAnaliseEvidencia> _evidencias;
  int listarEvidenciasCalls = 0;

  @override
  Future<List<NotaSapAnaliseEvidencia>> listarEvidenciasDaNota(
    String notaSapId,
  ) async {
    listarEvidenciasCalls++;
    return _evidencias;
  }
}

NotaSapAnalise _buildAnalise({
  NotaAnaliseStatus status = NotaAnaliseStatus.emAnalise,
}) {
  return NotaSapAnalise(
    id: 'analise-1',
    notaSapId: 'nota-1',
    numeroNota: '000123456',
    statusAnalise: status,
    analistaNome: 'Maria Souza',
    updatedAt: DateTime(2026, 12, 12, 10, 30),
  );
}

List<NotaSapAnaliseEvidencia> _buildEvidencias() {
  return const [
    NotaSapAnaliseEvidencia(
      id: 'ev-1',
      notaSapId: 'nota-1',
      tipoVinculo: NotaTipoVinculoEvidencia.diagnostico,
      anexoId: 'anx-1',
      anotacaoVersao: 1,
    ),
    NotaSapAnaliseEvidencia(
      id: 'ev-2',
      notaSapId: 'nota-1',
      tipoVinculo: NotaTipoVinculoEvidencia.diagnostico,
      anexoId: 'anx-2',
      anotacaoVersao: 1,
    ),
    NotaSapAnaliseEvidencia(
      id: 'ev-3',
      notaSapId: 'nota-1',
      tipoVinculo: NotaTipoVinculoEvidencia.escopo,
      anexoId: 'anx-3',
      anotacaoVersao: 1,
    ),
    NotaSapAnaliseEvidencia(
      id: 'ev-4',
      notaSapId: 'nota-1',
      tipoVinculo: NotaTipoVinculoEvidencia.materiais,
      anexoId: 'anx-4',
      anotacaoVersao: 1,
    ),
    NotaSapAnaliseEvidencia(
      id: 'ev-5',
      notaSapId: 'nota-1',
      tipoVinculo: NotaTipoVinculoEvidencia.outro,
      anexoId: 'anx-5',
      anotacaoVersao: 1,
    ),
  ];
}

Future<_FakeNotaSapAnaliseService> _pumpAnalysisTab(
  WidgetTester tester, {
  required AppTheme theme,
  required Size surfaceSize,
  double? localWidth,
  double textScale = 1.0,
  NotaSapAnalise? analiseInicial,
  List<NotaSapAnaliseEvidencia> evidencias = const [],
  void Function(bool hasChanges)? onDirtyChanged,
  GlobalKey<NotaWorkspaceAnalysisTabState>? tabKey,
}) async {
  await ThemeService.saveTheme(theme);
  await tester.binding.setSurfaceSize(surfaceSize);
  addTearDown(() => tester.binding.setSurfaceSize(null));

  final fakeService = _FakeNotaSapAnaliseService(evidencias: evidencias);
  final effectiveWidth = localWidth ?? surfaceSize.width;

  await tester.pumpWidget(
    MaterialApp(
      theme: ThemeService.getThemeData(theme),
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(context).copyWith(
          textScaler: TextScaler.linear(textScale),
        ),
        child: child!,
      ),
      home: Scaffold(
        body: Align(
          alignment: Alignment.topLeft,
          child: SizedBox(
            width: effectiveWidth,
            height: surfaceSize.height,
            child: NotaWorkspaceAnalysisTab(
              key: tabKey,
              analiseInicial: analiseInicial,
              notaSapId: analiseInicial?.notaSapId ?? 'nota-1',
              nota: NotaSAP(
                id: analiseInicial?.notaSapId ?? 'nota-1',
                nota: analiseInicial?.numeroNota ?? '000123456',
              ),
              service: fakeService,
              onDirtyChanged: onDirtyChanged,
            ),
          ),
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
  return fakeService;
}

void _expectCountChip(WidgetTester tester, String label, int count) {
  final labelFinder = find.text(label);
  expect(labelFinder, findsOneWidget);
  final labelText = tester.widget<Text>(labelFinder);
  expect(labelText.overflow, isNot(TextOverflow.ellipsis));

  final chipRowFinder = find
      .ancestor(of: labelFinder, matching: find.byType(Row))
      .first;
  expect(
    find.descendant(of: chipRowFinder, matching: find.text('$count')),
    findsOneWidget,
  );
}

void main() {
  setUpAll(() {
    TestWidgetsFlutterBinding.ensureInitialized();
    SharedPreferences.setMockInitialValues({});
  });

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await ThemeService.saveTheme(AppTheme.light);
  });

  tearDown(() async {
    await ThemeService.saveTheme(AppTheme.light);
  });

  group('UI-SAP-006.02 — Cabeçalhos Análise no Claro móvel', () {
    testWidgets(
      'Claro móvel 360 px + 1,6x exibe títulos completos sem elipse, contagens e troca para Aguardando informação com dirty',
      (tester) async {
        final dirtyEvents = <bool>[];
        final tabKey = GlobalKey<NotaWorkspaceAnalysisTabState>();

        final fakeService = await _pumpAnalysisTab(
          tester,
          theme: AppTheme.light,
          surfaceSize: const Size(360, 800),
          textScale: 1.6,
          analiseInicial: _buildAnalise(),
          evidencias: _buildEvidencias(),
          onDirtyChanged: dirtyEvents.add,
          tabKey: tabKey,
        );

        expect(tester.takeException(), isNull);
        expect(fakeService.listarEvidenciasCalls, greaterThanOrEqualTo(1));

        // Cabeçalho Status da Análise no Claro móvel
        final statusLabelFinder = find.text('Status da Análise:');
        expect(statusLabelFinder, findsOneWidget);
        expect(
          tester.widget<Text>(statusLabelFinder).overflow,
          isNot(TextOverflow.ellipsis),
        );

        final dropdownFinder = find.byType(DropdownButton<NotaAnaliseStatus>);
        expect(dropdownFinder, findsOneWidget);
        final dropdownInicial =
            tester.widget<DropdownButton<NotaAnaliseStatus>>(dropdownFinder);
        expect(dropdownInicial.isExpanded, isTrue);
        expect(dropdownInicial.itemHeight, isNull);
        expect(dropdownInicial.value, NotaAnaliseStatus.emAnalise);

        // Cabeçalho Suficiência Técnica sem elipse e com rótulo informativo abaixo
        final suficienciaTitleFinder =
            find.text('Suficiência Técnica — Evidências Associadas');
        final informativoFinder = find.text('Informativo (Não bloqueante)');
        expect(suficienciaTitleFinder, findsOneWidget);
        expect(informativoFinder, findsOneWidget);

        final suficienciaTitle = tester.widget<Text>(suficienciaTitleFinder);
        final informativoText = tester.widget<Text>(informativoFinder);
        expect(suficienciaTitle.overflow, isNot(TextOverflow.ellipsis));
        expect(suficienciaTitle.maxLines, isNull);
        expect(informativoText.overflow, isNot(TextOverflow.ellipsis));
        expect(informativoText.maxLines, isNull);

        final titleRect = tester.getRect(suficienciaTitleFinder);
        final infoRect = tester.getRect(informativoFinder);
        expect(infoRect.top, greaterThanOrEqualTo(titleRect.bottom - 1));

        // Contagens de evidências visíveis e sem elipse
        _expectCountChip(tester, 'Diagnóstico', 2);
        _expectCountChip(tester, 'Escopo', 1);
        _expectCountChip(tester, 'Materiais', 1);
        _expectCountChip(tester, 'Segurança', 0);
        _expectCountChip(tester, 'Desligamento', 0);
        _expectCountChip(tester, 'Acesso', 0);
        _expectCountChip(tester, 'Outras', 1);

        // Troca de status para Aguardando informação ativa dirty sem overflow
        expect(find.text('Alterações não salvas'), findsNothing);
        await tester.tap(dropdownFinder);
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);

        await tester.tap(find.text('Aguardando informação').last);
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);

        final dropdownAtualizado =
            tester.widget<DropdownButton<NotaAnaliseStatus>>(dropdownFinder);
        expect(
          dropdownAtualizado.value,
          NotaAnaliseStatus.aguardandoInformacao,
        );
        expect(find.text('Aguardando informação'), findsOneWidget);
        expect(
          tester.widget<Text>(find.text('Aguardando informação')).overflow,
          isNot(TextOverflow.ellipsis),
        );

        final dirtyFinder = find.text('Alterações não salvas');
        expect(dirtyFinder, findsOneWidget);
        final dirtyText = tester.widget<Text>(dirtyFinder);
        expect(dirtyText.overflow, isNot(TextOverflow.ellipsis));
        expect(
          dirtyText.style?.color,
          TFSemanticColors.light().warningForeground,
        );
        expect(dirtyEvents, contains(true));
        expect(tabKey.currentState?.isDirty, isTrue);

        // Badge dirty empilhado abaixo do seletor no Claro móvel
        final dropdownRect = tester.getRect(dropdownFinder);
        final dirtyRect = tester.getRect(dirtyFinder);
        expect(dirtyRect.top, greaterThanOrEqualTo(dropdownRect.bottom - 1));

        final payload = tabKey.currentState!.buildAnalisePayload(
          notaSapId: 'nota-1',
          numeroNota: '000123456',
        );
        expect(payload.statusAnalise, NotaAnaliseStatus.aguardandoInformacao);
      },
    );

    testWidgets(
      'Claro móvel 390 px + 1,6x preserva alteração local e Aguardando informação sem overflow',
      (tester) async {
        final dirtyEvents = <bool>[];
        final tabKey = GlobalKey<NotaWorkspaceAnalysisTabState>();

        await _pumpAnalysisTab(
          tester,
          theme: AppTheme.light,
          surfaceSize: const Size(390, 844),
          textScale: 1.6,
          analiseInicial: _buildAnalise(
            status: NotaAnaliseStatus.aguardandoInformacao,
          ),
          evidencias: _buildEvidencias(),
          onDirtyChanged: dirtyEvents.add,
          tabKey: tabKey,
        );

        expect(tester.takeException(), isNull);
        expect(find.text('Aguardando informação'), findsOneWidget);
        expect(find.text('Alterações não salvas'), findsNothing);

        final diagnosticoField = find.byType(TextFormField).first;
        await tester.ensureVisible(diagnosticoField);
        await tester.pumpAndSettle();
        await tester.enterText(
          diagnosticoField,
          'Isolador danificado na fase B aguardando confirmação de campo.',
        );
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);

        await tester.ensureVisible(find.text('Status da Análise:'));
        await tester.pumpAndSettle();

        final dirtyFinder = find.text('Alterações não salvas');
        expect(dirtyFinder, findsOneWidget);
        expect(dirtyEvents, contains(true));
        expect(tabKey.currentState?.isDirty, isTrue);

        final dropdownRect =
            tester.getRect(find.byType(DropdownButton<NotaAnaliseStatus>));
        final dirtyRect = tester.getRect(dirtyFinder);
        expect(dirtyRect.top, greaterThanOrEqualTo(dropdownRect.bottom - 1));

        final suficienciaTitle = tester.widget<Text>(
          find.text('Suficiência Técnica — Evidências Associadas'),
        );
        expect(suficienciaTitle.overflow, isNot(TextOverflow.ellipsis));
      },
    );

    testWidgets(
      'Ativação usa largura local < 480 mesmo em viewport desktop no tema Claro',
      (tester) async {
        await _pumpAnalysisTab(
          tester,
          theme: AppTheme.light,
          surfaceSize: const Size(1280, 800),
          localWidth: 390,
          textScale: 1.6,
          analiseInicial: _buildAnalise(),
        );

        expect(tester.takeException(), isNull);

        final dropdown = tester.widget<DropdownButton<NotaAnaliseStatus>>(
          find.byType(DropdownButton<NotaAnaliseStatus>),
        );
        expect(dropdown.isExpanded, isTrue);

        final suficienciaTitle = tester.widget<Text>(
          find.text('Suficiência Técnica — Evidências Associadas'),
        );
        expect(suficienciaTitle.overflow, isNot(TextOverflow.ellipsis));

        final titleRect = tester.getRect(
          find.text('Suficiência Técnica — Evidências Associadas'),
        );
        final infoRect =
            tester.getRect(find.text('Informativo (Não bloqueante)'));
        expect(infoRect.top, greaterThanOrEqualTo(titleRect.bottom - 1));
      },
    );

    testWidgets(
      'Regressão desktop (1366 px) no tema Claro mantém árvore legada dos cabeçalhos',
      (tester) async {
        await _pumpAnalysisTab(
          tester,
          theme: AppTheme.light,
          surfaceSize: const Size(1366, 800),
          analiseInicial: _buildAnalise(),
        );

        expect(tester.takeException(), isNull);

        final dropdownFinder = find.byType(DropdownButton<NotaAnaliseStatus>);
        expect(
          tester
              .widget<DropdownButton<NotaAnaliseStatus>>(dropdownFinder)
              .isExpanded,
          isFalse,
        );

        final titleFinder =
            find.text('Suficiência Técnica — Evidências Associadas');
        final infoFinder = find.text('Informativo (Não bloqueante)');
        expect(
          tester.widget<Text>(titleFinder).overflow,
          TextOverflow.ellipsis,
        );
        expect(
          tester.getRect(infoFinder).left,
          greaterThanOrEqualTo(tester.getRect(titleFinder).right - 1),
        );

        // No desktop, badge dirty permanece ao lado na Row legada
        await tester.tap(dropdownFinder);
        await tester.pumpAndSettle();
        await tester.tap(find.text('Concluída').last);
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);

        final dirtyFinder = find.text('Alterações não salvas');
        expect(dirtyFinder, findsOneWidget);
        expect(
          tester.widget<Text>(dirtyFinder).style?.color,
          Colors.amber.shade900,
        );
        expect(
          tester.getRect(dirtyFinder).left,
          greaterThanOrEqualTo(tester.getRect(dropdownFinder).right - 1),
        );
      },
    );

    testWidgets(
      'Regressão limite 480 px no tema Claro mantém árvore legada (condição é < 480)',
      (tester) async {
        await _pumpAnalysisTab(
          tester,
          theme: AppTheme.light,
          surfaceSize: const Size(480, 800),
          analiseInicial: _buildAnalise(),
        );

        expect(tester.takeException(), isNull);

        final dropdownFinder = find.byType(DropdownButton<NotaAnaliseStatus>);
        final titleFinder =
            find.text('Suficiência Técnica — Evidências Associadas');
        final infoFinder = find.text('Informativo (Não bloqueante)');

        expect(
          tester
              .widget<DropdownButton<NotaAnaliseStatus>>(dropdownFinder)
              .isExpanded,
          isFalse,
        );
        expect(
          tester.widget<Text>(titleFinder).overflow,
          TextOverflow.ellipsis,
        );
        expect(
          tester.getRect(infoFinder).left,
          greaterThanOrEqualTo(tester.getRect(titleFinder).right - 1),
        );
      },
    );

    testWidgets(
      'Regressão Escuro e AXIA com largura local < 480 mantêm árvore legada',
      (tester) async {
        for (final theme in [AppTheme.dark, AppTheme.axia]) {
          await _pumpAnalysisTab(
            tester,
            theme: theme,
            surfaceSize: const Size(440, 800),
            analiseInicial: _buildAnalise(),
            tabKey: GlobalKey<NotaWorkspaceAnalysisTabState>(),
          );

          expect(tester.takeException(), isNull);
          expect(ThemeService.getCurrentTheme(), theme);

          final dropdown = tester.widget<DropdownButton<NotaAnaliseStatus>>(
            find.byType(DropdownButton<NotaAnaliseStatus>),
          );
          expect(dropdown.isExpanded, isFalse);

          final titleFinder =
              find.text('Suficiência Técnica — Evidências Associadas');
          final infoFinder = find.text('Informativo (Não bloqueante)');
          expect(
            tester.widget<Text>(titleFinder).overflow,
            TextOverflow.ellipsis,
          );
          expect(
            tester.getRect(infoFinder).left,
            greaterThanOrEqualTo(tester.getRect(titleFinder).right - 1),
          );
        }
      },
    );
  });
}
