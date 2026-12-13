import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:task2026/design_system/taskflow_design_system.dart';
import 'package:task2026/models/divisao.dart';
import 'package:task2026/models/local.dart';
import 'package:task2026/models/regional.dart';
import 'package:task2026/models/segmento.dart';
import 'package:task2026/widgets/local_form_dialog.dart';

List<Regional> _buildFictionalRegionais() {
  return [
    Regional(
      id: 'reg-1',
      regional: 'Regional Metropolitana Sudeste Integrada de Alta Tensão',
      divisao: 'DIV-SE-500KV',
      empresa: 'Companhia Energética Meridional Operações S.A.',
    ),
    Regional(
      id: 'reg-2',
      regional: 'Regional Norte Amazônia',
      divisao: 'DIV-NO-230KV',
      empresa: 'Transmissão Norte Integrada Ltda.',
    ),
  ];
}

List<Divisao> _buildFictionalDivisoes() {
  return [
    Divisao(
      id: 'div-1',
      divisao: 'Divisão de Engenharia e Manutenção de Subestações',
      regionalId: 'reg-1',
      regional: 'Regional Metropolitana Sudeste Integrada de Alta Tensão',
    ),
    Divisao(
      id: 'div-2',
      divisao: 'Divisão Transmissão Norte',
      regionalId: 'reg-2',
      regional: 'Regional Norte Amazônia',
    ),
  ];
}

List<Segmento> _buildFictionalSegmentos() {
  return [
    Segmento(
      id: 'seg-1',
      segmento: 'Manutenção Preventiva e Corretiva 500kV',
    ),
    Segmento(
      id: 'seg-2',
      segmento: 'Automação e Proteção Digital',
    ),
  ];
}

Local _buildFictionalLocalForEdit() {
  return Local(
    id: 'loc-edit-1',
    local: 'Subestação Integrada Metropolitana 500kV — Pátio Principal',
    descricao: 'Instalação operacional estratégica para seccionamento e manobra',
    localInstalacaoSap: 'BR-SE-500KV-PATIO-PRINCIPAL-001',
    paraTodaRegional: false,
    paraTodaDivisao: false,
    regionalId: 'reg-1',
    divisaoId: 'div-1',
    segmentoId: 'seg-1',
    regional: 'Regional Metropolitana Sudeste Integrada de Alta Tensão',
    divisao: 'Divisão de Engenharia e Manutenção de Subestações',
    segmento: 'Manutenção Preventiva e Corretiva 500kV',
    createdAt: DateTime(2026, 1, 15, 10, 30),
  );
}

class _LocalFormClaroHarness extends StatefulWidget {
  final Local? local;
  final List<Regional> regionais;
  final List<Divisao> divisoes;
  final List<Segmento> segmentos;
  final bool isLoading;

  const _LocalFormClaroHarness({
    this.local,
    required this.regionais,
    required this.divisoes,
    required this.segmentos,
    this.isLoading = false,
  });

  @override
  State<_LocalFormClaroHarness> createState() => _LocalFormClaroHarnessState();
}

class _LocalFormClaroHarnessState extends State<_LocalFormClaroHarness> {
  final _formKey = GlobalKey<FormState>();
  final _localFieldKey = GlobalKey();
  late final TextEditingController _localController;
  late final TextEditingController _descricaoController;
  late final TextEditingController _localInstalacaoSapController;
  late final FocusNode _localFocusNode;

  bool _isSaving = false;
  bool _paraTodaRegional = false;
  bool _paraTodaDivisao = false;
  Regional? _selectedRegional;
  Divisao? _selectedDivisao;
  Segmento? _selectedSegmento;

  @override
  void initState() {
    super.initState();
    _localController = TextEditingController(text: widget.local?.local ?? '');
    _descricaoController =
        TextEditingController(text: widget.local?.descricao ?? '');
    _localInstalacaoSapController =
        TextEditingController(text: widget.local?.localInstalacaoSap ?? '');
    _localFocusNode = FocusNode(debugLabel: 'Local');

    if (widget.local != null) {
      _paraTodaRegional = widget.local!.paraTodaRegional;
      _paraTodaDivisao = widget.local!.paraTodaDivisao;

      if (widget.local!.regionalId != null &&
          widget.local!.regionalId!.isNotEmpty &&
          widget.regionais.isNotEmpty) {
        _selectedRegional = widget.regionais.firstWhere(
          (r) => r.id == widget.local!.regionalId,
          orElse: () => widget.regionais.first,
        );
      }
      if (widget.local!.divisaoId != null &&
          widget.local!.divisaoId!.isNotEmpty &&
          widget.divisoes.isNotEmpty) {
        _selectedDivisao = widget.divisoes.firstWhere(
          (d) => d.id == widget.local!.divisaoId,
          orElse: () => widget.divisoes.first,
        );
      }
      if (widget.local!.segmentoId != null &&
          widget.local!.segmentoId!.isNotEmpty &&
          widget.segmentos.isNotEmpty) {
        _selectedSegmento = widget.segmentos.firstWhere(
          (s) => s.id == widget.local!.segmentoId,
          orElse: () => widget.segmentos.first,
        );
      }
    }
  }

