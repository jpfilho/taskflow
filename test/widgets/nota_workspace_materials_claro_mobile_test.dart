import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:task2026/design_system/foundations/tf_breakpoints.dart';
import 'package:task2026/design_system/theme/taskflow_theme_extension.dart';
import 'package:task2026/models/nota_sap_analise.dart';
import 'package:task2026/services/nota_sap_analise_service.dart';
import 'package:task2026/services/theme_service.dart';
import 'package:task2026/widgets/nota_workspace/nota_workspace_materials_tab.dart';

const String _kInstrucaoTexto =
    'Materiais previstos ou reservados para a intervenção. Esta lista é puramente de apoio e NÃO bloqueia a programação da Nota SAP.';

const String _kDescricaoLonga =
    'Disjuntor Tripolar 200A 69kV com conjunto de acionamento motorizado para subestação principal';

const String _kObservacaoLonga =
    'Reserva confirmada no almoxarifado regional aguardando retirada pela equipe de manutenção.';

class _FakeNotaSapAnaliseService implements NotaSapAnaliseService {
  _FakeNotaSapAnaliseService(this._materiais);

  final List<NotaSapMaterial> _materiais;
  int listarCalls = 0;
  int adicionarCalls = 0;
  int atualizarCalls = 0;
  int excluirCalls = 0;

  @override
  Future<List<NotaSapMaterial>> listarMateriais(String notaSapId) async {
    listarCalls++;
    return List<NotaSapMaterial>.from(_materiais);
  }

  @override
  Future<NotaSapMaterial> adicionarMaterial(NotaSapMaterial material) async {
    adicionarCalls++;
    return material;
  }

  @override
  Future<NotaSapMaterial> atualizarMaterial(NotaSapMaterial material) async {
    atualizarCalls++;
    return material;
  }

  @override
  Future<void> excluirMaterial(String materialId, {String? notaSapId}) async {
    excluirCalls++;
  }

  @override
  dynamic noSuchMethod(Invocation invocation) {
    throw UnimplementedError(
      'Método não suportado no fake offline: ${invocation.memberName}',
    );
  }
}

NotaSapMaterial _materialLongo() {
  return const NotaSapMaterial(
    id: 'mat-001',
    notaSapId: 'nota-sap-001',
    analiseId: 'analise-001',
    codigoSap: '10425699',
    descricao: _kDescricaoLonga,
    quantidade: 12.5,
    unidade: 'UN',
    statusMaterial: NotaMaterialStatus.aguardandoMaterial,
    observacao: _kObservacaoLonga,
  );
}

NotaSapMaterial _materialCompacto() {
  return const NotaSapMaterial(
    id: 'mat-002',
    notaSapId: 'nota-sap-001',
    analiseId: 'analise-001',
    codigoSap: '10425700',
    descricao: 'Cabo de cobre 10mm',
    quantidade: 2.0,
    unidade: 'UN',
    statusMaterial: NotaMaterialStatus.disponivel,
  );
}

Future<void> _pumpMaterialsTab(
  WidgetTester tester, {
  required _FakeNotaSapAnaliseService service,
  required AppTheme theme,
  required Size viewportSize,
  double? localWidth,
  double textScaleFactor = 1.0,
}) async {
  await ThemeService.saveTheme(theme);
  expect(ThemeService.getCurrentTheme(), theme);

  tester.view.devicePixelRatio = 1.0;
  tester.view.physicalSize = viewportSize;
  addTearDown(() {
    tester.view.resetPhysicalSize();
    tester.view.resetDevicePixelRatio();
  });

  Widget tab = NotaWorkspaceMaterialsTab(
    key: UniqueKey(),
    notaSapId: 'nota-sap-001',
    analiseId: 'analise-001',
    service: service,
  );

  if (localWidth != null) {
    tab = Align(
      alignment: Alignment.topLeft,
      child: SizedBox(width: localWidth, child: tab),
    );
  }

  await tester.pumpWidget(
    MaterialApp(
      theme: ThemeService.getThemeData(theme),
      builder: (context, child) {
        return MediaQuery(
          data: MediaQuery.of(context).copyWith(
            textScaler: TextScaler.linear(textScaleFactor),
          ),
          child: child!,
        );
      },
      home: Scaffold(body: tab),
    ),
  );
  await tester.pumpAndSettle();
}

