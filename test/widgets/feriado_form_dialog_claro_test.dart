import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:task2026/design_system/taskflow_design_system.dart';
import 'package:task2026/models/feriado.dart';
import 'package:task2026/models/local.dart';
import 'package:task2026/services/feriado_service.dart';
import 'package:task2026/services/local_service.dart';
import 'package:task2026/widgets/feriado_form_dialog.dart';

final RegExp _legacy41PxOverflowPattern = RegExp(
  r'RenderFlex overflowed by 41(?:\.\d+)? pixels on the right',
);

List<Local> _buildFictionalTodosLocais() {
  return [
    Local(
      id: 'loc-1',
      local:
          'Subestação Integrada Metropolitana de Extra Alta Tensão 500kV — Pátio Principal',
      regional: 'Regional Sudeste Integrada',
      divisao: 'Divisão de Engenharia e Manutenção',
      segmento: 'Subestações 500kV',
    ),
    Local(
      id: 'loc-2',
      local: 'Subestação Norte Amazônia 230kV',
      regional: 'Regional Norte',
      divisao: 'Divisão Transmissão Norte',
      segmento: 'Linhas de Transmissão',
    ),
    Local(
      id: 'loc-3',
      local: 'Posto Operacional Sul',
      regional: 'Regional Sul',
      divisao: '',
      segmento: '',
    ),
    Local(
      id: 'loc-4',
      local: 'Estação Conversora Centro-Oeste',
      regional: 'Regional Centro-Oeste',
      divisao: 'Divisão Planalto',
      segmento: 'Automação e Proteção',
    ),
    Local(
      id: 'loc-5',
      local: 'Base de Manutenção Litoral Nordeste',
      regional: 'Regional Nordeste',
      divisao: 'Divisão Litoral',
      segmento: 'Operação em Tempo Real',
    ),
  ];
}

List<Local> _buildFictionalLocaisPermitidos() {
  final todos = _buildFictionalTodosLocais();
  return [todos[0], todos[1]];
}

Feriado _buildFictionalFeriado({
  String id = 'fer-1',
  required DateTime data,
  required String descricao,
  required String tipo,
  String? pais = 'Brasil',
  String? estado,
  String? cidade,
  List<String> localIds = const ['loc-1'],
  DateTime? createdAt,
}) {
  final created = createdAt ?? DateTime(2026, 1, 10, 9, 0);
  return Feriado(
    id: id,
    data: data,
    descricao: descricao,
    tipo: tipo,
    pais: pais,
    estado: estado,
    cidade: cidade,
    localIds: localIds,
    createdAt: created,
    updatedAt: created,
  );
}

String _formatDate(DateTime date) {
  return '${date.day.toString().padLeft(2, '0')}/'
      '${date.month.toString().padLeft(2, '0')}/${date.year}';
}

/// Serviço offline fictício para exercitar o ponto de entrada real
/// [FeriadoFormDialog] sem rede, banco, credenciais ou configuração externa.
class _FakeFeriadoService implements FeriadoService {
  final List<Local> locaisPermitidos;
  int failNextCreateCalls;
  int failNextUpdateCalls;
  int createAttempts = 0;
  int updateAttempts = 0;
  final List<Feriado> createdFeriados = [];
  final List<Feriado> updatedFeriados = [];

  _FakeFeriadoService({
    required this.locaisPermitidos,
    this.failNextCreateCalls = 0,
    this.failNextUpdateCalls = 0,
  });

  @override
  Future<List<Local>> getLocaisPermitidosParaUsuarioAtual() async {
    return List<Local>.from(locaisPermitidos);
  }

  @override
  Future<Feriado> createFeriado(Feriado feriado) async {
    createAttempts++;
    if (failNextCreateCalls > 0) {
      failNextCreateCalls--;
      throw Exception('Falha simulada ao criar feriado');
    }
    createdFeriados.add(feriado);
    return feriado;
  }