  @override
  void dispose() {
    _localController.dispose();
    _descricaoController.dispose();
    _localInstalacaoSapController.dispose();
    _localFocusNode.dispose();
    super.dispose();
  }

  void _scrollContextIntoView(GlobalKey key) {
    if (key.currentContext == null) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final current = key.currentContext;
      if (current != null) {
        Scrollable.ensureVisible(
          current,
          alignment: 0.15,
          duration: const Duration(milliseconds: 200),
          curve: Curves.easeOut,
        );
      }
    });
  }

  void _save() {
    if (_formKey.currentState!.validate()) {
      if (!_paraTodaRegional &&
          !_paraTodaDivisao &&
          _selectedRegional == null &&
          _selectedDivisao == null &&
          _selectedSegmento == null) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'Selecione pelo menos uma associação (Toda Regional, Toda Divisão, ou uma associação específica)',
            ),
            backgroundColor: Colors.red,
          ),
        );
        return;
      }

      setState(() => _isSaving = true);

      final local = Local(
        id: widget.local?.id ?? '',
        local: _localController.text.trim(),
        descricao: _descricaoController.text.trim().isEmpty
            ? null
            : _descricaoController.text.trim(),
        localInstalacaoSap: _localInstalacaoSapController.text.trim().isEmpty
            ? null
            : _localInstalacaoSapController.text.trim(),
        paraTodaRegional: _paraTodaRegional,
        paraTodaDivisao: _paraTodaDivisao,
        regionalId: _paraTodaRegional ? null : _selectedRegional?.id,
        divisaoId: _paraTodaDivisao ? null : _selectedDivisao?.id,
        segmentoId: _selectedSegmento?.id,
        createdAt: widget.local?.createdAt,
        updatedAt: DateTime.now(),
      );

      Navigator.of(context).pop(local);
    } else if (LocalFormDialogPresentation.isLightTheme(context)) {
      _localFocusNode.requestFocus();
      _scrollContextIntoView(_localFieldKey);
    }
  }

  @override
  Widget build(BuildContext context) {
    return LocalFormDialogPresentation(
      formKey: _formKey,
      localFieldKey: _localFieldKey,
      localFocusNode: _localFocusNode,
      isEditing: widget.local != null,
      localController: _localController,
      descricaoController: _descricaoController,
      localInstalacaoSapController: _localInstalacaoSapController,
      isLoading: widget.isLoading,
      isSaving: _isSaving,
      paraTodaRegional: _paraTodaRegional,
      paraTodaDivisao: _paraTodaDivisao,
      regionais: widget.regionais,
      divisoes: widget.divisoes,
      segmentos: widget.segmentos,
      selectedRegional: _selectedRegional,
      selectedDivisao: _selectedDivisao,
      selectedSegmento: _selectedSegmento,
      onParaTodaRegionalChanged: (val) {
        setState(() {
          _paraTodaRegional = val;
          if (_paraTodaRegional) _selectedRegional = null;
        });
      },
      onParaTodaDivisaoChanged: (val) {
        setState(() {
          _paraTodaDivisao = val;
          if (_paraTodaDivisao) _selectedDivisao = null;
        });
      },
      onRegionalChanged: (value) => setState(() => _selectedRegional = value),
      onDivisaoChanged: (value) => setState(() => _selectedDivisao = value),
      onSegmentoChanged: (value) => setState(() => _selectedSegmento = value),
      onSave: _save,
      onCancel: () => Navigator.of(context).pop(),
    );
  }
}