Finder _findAdicionarButton() {
  return find.ancestor(
    of: find.text('Adicionar Material'),
    matching: find.byWidgetPredicate((widget) => widget is ElevatedButton),
  );
}

void _expectTextSemCorte(
  WidgetTester tester,
  Finder finder, {
  required Rect bounds,
  bool checkVertical = false,
}) {
  expect(finder, findsOneWidget);
  final textWidget = tester.widget<Text>(finder);
  expect(textWidget.maxLines, isNull);
  expect(textWidget.overflow, isNull);

  final richTextFinder = find.descendant(
    of: finder,
    matching: find.byType(RichText),
  );
  expect(richTextFinder, findsOneWidget);
  final paragraph = tester.renderObject<RenderParagraph>(richTextFinder);
  expect(paragraph.didExceedMaxLines, isFalse);

  final rect = tester.getRect(finder);
  expect(rect.width, greaterThan(0));
  expect(rect.height, greaterThan(0));
  expect(rect.left, greaterThanOrEqualTo(bounds.left - 0.5));
  expect(rect.right, lessThanOrEqualTo(bounds.right + 0.5));
  if (checkVertical) {
    expect(rect.top, greaterThanOrEqualTo(bounds.top - 0.5));
    expect(rect.bottom, lessThanOrEqualTo(bounds.bottom + 0.5));
  }
}