  @override
  Future<Feriado> updateFeriado(Feriado feriado) async {
    updateAttempts++;
    if (failNextUpdateCalls > 0) {
      failNextUpdateCalls--;
      throw Exception('Falha simulada ao atualizar feriado');
    }
    updatedFeriados.add(feriado);
    return feriado;
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _FakeLocalService implements LocalService {
  final List<Local> todosLocais;

  _FakeLocalService({required this.todosLocais});

  @override
  Future<List<Local>> getAllLocais() async {
    return List<Local>.from(todosLocais);
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _DialogHostHandle {
  final ValueNotifier<EdgeInsets> viewInsets;
  final _FakeFeriadoService feriadoService;
  final _FakeLocalService localService;
  int onSavedCalls = 0;

  _DialogHostHandle({
    required this.viewInsets,
    required this.feriadoService,
    required this.localService,
  });
}

Future<_DialogHostHandle> _pumpFeriadoDialogHost(
  WidgetTester tester, {
  required Size viewportSize,
  double textScale = 1.0,
  double keyboardHeight = 0.0,
  ThemeData? theme,
  Feriado? feriado,
  _FakeFeriadoService? feriadoService,
  _FakeLocalService? localService,
  double? dialogMaxWidth,
}) async {
  tester.view.physicalSize = viewportSize;
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);

  final viewInsets = ValueNotifier<EdgeInsets>(
    EdgeInsets.only(bottom: keyboardHeight),
  );
  addTearDown(viewInsets.dispose);

  final fakeFeriadoService = feriadoService ??
      _FakeFeriadoService(locaisPermitidos: _buildFictionalLocaisPermitidos());
  final fakeLocalService =
      localService ?? _FakeLocalService(todosLocais: _buildFictionalTodosLocais());

  final handle = _DialogHostHandle(
    viewInsets: viewInsets,
    feriadoService: fakeFeriadoService,
    localService: fakeLocalService,
  );

  await tester.pumpWidget(
    MaterialApp(
      key: UniqueKey(),
      theme: theme ?? TaskFlowTheme.light(),
      debugShowCheckedModeBanner: false,
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
      supportedLocales: const [Locale('pt', 'BR')],
      locale: const Locale('pt', 'BR'),
      builder: (context, child) {
        return ValueListenableBuilder<EdgeInsets>(
          valueListenable: viewInsets,
          builder: (context, insets, _) {
            final media = MediaQuery.of(context);
            return FeriadoFormTestScope(
              feriadoService: fakeFeriadoService,
              localService: fakeLocalService,
              dialogMaxWidth: dialogMaxWidth,
              child: MediaQuery(
                data: media.copyWith(
                  textScaler: TextScaler.linear(textScale),
                  viewInsets: insets,
                ),
                child: child!,
              ),
            );
          },
        );
      },
      home: Scaffold(
        body: Builder(
          builder: (context) => Center(
            child: ElevatedButton(
              onPressed: () {
                showDialog<void>(
                  context: context,
                  barrierDismissible: false,
                  builder: (_) => FeriadoFormDialog(
                    feriado: feriado,
                    onSaved: () => handle.onSavedCalls++,
                  ),
                );
              },
              child: const Text('Abrir'),
            ),
          ),
        ),
      ),
    ),
  );

  final openButton = find.text('Abrir');
  expect(openButton.hitTestable(), findsOneWidget);
  await tester.tap(openButton);
  await tester.pumpAndSettle();

  return handle;
}

Finder _dialogScrollViewFinder() => find.byType(SingleChildScrollView);

ScrollableState _dialogScrollableState(WidgetTester tester) {
  final dateLabel = find.text('Data do Feriado *');
  expect(dateLabel, findsOneWidget);
  return Scrollable.of(tester.element(dateLabel), axis: Axis.vertical);
}

Future<void> _revealInDialog(WidgetTester tester, Finder target) async {
  expect(target, findsOneWidget);
  await Scrollable.ensureVisible(
    tester.element(target),
    alignment: 0.5,
    duration: Duration.zero,
  );
  await tester.pumpAndSettle();
}

Future<void> _tapVisibleBodyControl(WidgetTester tester, Finder target) async {
  await _revealInDialog(tester, target);
  final targetRect = tester.getRect(target);
  var clipRect = tester.getRect(_dialogScrollViewFinder());
  final listViewFinder = find.byType(ListView);
  if (listViewFinder.evaluate().isNotEmpty &&
      find
          .descendant(of: listViewFinder, matching: target)
          .evaluate()
          .isNotEmpty) {
    clipRect = clipRect.intersect(tester.getRect(listViewFinder));
  }
  final visibleRect = targetRect.intersect(clipRect);
  expect(
    visibleRect.width,
    greaterThanOrEqualTo(16.0),
    reason: 'Controle deve possuir largura visível clicável no corpo rolável.',
  );
  expect(
    visibleRect.height,
    greaterThanOrEqualTo(16.0),
    reason: 'Controle deve possuir altura visível clicável no corpo rolável.',
  );
  expect(target.hitTestable(), findsOneWidget);
  await tester.tapAt(visibleRect.center);
  await tester.pumpAndSettle();
}

Future<void> _tapVisibleFooterControl(
  WidgetTester tester,
  Finder target, {
  required Size viewport,
  double keyboardHeight = 0.0,
}) async {
  final targetRect = tester.getRect(target);
  final visibleViewport = Rect.fromLTWH(
    0,
    0,
    viewport.width,
    viewport.height - keyboardHeight,
  );
  final visibleRect = targetRect.intersect(visibleViewport);
  expect(visibleRect.width, greaterThanOrEqualTo(24.0));
  expect(visibleRect.height, greaterThanOrEqualTo(24.0));
  expect(target.hitTestable(), findsOneWidget);
  await tester.tapAt(visibleRect.center);
  await tester.pumpAndSettle();
}

Future<void> _enterTextInVisibleField(
  WidgetTester tester,
  Finder fieldFinder,
  String text,
) async {
  await _revealInDialog(tester, fieldFinder);
  expect(fieldFinder.hitTestable(), findsOneWidget);
  await tester.enterText(fieldFinder, text);
  await tester.pumpAndSettle();
}

Finder _bulkActionButton(String label) {
  return find.ancestor(
    of: find.text(label),
    matching: find.byWidgetPredicate((widget) => widget is TextButton),
  );
}

Finder _textFormFieldByHint(String hint) {
  return find.descendant(
    of: find.byWidgetPredicate(
      (widget) => widget is TFTextField && widget.hint == hint,
    ),
    matching: find.byType(TextFormField),
  );
}

FocusNode _focusNodeForTFButton(WidgetTester tester, Finder buttonFinder) {
  final gestureFinder = find.descendant(
    of: buttonFinder,
    matching: find.byType(GestureDetector),
  );
  expect(gestureFinder, findsWidgets);
  return Focus.of(tester.element(gestureFinder.first));
}

void _expectCompleteTFButtonLabel(
  WidgetTester tester,
  Finder buttonFinder,
  String expectedLabel, {
  required bool expectMultiline,
}) {
  final button = tester.widget<TFButton>(buttonFinder);
  expect(button.label, expectedLabel);
  if (expectMultiline) {
    expect(button.fullWidth, isTrue);
    expect(button.allowMultiline, isTrue);
  } else {
    expect(button.allowMultiline, isFalse);
  }
  final textFinder = find.descendant(
    of: buttonFinder,
    matching: find.text(expectedLabel),
  );
  expect(textFinder, findsOneWidget);
  final textWidget = tester.widget<Text>(textFinder);
  if (expectMultiline) {
    expect(textWidget.overflow, isNull);
    expect(textWidget.softWrap, isTrue);
  }
  final paragraph = tester.renderObject<RenderParagraph>(textFinder);
  expect(
    paragraph.didExceedMaxLines,
    isFalse,
    reason: 'Rótulo "$expectedLabel" não deve sofrer truncamento.',
  );
}

void _expectWithinBounds(
  WidgetTester tester,
  Finder finder, {
  required double maxWidth,
  double? maxHeight,
}) {
  final rect = tester.getRect(finder);
  expect(rect.left, greaterThanOrEqualTo(0.0));
  expect(rect.right, lessThanOrEqualTo(maxWidth + 0.5));
  if (maxHeight != null) {
    expect(rect.top, greaterThanOrEqualTo(0.0));
    expect(rect.bottom, lessThanOrEqualTo(maxHeight + 0.5));
  }
}

void main() {
  group('UI-CONF-002.07F — FeriadoFormDialog real (Tema Claro)', () {
    testWidgets(
      '320x640/200% sob teclado: criação e edição com subtítulo no corpo, rolagem visível, foco/teclado e Cancelar/Salvar alcançáveis',
      (tester) async {
        const viewport = Size(320, 640);
        const keyboardHeight = 240.0;
        final visibleBottom = viewport.height - keyboardHeight;
        final todayFormatted = _formatDate(DateTime.now());

        // 1. Criação sob teclado virtual
        final createHost = await _pumpFeriadoDialogHost(
          tester,
          viewportSize: viewport,
          textScale: 2.0,
          keyboardHeight: keyboardHeight,
        );

        expect(tester.takeException(), isNull);
        expect(find.byType(FeriadoFormDialog), findsOneWidget);
        expect(find.byType(TFFormDialog), findsOneWidget);
        expect(find.text('Novo Feriado'), findsOneWidget);
        expect(
          tester.widget<TFFormDialog>(find.byType(TFFormDialog)).subtitle,
          isNull,
        );
        expect(
          find.text('Atualize as datas e as localidades com vigência de feriado.'),
          findsOneWidget,
        );

        final cancelFinder = find.widgetWithText(TFButton, 'Cancelar');
        final createFinder = find.widgetWithText(TFButton, 'Criar Feriado');
        _expectCompleteTFButtonLabel(
          tester,
          cancelFinder,
          'Cancelar',
          expectMultiline: true,
        );
        _expectCompleteTFButtonLabel(
          tester,
          createFinder,
          'Criar Feriado',
          expectMultiline: true,
        );

        final cancelRect = tester.getRect(cancelFinder);
        final createRect = tester.getRect(createFinder);
        expect(cancelRect.bottom, lessThanOrEqualTo(createRect.top));
        expect(cancelRect.height, greaterThanOrEqualTo(44.0));
        expect(createRect.height, greaterThanOrEqualTo(44.0));
        _expectWithinBounds(
          tester,
          cancelFinder,
          maxWidth: viewport.width,
          maxHeight: visibleBottom,
        );
        _expectWithinBounds(
          tester,
          createFinder,
          maxWidth: viewport.width,
          maxHeight: visibleBottom,
        );
        expect(cancelFinder.hitTestable(), findsOneWidget);
        expect(createFinder.hitTestable(), findsOneWidget);

        // Arraste real pela área visível do corpo rolável sob teclado
        final scrollState = _dialogScrollableState(tester);
        expect(scrollState.position.maxScrollExtent, greaterThan(0.0));
        await tester.drag(_dialogScrollViewFinder(), const Offset(0, -110));
        await tester.pumpAndSettle();
        expect(scrollState.position.pixels, greaterThan(0.0));

        // Data e ações em massa empilhadas dentro de 320px
        await _revealInDialog(tester, find.text('Data do Feriado *'));
        _expectWithinBounds(
          tester,
          find.text('Data do Feriado *'),
          maxWidth: viewport.width,
        );
        expect(find.text(todayFormatted), findsOneWidget);

        final selectAllFinder = _bulkActionButton('Selecionar Todos');
        final clearAllFinder = _bulkActionButton('Desmarcar Todos');
        await _revealInDialog(tester, clearAllFinder);
        expect(clearAllFinder.hitTestable(), findsOneWidget);
        _expectWithinBounds(tester, selectAllFinder, maxWidth: viewport.width);
        _expectWithinBounds(tester, clearAllFinder, maxWidth: viewport.width);
        expect(
          tester.getRect(selectAllFinder).bottom,
          lessThanOrEqualTo(tester.getRect(clearAllFinder).top),
        );

        // Foco e Enter em Cancelar fecha sem chamar serviço ou onSaved
        final cancelFocus = _focusNodeForTFButton(tester, cancelFinder);
        final createFocus = _focusNodeForTFButton(tester, createFinder);
        createFocus.requestFocus();
        await tester.pump();
        expect(createFocus.hasFocus, isTrue);

        cancelFocus.requestFocus();
        await tester.pump();
        expect(cancelFocus.hasFocus, isTrue);

        await tester.sendKeyEvent(LogicalKeyboardKey.enter);
        await tester.pumpAndSettle();

        expect(tester.takeException(), isNull);
        expect(find.byType(TFFormDialog), findsNothing);
        expect(createHost.feriadoService.createAttempts, 0);
        expect(createHost.onSavedCalls, 0);

        // 2. Edição em 320x640/200% sob teclado: foco no seletor de data, rolagem, alteração de descrição e Salvar Alterações
        final existing = _buildFictionalFeriado(
          id: 'fer-edit-320',
          data: DateTime(2026, 2, 17),
          descricao:
              'Aniversário Municipal de Emancipação Histórico-Administrativa',
          tipo: 'MUNICIPAL',
          pais: 'Brasil',
          estado: 'MG',
          cidade: 'São Sebastião do Paraíso',
          localIds: const ['loc-1'],
        );
        final editHost = await _pumpFeriadoDialogHost(
          tester,
          viewportSize: viewport,
          textScale: 2.0,
          keyboardHeight: keyboardHeight,
          feriado: existing,
        );

        expect(tester.takeException(), isNull);
        expect(find.text('Editar Feriado'), findsOneWidget);
        final saveFinder = find.widgetWithText(TFButton, 'Salvar Alterações');
        _expectCompleteTFButtonLabel(
          tester,
          saveFinder,
          'Salvar Alterações',
          expectMultiline: true,
        );
        _expectWithinBounds(
          tester,
          saveFinder,
          maxWidth: viewport.width,
          maxHeight: visibleBottom,
        );

        await _revealInDialog(tester, find.text('17/02/2026'));
        final dateFocus = Focus.of(tester.element(find.text('Data do Feriado *')));
        dateFocus.requestFocus();
        await tester.pump();
        expect(dateFocus.hasFocus, isTrue);

        // Navegação por campo de cidade sob teclado
        final cidadeField = _textFormFieldByHint('Ex: São Paulo, Campinas');
        await _enterTextInVisibleField(tester, cidadeField, 'Poços de Caldas');

        await _tapVisibleFooterControl(
          tester,
          saveFinder,
          viewport: viewport,
          keyboardHeight: keyboardHeight,
        );

        expect(tester.takeException(), isNull);
        expect(find.byType(TFFormDialog), findsNothing);
        expect(editHost.feriadoService.updatedFeriados, hasLength(1));
        final updated = editHost.feriadoService.updatedFeriados.single;
        expect(updated.id, existing.id);
        expect(updated.data, existing.data);
        expect(updated.tipo, 'MUNICIPAL');
        expect(updated.estado, 'MG');
        expect(updated.cidade, 'Poços de Caldas');
        expect(updated.localIds, ['loc-1']);
        expect(editHost.onSavedCalls, 1);
      },
    );

    testWidgets(
      '390x844/160% sem e sob teclado: leitura de metadados, tipo MUNICIPAL, busca/limpeza, rolagem sob teclado e criação completa',
      (tester) async {
        const viewport = Size(390, 844);
        const keyboardHeight = 280.0;
        final visibleBottomUnderKeyboard = viewport.height - keyboardHeight;

        final host = await _pumpFeriadoDialogHost(
          tester,
          viewportSize: viewport,
          textScale: 1.6,
        );

        expect(tester.takeException(), isNull);
        expect(
          tester.widget<TFFormDialog>(find.byType(TFFormDialog)).subtitle,
          'Atualize as datas e as localidades com vigência de feriado.',
        );

        final cancelFinder = find.widgetWithText(TFButton, 'Cancelar');
        final createFinder = find.widgetWithText(TFButton, 'Criar Feriado');
        _expectCompleteTFButtonLabel(
          tester,
          cancelFinder,
          'Cancelar',
          expectMultiline: true,
        );
        _expectCompleteTFButtonLabel(
          tester,
          createFinder,
          'Criar Feriado',
          expectMultiline: true,
        );
        expect(cancelFinder.hitTestable(), findsOneWidget);
        expect(createFinder.hitTestable(), findsOneWidget);

        // Metadado parcial formatado sem separador órfão no Tema Claro
        await _revealInDialog(tester, find.text('Posto Operacional Sul'));
        expect(find.text('Regional Sul'), findsOneWidget);
        expect(find.text('Regional Sul •  • '), findsNothing);

        // Ações em massa: limpar e selecionar todos pelas áreas visíveis
        final selectAllFinder = _bulkActionButton('Selecionar Todos');
        final clearAllFinder = _bulkActionButton('Desmarcar Todos');
        await _revealInDialog(tester, clearAllFinder);
        expect(tester.widget<TextButton>(selectAllFinder).onPressed, isNull);
        expect(tester.widget<TextButton>(clearAllFinder).onPressed, isNotNull);

        await _tapVisibleBodyControl(tester, clearAllFinder);
        expect(
          find.text('Locais Aplicáveis (0 selecionados)'),
          findsOneWidget,
        );
        expect(tester.widget<TextButton>(clearAllFinder).onPressed, isNull);

        await _tapVisibleBodyControl(tester, selectAllFinder);
        expect(
          find.text('Locais Aplicáveis (5 selecionados)'),
          findsOneWidget,
        );

        // Tipo de Feriado -> MUNICIPAL exibe Estado (UF), Cidade e restringe locais permitidos
        final tipoDropdown = find.byType(DropdownButton<String>);
        await _tapVisibleBodyControl(tester, tipoDropdown);
        final municipalOption = find.text('MUNICIPAL').last;
        expect(municipalOption.hitTestable(), findsOneWidget);
        await tester.tap(municipalOption);
        await tester.pumpAndSettle();

        expect(find.text('Estado (UF)'), findsOneWidget);
        expect(find.text('Cidade'), findsOneWidget);
        await _revealInDialog(
          tester,
          find.text('Subestação Norte Amazônia 230kV'),
        );
        expect(find.text('Posto Operacional Sul'), findsNothing);

        // Abertura do teclado virtual em 390x844/160%: subtítulo vai para o corpo e navegação permanece fluida
        host.viewInsets.value = const EdgeInsets.only(bottom: keyboardHeight);
        await tester.pumpAndSettle();

        expect(tester.takeException(), isNull);
        expect(
          tester.widget<TFFormDialog>(find.byType(TFFormDialog)).subtitle,
          isNull,
        );
        expect(
          find.text('Atualize as datas e as localidades com vigência de feriado.'),
          findsOneWidget,
        );
        _expectWithinBounds(
          tester,
          cancelFinder,
          maxWidth: viewport.width,
          maxHeight: visibleBottomUnderKeyboard,
        );
        _expectWithinBounds(
          tester,
          createFinder,
          maxWidth: viewport.width,
          maxHeight: visibleBottomUnderKeyboard,
        );

        // Arraste visível sob teclado em 390/160
        final scrollState = _dialogScrollableState(tester);
        final beforeDrag = scrollState.position.pixels;
        await tester.drag(
          _dialogScrollViewFinder(),
          Offset(0, beforeDrag > 40 ? 100 : -100),
        );
        await tester.pumpAndSettle();
        expect(scrollState.position.pixels, isNot(beforeDrag));

        // Busca e limpeza sob teclado
        final searchField = _textFormFieldByHint(
          'Buscar local por nome, regional ou divisão...',
        );
        await _enterTextInVisibleField(tester, searchField, 'Norte');

        final clearSearchBtn = find.byTooltip('Limpar busca');
        await _tapVisibleBodyControl(tester, clearSearchBtn);
        expect(find.byTooltip('Limpar busca'), findsNothing);

        // Preenchimento obrigatório sob teclado e salvamento real
        final descricaoField = _textFormFieldByHint(
          'Ex: Confraternização Universal, Aniversário da Cidade',
        );
        final estadoField = _textFormFieldByHint('Ex: SP, RJ, MG');
        final cidadeField = _textFormFieldByHint('Ex: São Paulo, Campinas');

        await _enterTextInVisibleField(
          tester,
          descricaoField,
          '  Feriado Municipal de Teste  ',
        );
        await _enterTextInVisibleField(tester, estadoField, 'SP');
        await _enterTextInVisibleField(tester, cidadeField, 'Campinas');

        await _tapVisibleFooterControl(
          tester,
          createFinder,
          viewport: viewport,
          keyboardHeight: keyboardHeight,
        );

        expect(tester.takeException(), isNull);
        expect(find.byType(TFFormDialog), findsNothing);
        expect(host.feriadoService.createdFeriados, hasLength(1));
        final created = host.feriadoService.createdFeriados.single;
        expect(created.descricao, 'Feriado Municipal de Teste');
        expect(created.tipo, 'MUNICIPAL');
        expect(created.pais, 'Brasil');
        expect(created.estado, 'SP');
        expect(created.cidade, 'Campinas');
        expect(created.localIds, isNotEmpty);
        expect(host.onSavedCalls, 1);
        expect(find.text('Feriado criado com sucesso'), findsOneWidget);
      },
    );

    testWidgets(
      '768x900/160%: validação de descrição e local obrigatório, foco real nos controles e edição em modo EVENTO',
      (tester) async {
        const viewport = Size(768, 900);

        final createHost = await _pumpFeriadoDialogHost(
          tester,
          viewportSize: viewport,
          textScale: 1.6,
        );

        expect(tester.takeException(), isNull);
        final cancelFinder = find.widgetWithText(TFButton, 'Cancelar');
        final createFinder = find.widgetWithText(TFButton, 'Criar Feriado');
        _expectWithinBounds(
          tester,
          cancelFinder,
          maxWidth: viewport.width,
          maxHeight: viewport.height,
        );
        _expectWithinBounds(
          tester,
          createFinder,
          maxWidth: viewport.width,
          maxHeight: viewport.height,
        );
        expect(
          tester.getRect(cancelFinder).overlaps(tester.getRect(createFinder)),
          isFalse,
        );

        // 1. Validação obrigatória de Descrição mantém diálogo aberto e não chama serviço
        await _tapVisibleFooterControl(tester, createFinder, viewport: viewport);
        expect(find.text('Campo obrigatório'), findsOneWidget);
        expect(createHost.feriadoService.createAttempts, 0);
        expect(createHost.onSavedCalls, 0);

        // 2. Foco real no seletor de data, dropdown de tipo e ação em massa
        await _revealInDialog(tester, find.text('Data do Feriado *'));
        final dateFocus = Focus.of(tester.element(find.text('Data do Feriado *')));
        dateFocus.requestFocus();
        await tester.pump();
        expect(dateFocus.hasFocus, isTrue);

        final tipoDropdown = find.byType(DropdownButton<String>);
        await _revealInDialog(tester, tipoDropdown);
        final tipoFocus = Focus.of(
          tester.element(
            find.descendant(
              of: tipoDropdown,
              matching: find.byIcon(Icons.keyboard_arrow_down_rounded),
            ),
          ),
        );
        tipoFocus.requestFocus();
        await tester.pump();
        expect(tipoFocus.hasFocus, isTrue);

        await _tapVisibleBodyControl(tester, tipoDropdown);
        await tester.tap(find.text('ESTADUAL').last);
        await tester.pumpAndSettle();
        expect(find.text('Estado (UF)'), findsOneWidget);
        expect(find.text('Cidade'), findsNothing);

        // 3. Desmarcar todos bloqueia salvamento por ausência de local aplicável
        final descricaoField = _textFormFieldByHint(
          'Ex: Confraternização Universal, Aniversário da Cidade',
        );
        await _enterTextInVisibleField(tester, descricaoField, 'Feriado Estadual');

        final clearAllFinder = _bulkActionButton('Desmarcar Todos');
        await _revealInDialog(tester, clearAllFinder);
        final clearFocus =
            Focus.of(tester.element(find.text('Desmarcar Todos')));
        clearFocus.requestFocus();
        await tester.pump();
        expect(clearFocus.hasFocus, isTrue);

        await _tapVisibleBodyControl(tester, clearAllFinder);
        await _tapVisibleFooterControl(tester, createFinder, viewport: viewport);
        expect(
          find.text('Por favor, selecione pelo menos um local aplicável'),
          findsOneWidget,
        );
        expect(createHost.feriadoService.createAttempts, 0);

        await tester.pump(const Duration(seconds: 5));
        await tester.pumpAndSettle();

        await _tapVisibleFooterControl(tester, cancelFinder, viewport: viewport);
        expect(find.byType(TFFormDialog), findsNothing);
        expect(createHost.onSavedCalls, 0);

        // 4. Edição em modo EVENTO em 768x900/160%
        final existingEvento = _buildFictionalFeriado(
          id: 'fer-evento-768',
          data: DateTime(2026, 6, 4),
          descricao: 'Parada Programada de Manutenção',
          tipo: 'EVENTO',
          localIds: const ['loc-2'],
        );
        final editHost = await _pumpFeriadoDialogHost(
          tester,
          viewportSize: viewport,
          textScale: 1.6,
          feriado: existingEvento,
        );

        expect(tester.takeException(), isNull);
        final saveFinder = find.widgetWithText(TFButton, 'Salvar Alterações');
        expect(find.text('Estado (UF)'), findsNothing);
        expect(find.text('Cidade'), findsNothing);
        await _tapVisibleFooterControl(tester, saveFinder, viewport: viewport);

        expect(tester.takeException(), isNull);
        expect(find.byType(TFFormDialog), findsNothing);
        expect(editHost.feriadoService.updatedFeriados, hasLength(1));
        expect(editHost.feriadoService.updatedFeriados.single.id, 'fer-evento-768');
        expect(editHost.feriadoService.updatedFeriados.single.localIds, ['loc-2']);
        expect(editHost.onSavedCalls, 1);
      },
    );

    testWidgets(
      '1440x900/100% (Desktop): rodapé e ações em massa em linha única, Scrollbar, DatePicker real, seleção por linha/Checkbox e atualização',
      (tester) async {
        const viewport = Size(1440, 900);
        final existing = _buildFictionalFeriado(
          id: 'fer-desktop-1',
          data: DateTime(2026, 5, 1),
          descricao: 'Feriado Regional Desktop',
          tipo: 'ESTADUAL',
          pais: 'Brasil',
          estado: 'SP',
          localIds: const ['loc-1'],
        );

        final host = await _pumpFeriadoDialogHost(
          tester,
          viewportSize: viewport,
          textScale: 1.0,
          feriado: existing,
        );

        expect(tester.takeException(), isNull);

        // Rodapé em linha única
        final cancelFinder = find.widgetWithText(TFButton, 'Cancelar');
        final saveFinder = find.widgetWithText(TFButton, 'Salvar Alterações');
        _expectCompleteTFButtonLabel(
          tester,
          cancelFinder,
          'Cancelar',
          expectMultiline: false,
        );
        _expectCompleteTFButtonLabel(
          tester,
          saveFinder,
          'Salvar Alterações',
          expectMultiline: false,
        );
        final cancelRect = tester.getRect(cancelFinder);
        final saveRect = tester.getRect(saveFinder);
        expect((cancelRect.center.dy - saveRect.center.dy).abs(), lessThan(2.0));
        expect(cancelRect.right, lessThanOrEqualTo(saveRect.left));
        expect(cancelRect.height, greaterThanOrEqualTo(44.0));
        expect(saveRect.height, greaterThanOrEqualTo(44.0));

        // Ações em massa na mesma linha e Scrollbar no container de locais
        final selectAllFinder = _bulkActionButton('Selecionar Todos');
        final clearAllFinder = _bulkActionButton('Desmarcar Todos');
        await _revealInDialog(tester, clearAllFinder);
        final selectRect = tester.getRect(selectAllFinder);
        final clearRect = tester.getRect(clearAllFinder);
        expect((selectRect.center.dy - clearRect.center.dy).abs(), lessThan(2.0));
        expect(selectRect.right, lessThanOrEqualTo(clearRect.left));
        expect(find.byType(Scrollbar), findsOneWidget);

        // Clique real no seletor de data abre o DatePicker real em pt_BR e atualiza exibição
        await _tapVisibleBodyControl(tester, find.text('01/05/2026'));
        final datePicker = find.byType(DatePickerDialog);
        expect(datePicker, findsOneWidget);
        await tester.tap(
          find.descendant(of: datePicker, matching: find.text('25')),
        );
        await tester.pumpAndSettle();
        await tester.tap(
          find.descendant(of: datePicker, matching: find.text('OK')),
        );
        await tester.pumpAndSettle();
        expect(find.text('25/05/2026'), findsOneWidget);

        // Toggle via Checkbox e via linha pelas áreas visíveis
        final firstLocalText = find.text(
          'Subestação Integrada Metropolitana de Extra Alta Tensão 500kV — Pátio Principal',
        );
        await _revealInDialog(
          tester,
          find.text('Subestação Norte Amazônia 230kV'),
        );
        final checkboxes = find.byType(Checkbox);
        expect(checkboxes, findsNWidgets(2));
        await _tapVisibleBodyControl(tester, checkboxes.at(1));
        expect(
          find.text('Locais Aplicáveis (2 selecionados)'),
          findsOneWidget,
        );

        await _tapVisibleBodyControl(tester, firstLocalText);
        expect(
          find.text('Locais Aplicáveis (1 selecionados)'),
          findsOneWidget,
        );

        await _tapVisibleFooterControl(tester, saveFinder, viewport: viewport);

        expect(tester.takeException(), isNull);
        expect(find.byType(TFFormDialog), findsNothing);
        expect(host.feriadoService.updatedFeriados, hasLength(1));
        final updated = host.feriadoService.updatedFeriados.single;
        expect(updated.id, existing.id);
        expect(updated.data, DateTime(2026, 5, 25));
        expect(updated.localIds, ['loc-2']);
        expect(host.onSavedCalls, 1);
        expect(find.text('Feriado atualizado com sucesso'), findsOneWidget);
      },
    );

    testWidgets(
      'Falha ao salvar preserva dados preenchidos, exibe erro em token Claro, permite nova tentativa e dispara onSaved uma única vez',
      (tester) async {
        const viewport = Size(768, 900);
        final lightDanger = TaskFlowTheme.light()
            .extension<TaskFlowThemeExtension>()!
            .colors
            .danger;

        // 1. Falha + nova tentativa na Criação
        final createService = _FakeFeriadoService(
          locaisPermitidos: _buildFictionalLocaisPermitidos(),
          failNextCreateCalls: 1,
        );
        final createHost = await _pumpFeriadoDialogHost(
          tester,
          viewportSize: viewport,
          textScale: 1.0,
          feriadoService: createService,
        );

        await _enterTextInVisibleField(
          tester,
          _textFormFieldByHint(
            'Ex: Confraternização Universal, Aniversário da Cidade',
          ),
          'Feriado com Retry',
        );
        await _tapVisibleBodyControl(
          tester,
          find.byType(DropdownButton<String>),
        );
        await tester.tap(find.text('MUNICIPAL').last);
        await tester.pumpAndSettle();

        await _enterTextInVisibleField(
          tester,
          _textFormFieldByHint('Ex: SP, RJ, MG'),
          'RJ',
        );
        await _enterTextInVisibleField(
          tester,
          _textFormFieldByHint('Ex: São Paulo, Campinas'),
          'Niterói',
        );

        final createButton = find.widgetWithText(TFButton, 'Criar Feriado');
        await _tapVisibleFooterControl(
          tester,
          createButton,
          viewport: viewport,
        );

        // Primeira tentativa falha: diálogo aberto, dados preservados, callback não chamado
        expect(find.byType(TFFormDialog), findsOneWidget);
        expect(
          find.textContaining('Erro ao salvar feriado:'),
          findsOneWidget,
        );
        final errorSnackBar = tester.widget<SnackBar>(find.byType(SnackBar));
        expect(errorSnackBar.backgroundColor, lightDanger);
        expect(createService.createAttempts, 1);
        expect(createService.createdFeriados, isEmpty);
        expect(createHost.onSavedCalls, 0);
        expect(tester.widget<TFButton>(createButton).loading, isFalse);

        // Dados preservados nos campos
        expect(find.text('Feriado com Retry'), findsOneWidget);
        expect(find.text('RJ'), findsOneWidget);
        expect(find.text('Niterói'), findsOneWidget);

        // Aguarda fechamento do SnackBar de erro antes da nova tentativa
        await tester.pump(const Duration(seconds: 5));
        await tester.pumpAndSettle();

        // Nova tentativa tem sucesso e dispara onSaved exatamente uma vez
        await _tapVisibleFooterControl(
          tester,
          createButton,
          viewport: viewport,
        );

        expect(tester.takeException(), isNull);
        expect(find.byType(TFFormDialog), findsNothing);
        expect(createService.createAttempts, 2);
        expect(createService.createdFeriados, hasLength(1));
        final saved = createService.createdFeriados.single;
        expect(saved.descricao, 'Feriado com Retry');
        expect(saved.tipo, 'MUNICIPAL');
        expect(saved.estado, 'RJ');
        expect(saved.cidade, 'Niterói');
        expect(createHost.onSavedCalls, 1);
        expect(find.text('Feriado criado com sucesso'), findsOneWidget);

        // 2. Falha + nova tentativa na Edição
        final updateService = _FakeFeriadoService(
          locaisPermitidos: _buildFictionalLocaisPermitidos(),
          failNextUpdateCalls: 1,
        );
        final existing = _buildFictionalFeriado(
          id: 'fer-retry-edit',
          data: DateTime(2026, 11, 20),
          descricao: 'Consciência Negra',
          tipo: 'ESTADUAL',
          estado: 'SP',
          localIds: const ['loc-1'],
        );
        final editHost = await _pumpFeriadoDialogHost(
          tester,
          viewportSize: viewport,
          textScale: 1.0,
          feriado: existing,
          feriadoService: updateService,
        );

        await _enterTextInVisibleField(
          tester,
          _textFormFieldByHint(
            'Ex: Confraternização Universal, Aniversário da Cidade',
          ),
          'Dia da Consciência Negra',
        );

        final saveButton = find.widgetWithText(TFButton, 'Salvar Alterações');
        await _tapVisibleFooterControl(tester, saveButton, viewport: viewport);

        expect(find.byType(TFFormDialog), findsOneWidget);
        expect(updateService.updateAttempts, 1);
        expect(editHost.onSavedCalls, 0);
        expect(find.text('Dia da Consciência Negra'), findsOneWidget);

        await tester.pump(const Duration(seconds: 5));
        await tester.pumpAndSettle();

        await _tapVisibleFooterControl(tester, saveButton, viewport: viewport);
        expect(tester.takeException(), isNull);
        expect(find.byType(TFFormDialog), findsNothing);
        expect(updateService.updateAttempts, 2);
        expect(updateService.updatedFeriados, hasLength(1));
        expect(
          updateService.updatedFeriados.single.descricao,
          'Dia da Consciência Negra',
        );
        expect(editHost.onSavedCalls, 1);
      },
    );

    testWidgets(
      'Regra preexistente do checkpoint 9d5af11 em _save: três espaços em País/UF (ESTADUAL) e Cidade (MUNICIPAL) chegam como null nos três temas',
      (tester) async {
        final themes = <String, ThemeData>{
          'light': TaskFlowTheme.light(),
          'dark': TaskFlowTheme.dark(),
          'axia': TaskFlowTheme.axia(),
        };

        for (final entry in themes.entries) {
          // 1. ESTADUAL: vazio bloqueia; País e Estado com três espaços chegam como null
          final estadualHost = await _pumpFeriadoDialogHost(
            tester,
            viewportSize: const Size(1440, 900),
            textScale: 1.0,
            theme: entry.value,
            dialogMaxWidth: entry.key == 'light' ? null : 640.0,
          );

          await _enterTextInVisibleField(
            tester,
            _textFormFieldByHint(
              'Ex: Confraternização Universal, Aniversário da Cidade',
            ),
            'Estadual Espaços ${entry.key}',
          );
          await _tapVisibleBodyControl(
            tester,
            find.byType(DropdownButton<String>),
          );
          await tester.tap(find.text('ESTADUAL').last);
          await tester.pumpAndSettle();

          await _tapVisibleFooterControl(
            tester,
            find.widgetWithText(TFButton, 'Criar Feriado'),
            viewport: const Size(1440, 900),
          );
          expect(
            find.text('País e Estado são obrigatórios para feriado estadual'),
            findsOneWidget,
          );
          expect(estadualHost.feriadoService.createAttempts, 0);

          await tester.pump(const Duration(seconds: 5));
          await tester.pumpAndSettle();

          await _enterTextInVisibleField(
            tester,
            _textFormFieldByHint('Brasil'),
            '   ',
          );
          await _enterTextInVisibleField(
            tester,
            _textFormFieldByHint('Ex: SP, RJ, MG'),
            '   ',
          );

          await _tapVisibleFooterControl(
            tester,
            find.widgetWithText(TFButton, 'Criar Feriado'),
            viewport: const Size(1440, 900),
          );

          expect(tester.takeException(), isNull);
          expect(find.byType(TFFormDialog), findsNothing);
          expect(estadualHost.feriadoService.createdFeriados, hasLength(1));
          expect(estadualHost.feriadoService.createdFeriados.single.pais, isNull);
          expect(
            estadualHost.feriadoService.createdFeriados.single.estado,
            isNull,
          );
          expect(estadualHost.onSavedCalls, 1);

          // 2. MUNICIPAL com País, Estado e Cidade contendo três espaços -> chega como null
          final municipalHost = await _pumpFeriadoDialogHost(
            tester,
            viewportSize: const Size(1440, 900),
            textScale: 1.0,
            theme: entry.value,
            dialogMaxWidth: entry.key == 'light' ? null : 640.0,
          );

          await _enterTextInVisibleField(
            tester,
            _textFormFieldByHint(
              'Ex: Confraternização Universal, Aniversário da Cidade',
            ),
            'Municipal Espaços ${entry.key}',
          );
          await _tapVisibleBodyControl(
            tester,
            find.byType(DropdownButton<String>),
          );
          await tester.tap(find.text('MUNICIPAL').last);
          await tester.pumpAndSettle();

          await _enterTextInVisibleField(
            tester,
            _textFormFieldByHint('Brasil'),
            '   ',
          );
          await _enterTextInVisibleField(
            tester,
            _textFormFieldByHint('Ex: SP, RJ, MG'),
            '   ',
          );
          await _enterTextInVisibleField(
            tester,
            _textFormFieldByHint('Ex: São Paulo, Campinas'),
            '   ',
          );

          await _tapVisibleFooterControl(
            tester,
            find.widgetWithText(TFButton, 'Criar Feriado'),
            viewport: const Size(1440, 900),
          );

          expect(tester.takeException(), isNull);
          expect(find.byType(TFFormDialog), findsNothing);
          expect(municipalHost.feriadoService.createdFeriados, hasLength(1));
          final savedMunicipal =
              municipalHost.feriadoService.createdFeriados.single;
          expect(savedMunicipal.pais, isNull);
          expect(savedMunicipal.estado, isNull);
          expect(savedMunicipal.cidade, isNull);
          expect(municipalHost.onSavedCalls, 1);
        }
      },
    );
  });

  group('UI-CONF-002.07F — Preservação legada (Escuro e AXIA)', () {
    testWidgets(
      '1440x900/100% na largura padrão (540px): registra explicitamente o overflow legado de 41 px na mesma fixture em Escuro e AXIA e compara tema/dimensões',
      (tester) async {
        final fixtureFeriado = _buildFictionalFeriado(
          id: 'fer-legacy-compare',
          data: DateTime(2026, 4, 21),
          descricao: 'Tiradentes Comparativo',
          tipo: 'NACIONAL',
          localIds: const ['loc-1', 'loc-2'],
        );
        final themes = <String, ThemeData>{
          'dark': TaskFlowTheme.dark(),
          'axia': TaskFlowTheme.axia(),
        };
        final dialogRects = <String, Rect>{};
        final resolvedBrightness = <String, Brightness>{};
        final resolvedPrimary = <String, Color>{};

        for (final entry in themes.entries) {
          final captured41PxOverflows = <FlutterErrorDetails>[];
          final previousOnError = FlutterError.onError;
          FlutterError.onError = (FlutterErrorDetails details) {
            if (_legacy41PxOverflowPattern
                .hasMatch(details.exceptionAsString())) {
              captured41PxOverflows.add(details);
              return;
            }
            if (previousOnError != null) {
              previousOnError(details);
            } else {
              FlutterError.presentError(details);
            }
          };

          try {
            await _pumpFeriadoDialogHost(
              tester,
              viewportSize: const Size(1440, 900),
              textScale: 1.0,
              theme: entry.value,
              feriado: fixtureFeriado,
              feriadoService: _FakeFeriadoService(
                locaisPermitidos: _buildFictionalLocaisPermitidos(),
              ),
              localService: _FakeLocalService(
                todosLocais: _buildFictionalTodosLocais(),
              ),
            );

            expect(
              captured41PxOverflows,
              isNotEmpty,
              reason:
                  'Tema ${entry.key} deve reproduzir o overflow legado de 41 px na linha de ações em massa sob maxWidth=540px.',
            );
            expect(
              captured41PxOverflows.every(
                (details) => _legacy41PxOverflowPattern
                    .hasMatch(details.exceptionAsString()),
              ),
              isTrue,
            );

            final dialogFinder = find.byType(TFFormDialog);
            expect(dialogFinder, findsOneWidget);
            expect(tester.widget<TFFormDialog>(dialogFinder).maxWidth, 540.0);
            expect(
              tester.widget<TFFormDialog>(dialogFinder).subtitle,
              'Atualize as datas e as localidades com vigência de feriado.',
            );
            expect(find.byType(TFDropdown<String>), findsOneWidget);
            expect(find.byType(Scrollbar), findsNothing);
            expect(find.text('Regional Sul •  • '), findsOneWidget);

            final deselectText = tester.widget<Text>(
              find.text('Desmarcar Todos'),
            );
            expect(deselectText.style?.color, Colors.red.shade700);

            final context = tester.element(dialogFinder);
            final surfaceFinder = find
                .descendant(
                  of: dialogFinder,
                  matching: find.byType(Container),
                )
                .first;
            final surfaceRect = tester.getRect(surfaceFinder);
            expect(surfaceRect.width, 540.0);
            dialogRects[entry.key] = surfaceRect;
            resolvedBrightness[entry.key] = Theme.of(context).brightness;
            resolvedPrimary[entry.key] = context.tfColors.primary;
          } finally {
            FlutterError.onError = previousOnError;
          }
        }

        // Comparação Escuro vs AXIA com mesmas dimensões, fontes e fixture
        expect(dialogRects['dark'], equals(dialogRects['axia']));
        expect(resolvedBrightness['dark'], Brightness.dark);
        expect(resolvedBrightness['axia'], Brightness.light);
        expect(
          resolvedPrimary['dark'],
          TaskFlowTheme.dark()
              .extension<TaskFlowThemeExtension>()!
              .colors
              .primary,
        );
        expect(
          resolvedPrimary['axia'],
          TaskFlowTheme.axia()
              .extension<TaskFlowThemeExtension>()!
              .colors
              .primary,
        );
        expect(resolvedPrimary['dark'], isNot(equals(resolvedPrimary['axia'])));
      },
    );

    testWidgets(
      '1440x900/100% em largura suficiente (640px) sem suprimir exceções: Escuro e AXIA preservam aparência legada, erro Colors.red e fluxo completo',
      (tester) async {
        final themes = <String, ThemeData>{
          'dark': TaskFlowTheme.dark(),
          'axia': TaskFlowTheme.axia(),
        };
        final dialogRects = <String, Rect>{};

        for (final entry in themes.entries) {
          final service = _FakeFeriadoService(
            locaisPermitidos: _buildFictionalLocaisPermitidos(),
            failNextCreateCalls: 1,
          );
          final host = await _pumpFeriadoDialogHost(
            tester,
            viewportSize: const Size(1440, 900),
            textScale: 1.0,
            theme: entry.value,
            feriadoService: service,
            localService: _FakeLocalService(
              todosLocais: _buildFictionalTodosLocais(),
            ),
            dialogMaxWidth: 640.0,
          );

          // Sem qualquer supressão de exceções
          expect(tester.takeException(), isNull);

          final dialogFinder = find.byType(TFFormDialog);
          expect(dialogFinder, findsOneWidget);
          expect(find.byType(TFDropdown<String>), findsOneWidget);
          expect(find.byType(Scrollbar), findsNothing);
          expect(
            tester.widget<TFFormDialog>(dialogFinder).subtitle,
            'Atualize as datas e as localidades com vigência de feriado.',
          );
          expect(find.text('Regional Sul •  • '), findsOneWidget);
          final surfaceFinder = find
              .descendant(
                of: dialogFinder,
                matching: find.byType(Container),
              )
              .first;
          final surfaceRect = tester.getRect(surfaceFinder);
          expect(surfaceRect.width, 640.0);
          dialogRects[entry.key] = surfaceRect;

          final descricaoField = _textFormFieldByHint(
            'Ex: Confraternização Universal, Aniversário da Cidade',
          );
          await _enterTextInVisibleField(
            tester,
            descricaoField,
            'Tiradentes ${entry.key}',
          );

          // Primeira tentativa falha e mantém Colors.red legado + dados preservados
          final createBtn = find.widgetWithText(TFButton, 'Criar Feriado');
          await _tapVisibleFooterControl(
            tester,
            createBtn,
            viewport: const Size(1440, 900),
          );
          expect(tester.takeException(), isNull);
          expect(find.byType(TFFormDialog), findsOneWidget);
          expect(
            tester.widget<SnackBar>(find.byType(SnackBar)).backgroundColor,
            Colors.red,
          );
          expect(host.onSavedCalls, 0);

          await tester.pump(const Duration(seconds: 5));
          await tester.pumpAndSettle();

          // Nova tentativa conclui com callback único
          await _tapVisibleFooterControl(
            tester,
            createBtn,
            viewport: const Size(1440, 900),
          );
          expect(tester.takeException(), isNull);
          expect(find.byType(TFFormDialog), findsNothing);
          expect(service.createAttempts, 2);
          expect(service.createdFeriados, hasLength(1));
          expect(
            service.createdFeriados.single.descricao,
            'Tiradentes ${entry.key}',
          );
          expect(host.onSavedCalls, 1);
        }

        // Mesma geometria entre Escuro e AXIA na mesma largura, fontes e dados
        expect(dialogRects['dark'], equals(dialogRects['axia']));
      },
    );
  });
}