Future<void> _pumpLocalFormHost(
  WidgetTester tester, {
  required Size viewport,
  double textScale = 1.0,
  double keyboardHeight = 0.0,
  ThemeData? theme,
  Local? local,
  List<Regional>? regionais,
  List<Divisao>? divisoes,
  List<Segmento>? segmentos,
  bool isLoading = false,
  bool settle = true,
  required ValueChanged<Local?> onResult,
}) async {
  tester.view.physicalSize = viewport;
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);

  await tester.pumpWidget(
    MaterialApp(
      theme: theme ?? TaskFlowTheme.light(),
      debugShowCheckedModeBanner: false,
      builder: (context, child) {
        final media = MediaQuery.of(context);
        return MediaQuery(
          data: media.copyWith(
            textScaler: TextScaler.linear(textScale),
            viewInsets: EdgeInsets.only(bottom: keyboardHeight),
          ),
          child: child!,
        );
      },
      home: Scaffold(
        body: Builder(
          builder: (context) => Center(
            child: TextButton(
              onPressed: () async {
                final result = await showDialog<Local>(
                  context: context,
                  barrierDismissible: false,
                  builder: (_) => _LocalFormClaroHarness(
                    local: local,
                    regionais: regionais ?? _buildFictionalRegionais(),
                    divisoes: divisoes ?? _buildFictionalDivisoes(),
                    segmentos: segmentos ?? _buildFictionalSegmentos(),
                    isLoading: isLoading,
                  ),
                );
                onResult(result);
              },
              child: const Text('Abrir'),
            ),
          ),
        ),
      ),
    ),
  );

  if (settle) {
    await tester.pumpAndSettle();
  } else {
    await tester.pump();
  }

  await tester.tap(find.text('Abrir'));
  if (settle) {
    await tester.pumpAndSettle();
  } else {
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 250));
  }
}

Future<void> _scrollIntoView(WidgetTester tester, Finder finder) async {
  expect(finder, findsOneWidget);
  await Scrollable.ensureVisible(
    tester.element(finder),
    alignment: 0.4,
  );
  await tester.pumpAndSettle();
}

FocusNode _focusNodeForTFButton(WidgetTester tester, Finder buttonFinder) {
  final gestureFinder = find.descendant(
    of: buttonFinder,
    matching: find.byType(GestureDetector),
  );
  expect(gestureFinder, findsWidgets);
  return Focus.of(tester.element(gestureFinder.first));
}

void _expectWithinHorizontalViewport(
  WidgetTester tester,
  Finder finder,
  double viewportWidth,
) {
  final rect = tester.getRect(finder);
  expect(rect.left, greaterThanOrEqualTo(0.0));
  expect(rect.right, lessThanOrEqualTo(viewportWidth + 0.5));
}

void _expectFooterActionsReachableAndComplete(
  WidgetTester tester, {
  required String saveLabel,
  required Size viewport,
  double keyboardHeight = 0.0,
  bool? expectStacked,
}) {
  final cancelFinder = find.widgetWithText(TFButton, 'Cancelar');
  final saveFinder = find.widgetWithText(TFButton, saveLabel);
  expect(cancelFinder, findsOneWidget);
  expect(saveFinder, findsOneWidget);
  expect(cancelFinder.hitTestable(), findsOneWidget);
  expect(saveFinder.hitTestable(), findsOneWidget);

  final cancelButton = tester.widget<TFButton>(cancelFinder);
  final saveButton = tester.widget<TFButton>(saveFinder);
  expect(cancelButton.variant, TFButtonVariant.secondary);
  expect(saveButton.variant, TFButtonVariant.primary);

  for (final entry in [(cancelFinder, 'Cancelar'), (saveFinder, saveLabel)]) {
    final textFinder = find.descendant(
      of: entry.$1,
      matching: find.text(entry.$2),
    );
    expect(textFinder, findsOneWidget);
    final paragraph = tester.renderObject<RenderParagraph>(textFinder);
    expect(
      paragraph.didExceedMaxLines,
      isFalse,
      reason: 'Rótulo "${entry.$2}" não deve sofrer truncamento.',
    );
  }

  final cancelRect = tester.getRect(cancelFinder);
  final saveRect = tester.getRect(saveFinder);
  final visibleBottom = viewport.height - keyboardHeight;

  expect(cancelRect.top, greaterThanOrEqualTo(0.0));
  expect(cancelRect.left, greaterThanOrEqualTo(0.0));
  expect(cancelRect.right, lessThanOrEqualTo(viewport.width + 0.5));
  expect(cancelRect.bottom, lessThanOrEqualTo(visibleBottom + 0.5));
  expect(cancelRect.height, greaterThanOrEqualTo(44.0));

  expect(saveRect.top, greaterThanOrEqualTo(0.0));
  expect(saveRect.left, greaterThanOrEqualTo(0.0));
  expect(saveRect.right, lessThanOrEqualTo(viewport.width + 0.5));
  expect(saveRect.bottom, lessThanOrEqualTo(visibleBottom + 0.5));
  expect(saveRect.height, greaterThanOrEqualTo(44.0));

  final stacked = cancelButton.fullWidth;
  if (expectStacked != null) {
    expect(stacked, expectStacked);
  }

  if (stacked) {
    expect(cancelButton.allowMultiline, isTrue);
    expect(saveButton.fullWidth, isTrue);
    expect(saveButton.allowMultiline, isTrue);
    expect(cancelRect.bottom, lessThanOrEqualTo(saveRect.top + 0.5));
  } else {
    expect(cancelButton.allowMultiline, isFalse);
    expect(saveButton.fullWidth, isFalse);
    expect(saveButton.allowMultiline, isFalse);
    expect(cancelRect.right, lessThanOrEqualTo(saveRect.left + 0.5));
    expect((cancelRect.center.dy - saveRect.center.dy).abs(), lessThan(2.0));
  }
}