void main() {
  setUp(() async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    await ThemeService.saveTheme(AppTheme.light);
  });

  tearDown(() async {
    await ThemeService.saveTheme(AppTheme.light);
  });

  testWidgets(
    'Claro estreito (360 px, texto 1,0x): cabeçalho e cards empilhados sem corte com Editar/Excluir identificados',
    (tester) async {
      final service = _FakeNotaSapAnaliseService([_materialLongo()]);

      await _pumpMaterialsTab(
        tester,
        service: service,
        theme: AppTheme.light,
        viewportSize: const Size(360, 800),
        textScaleFactor: 1.0,
      );

      expect(tester.takeException(), isNull);
      expect(ThemeService.getCurrentTheme(), AppTheme.light);
      expect(service.listarCalls, 1);

      final tabBounds = tester.getRect(find.byType(NotaWorkspaceMaterialsTab));
      final instrucaoFinder = find.text(_kInstrucaoTexto);
      final addLabelFinder = find.text('Adicionar Material');
      final addButtonFinder = _findAdicionarButton();

      _expectTextSemCorte(tester, instrucaoFinder, bounds: tabBounds);
      _expectTextSemCorte(tester, addLabelFinder, bounds: tabBounds);
      expect(addButtonFinder, findsOneWidget);

      final instrucaoRect = tester.getRect(instrucaoFinder);
      final addButtonRect = tester.getRect(addButtonFinder);
      expect(instrucaoRect.width, greaterThanOrEqualTo(240));
      expect(addButtonRect.top, greaterThanOrEqualTo(instrucaoRect.bottom));
      expect(addButtonRect.right, lessThanOrEqualTo(tabBounds.right + 0.5));

      final cardFinder = find.byType(Card);
      expect(cardFinder, findsOneWidget);
      final cardRect = tester.getRect(cardFinder);

      final sapFinder = find.text('SAP: 10425699');
      final descFinder = find.text(_kDescricaoLonga);
      final statusFinder = find.text(NotaMaterialStatus.aguardandoMaterial.label);
      final qtdFinder = find.text('Quantidade: 12.5 UN');
      final obsFinder = find.text('Obs: $_kObservacaoLonga');

      _expectTextSemCorte(tester, sapFinder, bounds: cardRect, checkVertical: true);
      _expectTextSemCorte(tester, descFinder, bounds: cardRect, checkVertical: true);
      _expectTextSemCorte(tester, statusFinder, bounds: cardRect, checkVertical: true);
      final statusText = tester.widget<Text>(statusFinder);
      expect(
        statusText.style?.color,
        TaskFlowThemeExtension.light().colors.textPrimary,
      );
      expect(statusText.style?.color, isNot(Colors.orange.shade800));
      _expectTextSemCorte(tester, qtdFinder, bounds: cardRect, checkVertical: true);
      _expectTextSemCorte(tester, obsFinder, bounds: cardRect, checkVertical: true);

      final descRect = tester.getRect(descFinder);
      final statusRect = tester.getRect(statusFinder);
      final qtdRect = tester.getRect(qtdFinder);

      expect(descRect.width, greaterThanOrEqualTo(260));
      expect(statusRect.top, greaterThanOrEqualTo(descRect.bottom));
      expect(qtdRect.top, greaterThanOrEqualTo(statusRect.bottom));

      final editFinder = find.byTooltip('Editar');
      final deleteFinder = find.byTooltip('Excluir');
      expect(editFinder, findsOneWidget);
      expect(deleteFinder, findsOneWidget);

      final editRect = tester.getRect(editFinder);
      final deleteRect = tester.getRect(deleteFinder);
      expect(editRect.width, greaterThanOrEqualTo(40));
      expect(editRect.height, greaterThanOrEqualTo(40));
      expect(deleteRect.width, greaterThanOrEqualTo(40));
      expect(deleteRect.height, greaterThanOrEqualTo(40));
      expect(editRect.left, greaterThanOrEqualTo(cardRect.left - 0.5));
      expect(editRect.right, lessThanOrEqualTo(cardRect.right + 0.5));
      expect(editRect.bottom, lessThanOrEqualTo(cardRect.bottom + 0.5));
      expect(deleteRect.right, lessThanOrEqualTo(cardRect.right + 0.5));
      expect(deleteRect.bottom, lessThanOrEqualTo(cardRect.bottom + 0.5));
      expect(qtdRect.overlaps(editRect), isFalse);
      expect(qtdRect.overlaps(deleteRect), isFalse);
      expect(editRect.overlaps(deleteRect), isFalse);
    },
  );

  for (final width in const [360.0, 390.0]) {
    testWidgets(
      'Claro estreito (${width.toInt()} px, texto 1,6x): instrução, ação, descrição/status longos e quantidade sem corte',
      (tester) async {
        final service = _FakeNotaSapAnaliseService([_materialLongo()]);

        await _pumpMaterialsTab(
          tester,
          service: service,
          theme: AppTheme.light,
          viewportSize: Size(width, 844),
          textScaleFactor: 1.6,
        );

        expect(tester.takeException(), isNull);
        expect(ThemeService.getCurrentTheme(), AppTheme.light);

        final tabBounds = tester.getRect(find.byType(NotaWorkspaceMaterialsTab));
        final instrucaoFinder = find.text(_kInstrucaoTexto);
        final addLabelFinder = find.text('Adicionar Material');
        final addButtonFinder = _findAdicionarButton();

        _expectTextSemCorte(tester, instrucaoFinder, bounds: tabBounds);
        _expectTextSemCorte(tester, addLabelFinder, bounds: tabBounds);
        expect(addButtonFinder, findsOneWidget);

        final instrucaoRect = tester.getRect(instrucaoFinder);
        final addButtonRect = tester.getRect(addButtonFinder);
        expect(addButtonRect.top, greaterThanOrEqualTo(instrucaoRect.bottom));
        expect(addButtonRect.left, greaterThanOrEqualTo(tabBounds.left - 0.5));
        expect(addButtonRect.right, lessThanOrEqualTo(tabBounds.right + 0.5));

        final cardRect = tester.getRect(find.byType(Card));
        final descFinder = find.text(_kDescricaoLonga);
        final statusFinder =
            find.text(NotaMaterialStatus.aguardandoMaterial.label);
        final qtdFinder = find.text('Quantidade: 12.5 UN');

        _expectTextSemCorte(
          tester,
          descFinder,
          bounds: cardRect,
          checkVertical: true,
        );
        _expectTextSemCorte(
          tester,
          statusFinder,
          bounds: cardRect,
          checkVertical: true,
        );
        _expectTextSemCorte(
          tester,
          qtdFinder,
          bounds: cardRect,
          checkVertical: true,
        );

        final descRect = tester.getRect(descFinder);
        final statusRect = tester.getRect(statusFinder);
        final qtdRect = tester.getRect(qtdFinder);
        expect(statusRect.top, greaterThanOrEqualTo(descRect.bottom));
        expect(qtdRect.top, greaterThanOrEqualTo(statusRect.bottom));

        final editFinder = find.byTooltip('Editar');
        final deleteFinder = find.byTooltip('Excluir');
        expect(editFinder, findsOneWidget);
        expect(deleteFinder, findsOneWidget);

        final editRect = tester.getRect(editFinder);
        final deleteRect = tester.getRect(deleteFinder);
        expect(editRect.width, greaterThanOrEqualTo(40));
        expect(editRect.height, greaterThanOrEqualTo(40));
        expect(deleteRect.width, greaterThanOrEqualTo(40));
        expect(deleteRect.height, greaterThanOrEqualTo(40));
        expect(editRect.left, greaterThanOrEqualTo(cardRect.left - 0.5));
        expect(editRect.bottom, lessThanOrEqualTo(cardRect.bottom + 0.5));
        expect(deleteRect.right, lessThanOrEqualTo(cardRect.right + 0.5));
        expect(deleteRect.bottom, lessThanOrEqualTo(cardRect.bottom + 0.5));
        expect(qtdRect.overlaps(editRect), isFalse);
        expect(qtdRect.overlaps(deleteRect), isFalse);
        expect(editRect.overlaps(deleteRect), isFalse);
      },
    );
  }

  testWidgets(
    'Claro estreito (360 px): abre e fecha diálogos Adicionar, Editar e Excluir sem cadastrar, editar nem excluir',
    (tester) async {
      final service = _FakeNotaSapAnaliseService([_materialLongo()]);

      await _pumpMaterialsTab(
        tester,
        service: service,
        theme: AppTheme.light,
        viewportSize: const Size(360, 800),
        textScaleFactor: 1.0,
      );

      expect(tester.takeException(), isNull);
      expect(service.listarCalls, 1);

      // 1. Diálogo Adicionar Material -> abrir e fechar em Cancelar
      await tester.ensureVisible(_findAdicionarButton());
      await tester.pumpAndSettle();
      await tester.tap(_findAdicionarButton());
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
      expect(find.byType(AlertDialog), findsOneWidget);
      expect(
        find.descendant(
          of: find.byType(AlertDialog),
          matching: find.text('Adicionar Material'),
        ),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: find.byType(AlertDialog),
          matching: find.text('Adicionar'),
        ),
        findsOneWidget,
      );

      await tester.tap(
        find.descendant(
          of: find.byType(AlertDialog),
          matching: find.text('Cancelar'),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.byType(AlertDialog), findsNothing);
      expect(service.adicionarCalls, 0);
      expect(service.atualizarCalls, 0);
      expect(service.excluirCalls, 0);

      // 2. Diálogo Editar Material -> abrir e fechar em Cancelar
      final editFinder = find.byTooltip('Editar');
      await tester.ensureVisible(editFinder);
      await tester.pumpAndSettle();
      await tester.tap(editFinder);
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
      expect(find.byType(AlertDialog), findsOneWidget);
      expect(
        find.descendant(
          of: find.byType(AlertDialog),
          matching: find.text('Editar Material'),
        ),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: find.byType(AlertDialog),
          matching: find.text('Salvar'),
        ),
        findsOneWidget,
      );

      await tester.tap(
        find.descendant(
          of: find.byType(AlertDialog),
          matching: find.text('Cancelar'),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.byType(AlertDialog), findsNothing);
      expect(service.adicionarCalls, 0);
      expect(service.atualizarCalls, 0);
      expect(service.excluirCalls, 0);

      // 3. Diálogo Excluir Material -> abrir e fechar em Cancelar
      final deleteFinder = find.byTooltip('Excluir');
      await tester.ensureVisible(deleteFinder);
      await tester.pumpAndSettle();
      await tester.tap(deleteFinder);
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
      expect(find.byType(AlertDialog), findsOneWidget);
      expect(
        find.descendant(
          of: find.byType(AlertDialog),
          matching: find.text('Excluir Material'),
        ),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: find.byType(AlertDialog),
          matching: find.textContaining(_kDescricaoLonga),
        ),
        findsOneWidget,
      );

      await tester.tap(
        find.descendant(
          of: find.byType(AlertDialog),
          matching: find.text('Cancelar'),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.byType(AlertDialog), findsNothing);

      expect(service.adicionarCalls, 0);
      expect(service.atualizarCalls, 0);
      expect(service.excluirCalls, 0);
      expect(service.listarCalls, 1);
    },
  );

  testWidgets(
    'Respeita ThemeService.getCurrentTheme() == AppTheme.light e largura local < TFBreakpoints.xs sem alterar AXIA, Escuro, >= xs ou desktop',
    (tester) async {
      // AXIA (mesmo com Brightness.light) em largura estreita mantém layout existente
      final axiaService = _FakeNotaSapAnaliseService([_materialCompacto()]);
      await _pumpMaterialsTab(
        tester,
        service: axiaService,
        theme: AppTheme.axia,
        viewportSize: const Size(440, 800),
      );
      expect(tester.takeException(), isNull);
      expect(
        tester.getRect(_findAdicionarButton()).left,
        greaterThanOrEqualTo(tester.getRect(find.text(_kInstrucaoTexto)).right),
      );
      expect(
        tester.getRect(find.text(NotaMaterialStatus.disponivel.label)).left,
        greaterThanOrEqualTo(tester.getRect(find.text('Cabo de cobre 10mm')).right),
      );

      // Escuro em largura estreita mantém layout existente
      final darkService = _FakeNotaSapAnaliseService([_materialCompacto()]);
      await _pumpMaterialsTab(
        tester,
        service: darkService,
        theme: AppTheme.dark,
        viewportSize: const Size(440, 800),
      );
      expect(tester.takeException(), isNull);
      expect(
        tester.getRect(_findAdicionarButton()).left,
        greaterThanOrEqualTo(tester.getRect(find.text(_kInstrucaoTexto)).right),
      );
      expect(
        tester.getRect(find.text(NotaMaterialStatus.disponivel.label)).left,
        greaterThanOrEqualTo(tester.getRect(find.text('Cabo de cobre 10mm')).right),
      );

      // Claro exatamente em TFBreakpoints.xs (480 px) mantém layout existente
      final xsService = _FakeNotaSapAnaliseService([_materialCompacto()]);
      await _pumpMaterialsTab(
        tester,
        service: xsService,
        theme: AppTheme.light,
        viewportSize: const Size(TFBreakpoints.xs, 800),
      );
      expect(tester.takeException(), isNull);
      expect(
        tester.getRect(_findAdicionarButton()).left,
        greaterThanOrEqualTo(tester.getRect(find.text(_kInstrucaoTexto)).right),
      );
      expect(
        tester.getRect(find.text(NotaMaterialStatus.disponivel.label)).left,
        greaterThanOrEqualTo(tester.getRect(find.text('Cabo de cobre 10mm')).right),
      );

      // Claro com viewport mais largo, mas largura local < TFBreakpoints.xs, ativa modo estreito
      final localNarrowService = _FakeNotaSapAnaliseService([_materialLongo()]);
      await _pumpMaterialsTab(
        tester,
        service: localNarrowService,
        theme: AppTheme.light,
        viewportSize: const Size(640, 800),
        localWidth: 390,
      );
      expect(tester.takeException(), isNull);
      expect(
        tester.getRect(_findAdicionarButton()).top,
        greaterThanOrEqualTo(tester.getRect(find.text(_kInstrucaoTexto)).bottom),
      );
      expect(
        tester.getRect(find.text(NotaMaterialStatus.aguardandoMaterial.label)).top,
        greaterThanOrEqualTo(tester.getRect(find.text(_kDescricaoLonga)).bottom),
      );

      // Desktop (>= 800 px) em Claro preserva a tabela DataTable
      final desktopService = _FakeNotaSapAnaliseService([_materialCompacto()]);
      await _pumpMaterialsTab(
        tester,
        service: desktopService,
        theme: AppTheme.light,
        viewportSize: const Size(1024, 800),
      );
      expect(tester.takeException(), isNull);
      expect(find.byType(DataTable), findsOneWidget);
      expect(find.byType(Card), findsNothing);
    },
  );
}