void main() {
  group('UI-CONF-002.03F — Formulário de Locais (Tema Claro)', () {
    testWidgets(
      '320x640 / 200% com teclado virtual (Criação e Edição): sem overflow, subtítulo no corpo, scroll, foco, rótulos completos e alcance de Cancelar/Salvar',
      (tester) async {
        const viewport = Size(320, 640);
        const keyboardHeight = 240.0;

        // 1. Modo Criação com teclado virtual
        Local? cancelResult = Local(id: 'sentinel', local: 'Sentinel');
        await _pumpLocalFormHost(
          tester,
          viewport: viewport,
          textScale: 2.0,
          keyboardHeight: keyboardHeight,
          onResult: (value) => cancelResult = value,
        );

        expect(tester.takeException(), isNull);
        expect(find.byType(TFFormDialog), findsOneWidget);
        expect(find.text('Novo Local'), findsOneWidget);

        // Subtítulo movido para o corpo rolável em tela compacta com teclado
        final dialog = tester.widget<TFFormDialog>(find.byType(TFFormDialog));
        expect(dialog.subtitle, isNull);
        expect(
          find.text(
            'Atualize as informações do local e suas associações operacionais.',
          ),
          findsOneWidget,
        );

        _expectFooterActionsReachableAndComplete(
          tester,
          saveLabel: 'Criar Local',
          viewport: viewport,
          keyboardHeight: keyboardHeight,
          expectStacked: true,
        );

        // Todos os rótulos alcançáveis via scroll e dentro de 320px sem corte horizontal
        for (final label in [
          'Local',
          'Descrição',
          'Local de Instalação SAP',
          'Escopo de Associação',
          'Para Toda Regional',
          'Para Toda Divisão',
          'Associações Específicas',
          'Regional Específica',
          'Divisão Específica',
          'Segmento Específico',
        ]) {
          final labelFinder = find.text(label);
          await _scrollIntoView(tester, labelFinder);
          _expectWithinHorizontalViewport(tester, labelFinder, viewport.width);
        }

        // Foco e ativação por Enter em Cancelar fecha retornando null
        final cancelFinder = find.widgetWithText(TFButton, 'Cancelar');
        final createFinder = find.widgetWithText(TFButton, 'Criar Local');
        final cancelFocus = _focusNodeForTFButton(tester, cancelFinder);
        final createFocus = _focusNodeForTFButton(tester, createFinder);
        expect(cancelFocus.canRequestFocus, isTrue);
        expect(createFocus.canRequestFocus, isTrue);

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
        expect(cancelResult, isNull);

        // 2. Modo Edição com teclado virtual: preserva dados e ativa Salvar Alterações via Espaço
        final existing = _buildFictionalLocalForEdit();
        Local? savedEdit;
        await _pumpLocalFormHost(
          tester,
          viewport: viewport,
          textScale: 2.0,
          keyboardHeight: keyboardHeight,
          local: existing,
          onResult: (value) => savedEdit = value,
        );

        expect(tester.takeException(), isNull);
        expect(find.text('Editar Local'), findsOneWidget);
        _expectFooterActionsReachableAndComplete(
          tester,
          saveLabel: 'Salvar Alterações',
          viewport: viewport,
          keyboardHeight: keyboardHeight,
          expectStacked: true,
        );

        final saveFinder = find.widgetWithText(TFButton, 'Salvar Alterações');
        final saveFocus = _focusNodeForTFButton(tester, saveFinder);
        saveFocus.requestFocus();
        await tester.pump();
        expect(saveFocus.hasFocus, isTrue);

        await tester.sendKeyEvent(LogicalKeyboardKey.space);
        await tester.pumpAndSettle();

        expect(tester.takeException(), isNull);
        expect(savedEdit, isNotNull);
        expect(savedEdit!.id, existing.id);
        expect(savedEdit!.local, existing.local);
        expect(savedEdit!.descricao, existing.descricao);
        expect(savedEdit!.localInstalacaoSap, existing.localInstalacaoSap);
        expect(savedEdit!.paraTodaRegional, isFalse);
        expect(savedEdit!.paraTodaDivisao, isFalse);
        expect(savedEdit!.regionalId, 'reg-1');
        expect(savedEdit!.divisaoId, 'div-1');
        expect(savedEdit!.segmentoId, 'seg-1');
        expect(savedEdit!.createdAt, existing.createdAt);
      },
    );

    testWidgets(
      '390x844 / 160%: criação e edição completas com instalação SAP e seletores Regional, Divisão e Segmento sem overflow',
      (tester) async {
        const viewport = Size(390, 844);
        final regionais = _buildFictionalRegionais();
        final divisoes = _buildFictionalDivisoes();
        final segmentos = _buildFictionalSegmentos();

        // 1. Criação com preenchimento completo e seleção nos 3 dropdowns
        Local? created;
        await _pumpLocalFormHost(
          tester,
          viewport: viewport,
          textScale: 1.6,
          regionais: regionais,
          divisoes: divisoes,
          segmentos: segmentos,
          onResult: (value) => created = value,
        );

        expect(tester.takeException(), isNull);
        _expectFooterActionsReachableAndComplete(
          tester,
          saveLabel: 'Criar Local',
          viewport: viewport,
        );

        final textFields = find.byType(TextFormField);
        await _scrollIntoView(tester, textFields.at(0));
        await tester.enterText(textFields.at(0), '  Subestação Litoral Sul  ');
        await _scrollIntoView(tester, textFields.at(1));
        await tester.enterText(textFields.at(1), '  Acesso pela rodovia km 12  ');
        await _scrollIntoView(tester, textFields.at(2));
        await tester.enterText(textFields.at(2), '  BR-SU-230KV-099  ');
        await tester.pumpAndSettle();

        // Seleciona Regional Específica (texto longo multilinha no menu)
        final regionalDropdown = find.byType(DropdownButton<Regional>);
        await _scrollIntoView(tester, regionalDropdown);
        _expectWithinHorizontalViewport(tester, regionalDropdown, viewport.width);
        await tester.tap(regionalDropdown);
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);

        final regionalOptionText =
            LocalFormDialogPresentation.formatRegional(regionais.first);
        final regionalOption = find.text(regionalOptionText).last;
        await tester.ensureVisible(regionalOption);
        await tester.pumpAndSettle();
        await tester.tap(regionalOption);
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);

        // Seleciona Divisão Específica
        final divisaoDropdown = find.byType(DropdownButton<Divisao>);
        await _scrollIntoView(tester, divisaoDropdown);
        _expectWithinHorizontalViewport(tester, divisaoDropdown, viewport.width);
        await tester.tap(divisaoDropdown);
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);

        final divisaoOptionText =
            LocalFormDialogPresentation.formatDivisao(divisoes.first);
        final divisaoOption = find.text(divisaoOptionText).last;
        await tester.ensureVisible(divisaoOption);
        await tester.pumpAndSettle();
        await tester.tap(divisaoOption);
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);

        // Seleciona Segmento Específico
        final segmentoDropdown = find.byType(DropdownButton<Segmento>);
        await _scrollIntoView(tester, segmentoDropdown);
        _expectWithinHorizontalViewport(tester, segmentoDropdown, viewport.width);
        await tester.tap(segmentoDropdown);
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);

        final segmentoOption = find.text(segmentos.last.segmento).last;
        await tester.ensureVisible(segmentoOption);
        await tester.pumpAndSettle();
        await tester.tap(segmentoOption);
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);

        await tester.tap(find.widgetWithText(TFButton, 'Criar Local'));
        await tester.pumpAndSettle();

        expect(tester.takeException(), isNull);
        expect(created, isNotNull);
        expect(created!.id, '');
        expect(created!.local, 'Subestação Litoral Sul');
        expect(created!.descricao, 'Acesso pela rodovia km 12');
        expect(created!.localInstalacaoSap, 'BR-SU-230KV-099');
        expect(created!.paraTodaRegional, isFalse);
        expect(created!.paraTodaDivisao, isFalse);
        expect(created!.regionalId, 'reg-1');
        expect(created!.divisaoId, 'div-1');
        expect(created!.segmentoId, 'seg-2');

        // 2. Edição alterando instalação SAP
        final existing = _buildFictionalLocalForEdit();
        Local? edited;
        await _pumpLocalFormHost(
          tester,
          viewport: viewport,
          textScale: 1.6,
          local: existing,
          regionais: regionais,
          divisoes: divisoes,
          segmentos: segmentos,
          onResult: (value) => edited = value,
        );

        expect(tester.takeException(), isNull);
        _expectFooterActionsReachableAndComplete(
          tester,
          saveLabel: 'Salvar Alterações',
          viewport: viewport,
        );

        final editFields = find.byType(TextFormField);
        await _scrollIntoView(tester, editFields.at(2));
        await tester.enterText(editFields.at(2), 'BR-SE-500KV-REV02');
        await tester.pumpAndSettle();

        await tester.tap(find.widgetWithText(TFButton, 'Salvar Alterações'));
        await tester.pumpAndSettle();

        expect(tester.takeException(), isNull);
        expect(edited, isNotNull);
        expect(edited!.id, existing.id);
        expect(edited!.localInstalacaoSap, 'BR-SE-500KV-REV02');
        expect(edited!.regionalId, 'reg-1');
        expect(edited!.divisaoId, 'div-1');
        expect(edited!.segmentoId, 'seg-1');
      },
    );

    testWidgets(
      '768x900 / 160%: criação e edição preservam shell TFDS, subtítulo no cabeçalho, seletores e ações alcançáveis sem overflow',
      (tester) async {
        const viewport = Size(768, 900);

        // Criação
        Local? cancelResult = Local(id: 'sentinel', local: 'Sentinel');
        await _pumpLocalFormHost(
          tester,
          viewport: viewport,
          textScale: 1.6,
          onResult: (value) => cancelResult = value,
        );

        expect(tester.takeException(), isNull);
        final createDialog =
            tester.widget<TFFormDialog>(find.byType(TFFormDialog));
        expect(
          createDialog.subtitle,
          'Atualize as informações do local e suas associações operacionais.',
        );
        _expectFooterActionsReachableAndComplete(
          tester,
          saveLabel: 'Criar Local',
          viewport: viewport,
        );

        for (final label in [
          'Local',
          'Descrição',
          'Local de Instalação SAP',
          'Regional Específica',
          'Divisão Específica',
          'Segmento Específico',
        ]) {
          final finder = find.text(label);
          await _scrollIntoView(tester, finder);
          _expectWithinHorizontalViewport(tester, finder, viewport.width);
        }

        await tester.tap(find.widgetWithText(TFButton, 'Cancelar'));
        await tester.pumpAndSettle();
        expect(cancelResult, isNull);

        // Edição
        final existing = _buildFictionalLocalForEdit();
        Local? saved;
        await _pumpLocalFormHost(
          tester,
          viewport: viewport,
          textScale: 1.6,
          local: existing,
          onResult: (value) => saved = value,
        );

        expect(tester.takeException(), isNull);
        expect(find.text('Editar Local'), findsOneWidget);
        _expectFooterActionsReachableAndComplete(
          tester,
          saveLabel: 'Salvar Alterações',
          viewport: viewport,
        );

        await tester.tap(find.widgetWithText(TFButton, 'Salvar Alterações'));
        await tester.pumpAndSettle();
        expect(saved?.id, existing.id);
      },
    );

    testWidgets(
      '1440x900 / 100%: desktop mantém rodapé em linha única, foco nos controles e fluxos de criação/edição/cancelar',
      (tester) async {
        const viewport = Size(1440, 900);

        // Criação + Cancelar
        Local? cancelResult = Local(id: 'sentinel', local: 'Sentinel');
        await _pumpLocalFormHost(
          tester,
          viewport: viewport,
          textScale: 1.0,
          onResult: (value) => cancelResult = value,
        );

        expect(tester.takeException(), isNull);
        final dialog = tester.widget<TFFormDialog>(find.byType(TFFormDialog));
        expect(
          dialog.subtitle,
          'Atualize as informações do local e suas associações operacionais.',
        );
        _expectFooterActionsReachableAndComplete(
          tester,
          saveLabel: 'Criar Local',
          viewport: viewport,
          expectStacked: false,
        );

        // Foco nos seletores habilitados e botões do rodapé
        final regionalFocus = tester
            .widget<DropdownButton<Regional>>(
              find.byType(DropdownButton<Regional>),
            )
            .focusNode!;
        regionalFocus.requestFocus();
        await tester.pump();
        expect(regionalFocus.hasFocus, isTrue);

        final cancelFinder = find.widgetWithText(TFButton, 'Cancelar');
        final cancelFocus = _focusNodeForTFButton(tester, cancelFinder);
        cancelFocus.requestFocus();
        await tester.pump();
        expect(cancelFocus.hasFocus, isTrue);

        await tester.tap(cancelFinder);
        await tester.pumpAndSettle();
        expect(cancelResult, isNull);

        // Edição + Salvar
        final existing = _buildFictionalLocalForEdit();
        Local? edited;
        await _pumpLocalFormHost(
          tester,
          viewport: viewport,
          textScale: 1.0,
          local: existing,
          onResult: (value) => edited = value,
        );

        expect(tester.takeException(), isNull);
        _expectFooterActionsReachableAndComplete(
          tester,
          saveLabel: 'Salvar Alterações',
          viewport: viewport,
          expectStacked: false,
        );

        await tester.tap(find.widgetWithText(TFButton, 'Salvar Alterações'));
        await tester.pumpAndSettle();
        expect(edited?.id, existing.id);
        expect(edited?.localInstalacaoSap, existing.localInstalacaoSap);
      },
    );

    testWidgets(
      'Preserva validadores, modos Toda Regional / Toda Divisão, limpeza em cascata e payload exato',
      (tester) async {
        const viewport = Size(390, 844);
        final regionais = _buildFictionalRegionais();
        final divisoes = _buildFictionalDivisoes();
        final segmentos = _buildFictionalSegmentos();

        Local? saved;
        await _pumpLocalFormHost(
          tester,
          viewport: viewport,
          textScale: 1.6,
          regionais: regionais,
          divisoes: divisoes,
          segmentos: segmentos,
          onResult: (value) => saved = value,
        );

        // 1. Validador obrigatório de Local bloqueia envio e foca o campo Local
        await tester.tap(find.widgetWithText(TFButton, 'Criar Local'));
        await tester.pumpAndSettle();

        expect(find.text('Campo obrigatório'), findsOneWidget);
        expect(find.byType(TFFormDialog), findsOneWidget);
        expect(saved, isNull);
        final localFocus = tester
            .widget<TFTextField>(find.byType(TFTextField).first)
            .focusNode;
        expect(localFocus?.hasFocus, isTrue);

        // 2. Local preenchido sem associação dispara validação de associação original
        final textFields = find.byType(TextFormField);
        await _scrollIntoView(tester, textFields.at(0));
        await tester.enterText(textFields.at(0), 'Pátio Central');
        await _scrollIntoView(tester, textFields.at(2));
        await tester.enterText(textFields.at(2), 'BR-PC-001');
        await tester.pumpAndSettle();

        await tester.tap(find.widgetWithText(TFButton, 'Criar Local'));
        await tester.pumpAndSettle();

        expect(
          find.text(
            'Selecione pelo menos uma associação (Toda Regional, Toda Divisão, ou uma associação específica)',
          ),
          findsOneWidget,
        );
        expect(find.byType(TFFormDialog), findsOneWidget);
        expect(saved, isNull);

        // 3. Seleciona Regional, Divisão e Segmento específicos primeiro
        final regionalDropdown = find.byType(DropdownButton<Regional>);
        await _scrollIntoView(tester, regionalDropdown);
        await tester.tap(regionalDropdown);
        await tester.pumpAndSettle();
        final regionalOption = find
            .text(LocalFormDialogPresentation.formatRegional(regionais.last))
            .last;
        await tester.ensureVisible(regionalOption);
        await tester.pumpAndSettle();
        await tester.tap(regionalOption);
        await tester.pumpAndSettle();

        final divisaoDropdown = find.byType(DropdownButton<Divisao>);
        await _scrollIntoView(tester, divisaoDropdown);
        await tester.tap(divisaoDropdown);
        await tester.pumpAndSettle();
        final divisaoOption = find
            .text(LocalFormDialogPresentation.formatDivisao(divisoes.last))
            .last;
        await tester.ensureVisible(divisaoOption);
        await tester.pumpAndSettle();
        await tester.tap(divisaoOption);
        await tester.pumpAndSettle();

        final segmentoDropdown = find.byType(DropdownButton<Segmento>);
        await _scrollIntoView(tester, segmentoDropdown);
        await tester.tap(segmentoDropdown);
        await tester.pumpAndSettle();
        final segmentoOption = find.text(segmentos.first.segmento).last;
        await tester.ensureVisible(segmentoOption);
        await tester.pumpAndSettle();
        await tester.tap(segmentoOption);
        await tester.pumpAndSettle();

        expect(
          tester.widget<DropdownButton<Regional>>(regionalDropdown).value?.id,
          'reg-2',
        );
        expect(
          tester.widget<DropdownButton<Divisao>>(divisaoDropdown).value?.id,
          'div-2',
        );
        expect(
          tester.widget<DropdownButton<Segmento>>(segmentoDropdown).value?.id,
          'seg-1',
        );

        // 4. Ativar Para Toda Regional limpa Regional em cascata e desabilita seletor
        final todaRegionalSwitch = find.text('Para Toda Regional');
        await _scrollIntoView(tester, todaRegionalSwitch);
        await tester.tap(todaRegionalSwitch);
        await tester.pumpAndSettle();

        final regionalAfterToggle =
            tester.widget<DropdownButton<Regional>>(regionalDropdown);
        expect(regionalAfterToggle.value, isNull);
        expect(regionalAfterToggle.onChanged, isNull);
        expect(find.text('Abrange todas as regionais'), findsOneWidget);
        // Divisão e Segmento permanecem preservados
        expect(
          tester.widget<DropdownButton<Divisao>>(divisaoDropdown).value?.id,
          'div-2',
        );
        expect(
          tester.widget<DropdownButton<Segmento>>(segmentoDropdown).value?.id,
          'seg-1',
        );

        // 5. Ativar Para Toda Divisão limpa Divisão em cascata e desabilita seletor
        final todaDivisaoSwitch = find.text('Para Toda Divisão');
        await _scrollIntoView(tester, todaDivisaoSwitch);
        await tester.tap(todaDivisaoSwitch);
        await tester.pumpAndSettle();

        final divisaoAfterToggle =
            tester.widget<DropdownButton<Divisao>>(divisaoDropdown);
        expect(divisaoAfterToggle.value, isNull);
        expect(divisaoAfterToggle.onChanged, isNull);
        expect(find.text('Abrange todas as divisões'), findsOneWidget);
        expect(
          tester.widget<DropdownButton<Segmento>>(segmentoDropdown).value?.id,
          'seg-1',
        );

        // 6. Salvar confirma payload exato
        await tester.tap(find.widgetWithText(TFButton, 'Criar Local'));
        await tester.pumpAndSettle();

        expect(tester.takeException(), isNull);
        expect(saved, isNotNull);
        expect(saved!.local, 'Pátio Central');
        expect(saved!.descricao, isNull);
        expect(saved!.localInstalacaoSap, 'BR-PC-001');
        expect(saved!.paraTodaRegional, isTrue);
        expect(saved!.paraTodaDivisao, isTrue);
        expect(saved!.regionalId, isNull);
        expect(saved!.divisaoId, isNull);
        expect(saved!.segmentoId, 'seg-1');
      },
    );

    testWidgets(
      '320x640 / 200%: estado de carregamento dos seletores renderiza sem overflow',
      (tester) async {
        const viewport = Size(320, 640);
        await _pumpLocalFormHost(
          tester,
          viewport: viewport,
          textScale: 2.0,
          regionais: const [],
          divisoes: const [],
          segmentos: const [],
          isLoading: true,
          settle: false,
          onResult: (_) {},
        );

        expect(tester.takeException(), isNull);
        expect(find.byType(CircularProgressIndicator), findsNWidgets(3));
        expect(find.text('Carregando opções...'), findsNWidgets(3));
        _expectFooterActionsReachableAndComplete(
          tester,
          saveLabel: 'Criar Local',
          viewport: viewport,
          expectStacked: true,
        );
      },
    );

    for (final entry in [
      (name: 'Escuro', theme: TaskFlowTheme.dark()),
      (name: 'AXIA', theme: TaskFlowTheme.axia()),
    ]) {
      testWidgets(
        'Tema ${entry.name} preserva árvore anterior sem alterações',
        (tester) async {
          final simpleRegionais = [
            Regional(
              id: 'reg-1',
              regional: 'Regional Sul',
              divisao: 'RSUL',
              empresa: 'Energia S.A.',
            ),
          ];
          final simpleDivisoes = [
            Divisao(
              id: 'div-1',
              divisao: 'Divisão Sul',
              regionalId: 'reg-1',
              regional: 'Regional Sul',
            ),
          ];
          final simpleSegmentos = [
            Segmento(id: 'seg-1', segmento: 'Subestações'),
          ];
          final existing = Local(
            id: 'loc-legacy-1',
            local: 'Local Alpha',
            descricao: 'Descrição Alpha',
            localInstalacaoSap: 'BR-AL-001',
            regionalId: 'reg-1',
            divisaoId: 'div-1',
            segmentoId: 'seg-1',
          );
          Local? saved;

          await _pumpLocalFormHost(
            tester,
            viewport: const Size(1440, 900),
            textScale: 1.0,
            theme: entry.theme,
            local: existing,
            regionais: simpleRegionais,
            divisoes: simpleDivisoes,
            segmentos: simpleSegmentos,
            onResult: (value) => saved = value,
          );

          expect(tester.takeException(), isNull);
          expect(find.byType(TFFormDialog), findsOneWidget);
          expect(find.byType(TFDropdown<Regional>), findsOneWidget);
          expect(find.byType(TFDropdown<Divisao>), findsOneWidget);
          expect(find.byType(TFDropdown<Segmento>), findsOneWidget);

          final textFields =
              tester.widgetList<TFTextField>(find.byType(TFTextField)).toList();
          expect(textFields, hasLength(3));
          expect(textFields[0].label, 'Local');
          expect(textFields[1].label, 'Descrição');
          expect(textFields[2].label, 'Local de Instalação SAP');

          final buttons =
              tester.widgetList<TFButton>(find.byType(TFButton)).toList();
          expect(buttons, hasLength(2));
          expect(
            buttons.every((b) => !b.fullWidth && !b.allowMultiline),
            isTrue,
          );

          await tester.tap(find.widgetWithText(TFButton, 'Salvar Alterações'));
          await tester.pumpAndSettle();

          expect(tester.takeException(), isNull);
          expect(saved?.id, existing.id);
          expect(saved?.regionalId, 'reg-1');
          expect(saved?.divisaoId, 'div-1');
          expect(saved?.segmentoId, 'seg-1');
        },
      );
    }
  });
}
