import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:task2026/design_system/taskflow_design_system.dart';
import 'package:task2026/models/divisao.dart';
import 'package:task2026/models/regional.dart';
import 'package:task2026/models/segmento.dart';
import 'package:task2026/widgets/divisao_form_dialog.dart';

List<Regional> _fakeRegionais() => [
      Regional(
        id: 'reg-1',
        regional: 'Regional Nordeste Norte',
        divisao: 'DIV-A',
        empresa: 'Empresa Fictícia Alfa',
      ),
      Regional(
        id: 'reg-2',
        regional: 'Regional Sudeste Integrada',
        divisao: 'DIV-B',
        empresa: 'Empresa Fictícia Beta',
      ),
      Regional(
        id: 'reg-3',
        regional: 'Regional Centro-Oeste Operacional',
        divisao: 'DIV-C',
        empresa: 'Empresa Fictícia Gama',
      ),
    ];

List<Segmento> _fakeSegmentos() => [
      Segmento(
        id: 'seg-1',
        segmento: 'Transmissão de Alta Tensão',
      ),
      Segmento(
        id: 'seg-2',
        segmento: 'Manutenção de Subestações Regionais',
      ),
      Segmento(
        id: 'seg-3',
        segmento: 'Automação e Teleproteção',
      ),
    ];

Divisao _fakeDivisaoEdicao() => Divisao(
      id: 'div-ficticia-1',
      divisao: 'NEPTMC',
      regionalId: 'reg-2',
      regional: 'Regional Sudeste Integrada',
      regionalIds: const ['reg-1', 'reg-2'],
      regionais: const [
        'Regional Nordeste Norte',
        'Regional Sudeste Integrada',
      ],
      segmentoIds: const ['seg-1', 'seg-2'],
      segmentos: const [
        'Transmissão de Alta Tensão',
        'Manutenção de Subestações Regionais',
      ],
    );

/// Harness puramente apresentacional para exercitar [DivisaoFormLightPresentation]
/// com dados fictícios em memória, sem serviços, banco, rede ou configuração real.
class _PureLightDivisaoHarness extends StatefulWidget {
  final Divisao? divisao;
  final List<Regional> regionais;
  final List<Segmento> segmentos;
  final Map<String, String> initialTelegramChatIds;

  const _PureLightDivisaoHarness({
    this.divisao,
    required this.regionais,
    required this.segmentos,
    this.initialTelegramChatIds = const {},
  });

  @override
  State<_PureLightDivisaoHarness> createState() =>
      _PureLightDivisaoHarnessState();
}

class _PureLightDivisaoHarnessState extends State<_PureLightDivisaoHarness> {
  final _formKey = GlobalKey<FormState>();
  final _divisaoFieldKey = GlobalKey();
  final _regionaisSectionKey = GlobalKey();
  final _segmentosSectionKey = GlobalKey();
  late final TextEditingController _divisaoController;
  final FocusNode _divisaoFocusNode = FocusNode();
  late List<String> _selectedRegionalIds;
  late List<String> _selectedSegmentoIds;
  String? _regionalValidationError;
  String? _segmentoValidationError;
  final Map<String, TextEditingController> _telegramChatIdControllers = {};
  final Map<String, FocusNode> _telegramFocusNodes = {};

  @override
  void initState() {
    super.initState();
    _divisaoController = TextEditingController(
      text: widget.divisao?.divisao ?? '',
    );
    _selectedRegionalIds = List<String>.from(
      widget.divisao?.regionalIds ?? const <String>[],
    );
    _selectedSegmentoIds = List<String>.from(
      widget.divisao?.segmentoIds ?? const <String>[],
    );
    for (final entry in widget.initialTelegramChatIds.entries) {
      if (_selectedSegmentoIds.contains(entry.key)) {
        _telegramChatIdControllers[entry.key] = TextEditingController(
          text: entry.value,
        );
      }
    }
  }

  TextEditingController _getChatIdController(String segmentoId) {
    return _telegramChatIdControllers.putIfAbsent(
      segmentoId,
      TextEditingController.new,
    );
  }

  FocusNode _getTelegramFocusNode(String segmentoId) {
    return _telegramFocusNodes.putIfAbsent(segmentoId, FocusNode.new);
  }

  void _disposeLater(ChangeNotifier? notifier) {
    if (notifier == null) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      notifier.dispose();
    });
  }

  @override
  void dispose() {
    _divisaoController.dispose();
    _divisaoFocusNode.dispose();
    for (final controller in _telegramChatIdControllers.values) {
      controller.dispose();
    }
    _telegramChatIdControllers.clear();
    for (final focusNode in _telegramFocusNodes.values) {
      focusNode.dispose();
    }
    _telegramFocusNodes.clear();
    super.dispose();
  }

  void _toggleRegional(String regionalId) {
    setState(() {
      if (_selectedRegionalIds.contains(regionalId)) {
        _selectedRegionalIds.remove(regionalId);
      } else {
        _selectedRegionalIds.add(regionalId);
        _regionalValidationError = null;
      }
    });
  }

  void _toggleSegmento(String segmentoId) {
    TextEditingController? controllerToDispose;
    FocusNode? focusNodeToDispose;

    setState(() {
      if (_selectedSegmentoIds.contains(segmentoId)) {
        _selectedSegmentoIds.remove(segmentoId);
        controllerToDispose = _telegramChatIdControllers.remove(segmentoId);
        focusNodeToDispose = _telegramFocusNodes.remove(segmentoId);
      } else {
        _selectedSegmentoIds.add(segmentoId);
        _segmentoValidationError = null;
        _telegramChatIdControllers.putIfAbsent(
          segmentoId,
          TextEditingController.new,
        );
      }
    });

    _disposeLater(controllerToDispose);
    _disposeLater(focusNodeToDispose);
  }

  void _save() {
    if (!_formKey.currentState!.validate()) {
      _divisaoFocusNode.requestFocus();
      final fieldContext = _divisaoFieldKey.currentContext;
      if (fieldContext != null) {
        Scrollable.ensureVisible(fieldContext, duration: Duration.zero);
      }
      return;
    }

    if (_selectedRegionalIds.isEmpty) {
      setState(() {
        _regionalValidationError = 'Selecione pelo menos uma regional';
      });
      final sectionContext = _regionaisSectionKey.currentContext;
      if (sectionContext != null) {
        Scrollable.ensureVisible(sectionContext, duration: Duration.zero);
      }
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Por favor, selecione pelo menos uma regional'),
          backgroundColor: Colors.red,
        ),
      );
      return;
    }

    if (_selectedSegmentoIds.isEmpty) {
      setState(() {
        _segmentoValidationError = 'Selecione pelo menos um segmento';
      });
      final sectionContext = _segmentosSectionKey.currentContext;
      if (sectionContext != null) {
        Scrollable.ensureVisible(sectionContext, duration: Duration.zero);
      }
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Por favor, selecione pelo menos um segmento'),
          backgroundColor: Colors.red,
        ),
      );
      return;
    }

    final regionaisNomes = widget.regionais
        .where((r) => _selectedRegionalIds.contains(r.id))
        .map((r) => r.regional)
        .toList();
    final segmentosNomes = widget.segmentos
        .where((s) => _selectedSegmentoIds.contains(s.id))
        .map((s) => s.segmento)
        .toList();

    String legacyRegionalId = '';
    String legacyRegionalNome = '';
    if (widget.divisao != null &&
        _selectedRegionalIds.contains(widget.divisao!.regionalId)) {
      legacyRegionalId = widget.divisao!.regionalId;
      legacyRegionalNome = widget.divisao!.regional;
    } else if (_selectedRegionalIds.isNotEmpty) {
      legacyRegionalId = _selectedRegionalIds.first;
      final matchReg = widget.regionais.where((r) => r.id == legacyRegionalId);
      legacyRegionalNome = matchReg.isNotEmpty ? matchReg.first.regional : '';
    }

    final divisao = Divisao(
      id: widget.divisao?.id ?? '',
      divisao: _divisaoController.text.trim(),
      regionalId: legacyRegionalId,
      regional: legacyRegionalNome,
      regionalIds: _selectedRegionalIds,
      regionais: regionaisNomes,
      segmentoIds: _selectedSegmentoIds,
      segmentos: segmentosNomes,
      createdAt: widget.divisao?.createdAt,
      updatedAt: DateTime.now(),
    );

    final telegramChatIds = <String, String>{};
    for (final segmentoId in _selectedSegmentoIds) {
      final controller = _telegramChatIdControllers[segmentoId];
      if (controller != null) {
        var chatId = controller.text.trim();
        if (chatId.isNotEmpty) {
          chatId = chatId.replaceAll(RegExp(r'[^0-9-]'), '');
          if (chatId.isNotEmpty &&
              chatId.startsWith('-') &&
              chatId.length >= 10) {
            telegramChatIds[segmentoId] = chatId;
          }
        }
      }
    }

    Navigator.of(context).pop({
      'divisao': divisao,
      'telegram_chat_ids': telegramChatIds.isEmpty ? null : telegramChatIds,
    });
  }

  @override
  Widget build(BuildContext context) {
    return DivisaoFormLightPresentation(
      isEditing: widget.divisao != null,
      formKey: _formKey,
      divisaoFieldKey: _divisaoFieldKey,
      regionaisSectionKey: _regionaisSectionKey,
      segmentosSectionKey: _segmentosSectionKey,
      divisaoController: _divisaoController,
      divisaoFocusNode: _divisaoFocusNode,
      regionais: widget.regionais,
      segmentos: widget.segmentos,
      selectedRegionalIds: _selectedRegionalIds,
      selectedSegmentoIds: _selectedSegmentoIds,
      regionalValidationError: _regionalValidationError,
      segmentoValidationError: _segmentoValidationError,
      regionalDisplayText: (regional) =>
          '${regional.regional} (${regional.empresa})',
      chatIdControllerFor: _getChatIdController,
      telegramFocusNodeFor: _getTelegramFocusNode,
      onToggleRegional: _toggleRegional,
      onToggleSegmento: _toggleSegmento,
      onSave: _save,
      onCancel: () => Navigator.of(context).pop(),
    );
  }
}

class _DialogTestHarness {
  final ValueNotifier<EdgeInsets> viewInsets;
  Map<String, dynamic>? result;
  bool closed = false;

  _DialogTestHarness(this.viewInsets);
}

Future<_DialogTestHarness> _openLightPresentationDialog(
  WidgetTester tester, {
  required Size viewportSize,
  required double textScale,
  EdgeInsets initialViewInsets = EdgeInsets.zero,
  Divisao? divisao,
  List<Regional>? regionais,
  List<Segmento>? segmentos,
  Map<String, String> telegramChatIds = const {},
}) async {
  tester.view.physicalSize = viewportSize;
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);

  final viewInsets = ValueNotifier<EdgeInsets>(initialViewInsets);
  addTearDown(viewInsets.dispose);

  final harness = _DialogTestHarness(viewInsets);
  final fakeRegionais = regionais ?? _fakeRegionais();
  final fakeSegmentos = segmentos ?? _fakeSegmentos();

  await tester.pumpWidget(
    MaterialApp(
      theme: TaskFlowTheme.light(),
      builder: (context, child) => ValueListenableBuilder<EdgeInsets>(
        valueListenable: viewInsets,
        builder: (context, insets, _) => MediaQuery(
          data: MediaQuery.of(context).copyWith(
            textScaler: TextScaler.linear(textScale),
            viewInsets: insets,
          ),
          child: child!,
        ),
      ),
      home: Scaffold(
        body: Center(
          child: Builder(
            builder: (context) => ElevatedButton(
              onPressed: () async {
                harness.result = await TFFormDialog.show<Map<String, dynamic>>(
                  context: context,
                  builder: (_) => _PureLightDivisaoHarness(
                    divisao: divisao,
                    regionais: fakeRegionais,
                    segmentos: fakeSegmentos,
                    initialTelegramChatIds: telegramChatIds,
                  ),
                );
                harness.closed = true;
              },
              child: const Text('Abrir formulário'),
            ),
          ),
        ),
      ),
    ),
  );

  await tester.tap(find.text('Abrir formulário'));
  await tester.pumpAndSettle();

  return harness;
}

void _expectActionsReachable(
  WidgetTester tester, {
  required Size viewportSize,
  EdgeInsets viewInsets = EdgeInsets.zero,
  required String saveLabel,
}) {
  final cancelFinder = find.widgetWithText(TFButton, 'Cancelar');
  final saveFinder = find.widgetWithText(TFButton, saveLabel);

  expect(cancelFinder, findsOneWidget);
  expect(saveFinder, findsOneWidget);

  final cancelRect = tester.getRect(cancelFinder);
  final saveRect = tester.getRect(saveFinder);
  final visibleBottom = viewportSize.height - viewInsets.bottom;

  expect(cancelRect.left, greaterThanOrEqualTo(0));
  expect(cancelRect.right, lessThanOrEqualTo(viewportSize.width));
  expect(cancelRect.top, greaterThanOrEqualTo(0));
  expect(cancelRect.bottom, lessThanOrEqualTo(visibleBottom));

  expect(saveRect.left, greaterThanOrEqualTo(0));
  expect(saveRect.right, lessThanOrEqualTo(viewportSize.width));
  expect(saveRect.top, greaterThanOrEqualTo(0));
  expect(saveRect.bottom, lessThanOrEqualTo(visibleBottom));
}

void main() {
  group('DivisaoFormLightPresentation - Tema Claro (UI-CONF-002.02F)', () {
    testWidgets(
      'criação em 320x640 a 200% sem overflow, com subtítulo rolável e ações alcançáveis',
      (tester) async {
        const viewport = Size(320, 640);
        await _openLightPresentationDialog(
          tester,
          viewportSize: viewport,
          textScale: 2.0,
        );

        expect(tester.takeException(), isNull);
        expect(find.text('Nova Divisão'), findsOneWidget);
        expect(
          find.text(DivisaoFormLightPresentation.dialogSubtitle),
          findsOneWidget,
        );

        final formDialog = tester.widget<TFFormDialog>(
          find.byType(TFFormDialog),
        );
        expect(formDialog.subtitle, isNull);

        _expectActionsReachable(
          tester,
          viewportSize: viewport,
          saveLabel: 'Criar Divisão',
        );
      },
    );

    testWidgets(
      'edição em 320x640 a 200% com teclado virtual mantém leitura, scroll, Telegram e Cancelar/Salvar alcançáveis',
      (tester) async {
        const viewport = Size(320, 640);
        const keyboardInsets = EdgeInsets.only(bottom: 260);

        final harness = await _openLightPresentationDialog(
          tester,
          viewportSize: viewport,
          textScale: 2.0,
          divisao: _fakeDivisaoEdicao(),
          telegramChatIds: const {
            'seg-1': '-1001234567890',
            'seg-2': '-1009876543210',
          },
        );

        await tester.tap(find.byType(TextFormField).first);
        await tester.pump();

        harness.viewInsets.value = keyboardInsets;
        await tester.pumpAndSettle();

        expect(tester.takeException(), isNull);
        expect(find.text('Editar Divisão'), findsOneWidget);

        _expectActionsReachable(
          tester,
          viewportSize: viewport,
          viewInsets: keyboardInsets,
          saveLabel: 'Salvar Alterações',
        );

        final telegramHeader = find.text('Chat IDs do Telegram (Opcional)');
        await tester.ensureVisible(telegramHeader);
        await tester.pumpAndSettle();

        expect(telegramHeader, findsOneWidget);
        expect(
          find.text('Chat ID - Transmissão de Alta Tensão'),
          findsOneWidget,
        );
        expect(
          find.text('Chat ID - Manutenção de Subestações Regionais'),
          findsOneWidget,
        );
        expect(tester.takeException(), isNull);

        await tester.tap(find.widgetWithText(TFButton, 'Salvar Alterações'));
        await tester.pumpAndSettle();

        expect(harness.closed, isTrue);
        expect(harness.result, isNotNull);
        final savedDivisao = harness.result!['divisao'] as Divisao;
        expect(savedDivisao.id, 'div-ficticia-1');
        expect(savedDivisao.divisao, 'NEPTMC');
        expect(savedDivisao.regionalId, 'reg-2');
        expect(savedDivisao.regionalIds, ['reg-1', 'reg-2']);
        expect(savedDivisao.segmentoIds, ['seg-1', 'seg-2']);
        expect(
          harness.result!['telegram_chat_ids'],
          const {
            'seg-1': '-1001234567890',
            'seg-2': '-1009876543210',
          },
        );
      },
    );

    testWidgets(
      'edição em 390x844 a 160% sem overflow nos cabeçalhos, seletores e campos Telegram',
      (tester) async {
        const viewport = Size(390, 844);
        await _openLightPresentationDialog(
          tester,
          viewportSize: viewport,
          textScale: 1.6,
          divisao: _fakeDivisaoEdicao(),
          telegramChatIds: const {'seg-1': '-1005554443332'},
        );

        expect(tester.takeException(), isNull);
        expect(find.text('Regionais de Atuação *'), findsOneWidget);
        expect(find.text('2 selecionada(s)'), findsOneWidget);
        expect(find.text('Segmentos *'), findsOneWidget);
        expect(find.text('2 selecionado(s)'), findsOneWidget);

        final telegramLabel = find.text(
          'Chat ID - Manutenção de Subestações Regionais',
        );
        await tester.ensureVisible(telegramLabel);
        await tester.pumpAndSettle();

        expect(telegramLabel, findsOneWidget);
        expect(tester.takeException(), isNull);

        _expectActionsReachable(
          tester,
          viewportSize: viewport,
          saveLabel: 'Salvar Alterações',
        );
      },
    );

    testWidgets(
      'edição em 768x900 a 160% preserva subtítulo no cabeçalho TFDS e ações alcançáveis',
      (tester) async {
        const viewport = Size(768, 900);
        await _openLightPresentationDialog(
          tester,
          viewportSize: viewport,
          textScale: 1.6,
          divisao: _fakeDivisaoEdicao(),
          telegramChatIds: const {'seg-1': '-1001112223334'},
        );

        expect(tester.takeException(), isNull);
        final formDialog = tester.widget<TFFormDialog>(
          find.byType(TFFormDialog),
        );
        expect(
          formDialog.subtitle,
          DivisaoFormLightPresentation.dialogSubtitle,
        );

        _expectActionsReachable(
          tester,
          viewportSize: viewport,
          saveLabel: 'Salvar Alterações',
        );
      },
    );

    testWidgets(
      'criação em 1440x900 a 100% mantém cabeçalho padrão e ações em linha única',
      (tester) async {
        const viewport = Size(1440, 900);
        await _openLightPresentationDialog(
          tester,
          viewportSize: viewport,
          textScale: 1.0,
        );

        expect(tester.takeException(), isNull);
        final formDialog = tester.widget<TFFormDialog>(
          find.byType(TFFormDialog),
        );
        expect(
          formDialog.subtitle,
          DivisaoFormLightPresentation.dialogSubtitle,
        );

        final cancelRect = tester.getRect(
          find.widgetWithText(TFButton, 'Cancelar'),
        );
        final saveRect = tester.getRect(
          find.widgetWithText(TFButton, 'Criar Divisão'),
        );
        expect((cancelRect.center.dy - saveRect.center.dy).abs(), lessThan(2));
        expect(cancelRect.right, lessThan(saveRect.left));

        _expectActionsReachable(
          tester,
          viewportSize: viewport,
          saveLabel: 'Criar Divisão',
        );
      },
    );

    testWidgets(
      'validação sequencial e criação com múltiplas regionais, segmentos e apresentação pura de Telegram',
      (tester) async {
        const viewport = Size(390, 844);
        final harness = await _openLightPresentationDialog(
          tester,
          viewportSize: viewport,
          textScale: 1.0,
        );

        await tester.tap(find.widgetWithText(TFButton, 'Criar Divisão'));
        await tester.pumpAndSettle();

        expect(harness.closed, isFalse);
        expect(find.text('Campo obrigatório'), findsOneWidget);

        await tester.enterText(find.byType(TextFormField).first, 'DIV-CLARO');
        await tester.pump();

        await tester.tap(find.widgetWithText(TFButton, 'Criar Divisão'));
        await tester.pumpAndSettle();

        expect(harness.closed, isFalse);
        expect(find.text('Selecione pelo menos uma regional'), findsOneWidget);
        expect(
          find.text('Por favor, selecione pelo menos uma regional'),
          findsOneWidget,
        );

        final reg1Finder = find.text(
          'Regional Nordeste Norte (Empresa Fictícia Alfa)',
        );
        final reg3Finder = find.text(
          'Regional Centro-Oeste Operacional (Empresa Fictícia Gama)',
        );
        await tester.ensureVisible(reg1Finder);
        await tester.pumpAndSettle();
        await tester.tap(reg1Finder);
        await tester.pumpAndSettle();
        await tester.ensureVisible(reg3Finder);
        await tester.pumpAndSettle();
        await tester.tap(reg3Finder);
        await tester.pumpAndSettle();

        expect(find.text('Selecione pelo menos uma regional'), findsNothing);
        expect(find.text('2 selecionada(s)'), findsOneWidget);

        await tester.tap(find.widgetWithText(TFButton, 'Criar Divisão'));
        await tester.pumpAndSettle();

        expect(harness.closed, isFalse);
        expect(find.text('Selecione pelo menos um segmento'), findsOneWidget);

        final seg1Finder = find.text('Transmissão de Alta Tensão');
        final seg3Finder = find.text('Automação e Teleproteção');
        await tester.ensureVisible(seg1Finder);
        await tester.pumpAndSettle();
        await tester.tap(seg1Finder);
        await tester.pumpAndSettle();
        await tester.ensureVisible(seg3Finder);
        await tester.pumpAndSettle();
        await tester.tap(seg3Finder);
        await tester.pumpAndSettle();

        expect(find.text('Selecione pelo menos um segmento'), findsNothing);
        expect(find.text('2 selecionado(s)'), findsOneWidget);
        expect(find.text('Chat IDs do Telegram (Opcional)'), findsOneWidget);

        final telegramFields = find.byType(TextFormField);
        expect(telegramFields, findsNWidgets(3));

        await tester.ensureVisible(telegramFields.at(1));
        await tester.pumpAndSettle();
        await tester.enterText(telegramFields.at(1), ' -1001234567890 ');
        await tester.pumpAndSettle();

        await tester.tap(find.widgetWithText(TFButton, 'Criar Divisão'));
        await tester.pumpAndSettle();

        expect(harness.closed, isTrue);
        expect(harness.result, isNotNull);

        final created = harness.result!['divisao'] as Divisao;
        expect(created.divisao, 'DIV-CLARO');
        expect(created.regionalId, 'reg-1');
        expect(created.regionalIds, ['reg-1', 'reg-3']);
        expect(created.regionais, [
          'Regional Nordeste Norte',
          'Regional Centro-Oeste Operacional',
        ]);
        expect(created.segmentoIds, ['seg-1', 'seg-3']);
        expect(created.segmentos, [
          'Transmissão de Alta Tensão',
          'Automação e Teleproteção',
        ]);
        expect(
          harness.result!['telegram_chat_ids'],
          const {'seg-1': '-1001234567890'},
        );
      },
    );

    testWidgets(
      'desmarcar segmento na edição não descarta controller em uso e Cancelar fecha sem resultado',
      (tester) async {
        const viewport = Size(768, 900);
        final harness = await _openLightPresentationDialog(
          tester,
          viewportSize: viewport,
          textScale: 1.0,
          divisao: _fakeDivisaoEdicao(),
          telegramChatIds: const {
            'seg-1': '-1001234567890',
            'seg-2': '-1009876543210',
          },
        );

        final seg2Finder = find.text('Manutenção de Subestações Regionais');
        await tester.ensureVisible(seg2Finder);
        await tester.pumpAndSettle();
        await tester.tap(seg2Finder);
        await tester.pumpAndSettle();

        expect(tester.takeException(), isNull);
        expect(
          find.text('Chat ID - Manutenção de Subestações Regionais'),
          findsNothing,
        );
        expect(find.text('1 selecionado(s)'), findsOneWidget);

        await tester.tap(find.widgetWithText(TFButton, 'Cancelar'));
        await tester.pumpAndSettle();

        expect(harness.closed, isTrue);
        expect(harness.result, isNull);
      },
    );

    testWidgets(
      'navegação por teclado no tema Claro usa parada única por seletor e altura mínima de toque de 48px',
      (tester) async {
        const viewport = Size(768, 900);
        await _openLightPresentationDialog(
          tester,
          viewportSize: viewport,
          textScale: 1.0,
        );

        expect(find.byType(Checkbox), findsNWidgets(6));

        final firstTileInkWell = find.ancestor(
          of: find.text('Regional Nordeste Norte (Empresa Fictícia Alfa)'),
          matching: find.byType(InkWell),
        );
        expect(firstTileInkWell, findsOneWidget);
        expect(
          tester.getSize(firstTileInkWell).height,
          greaterThanOrEqualTo(48),
        );

        await tester.tap(find.byType(TextFormField).first);
        await tester.pump();

        await tester.sendKeyEvent(LogicalKeyboardKey.tab);
        await tester.pump();
        await tester.sendKeyEvent(LogicalKeyboardKey.space);
        await tester.pumpAndSettle();

        expect(find.text('1 selecionada(s)'), findsOneWidget);

        await tester.sendKeyEvent(LogicalKeyboardKey.tab);
        await tester.pump();
        await tester.sendKeyEvent(LogicalKeyboardKey.space);
        await tester.pumpAndSettle();

        expect(find.text('2 selecionada(s)'), findsOneWidget);
      },
    );
  });

  group('isDivisaoFormLightTheme - Isolamento estrito ao Tema Claro', () {
    Future<bool> resolveIsLight(WidgetTester tester, ThemeData theme) async {
      late bool result;
      await tester.pumpWidget(
        MaterialApp(
          theme: theme,
          home: Builder(
            builder: (context) {
              result = isDivisaoFormLightTheme(context);
              return const SizedBox.shrink();
            },
          ),
        ),
      );
      return result;
    }

    testWidgets('ativa o ramo Claro apenas para TaskFlowTheme.light()',
        (tester) async {
      expect(await resolveIsLight(tester, TaskFlowTheme.light()), isTrue);
    });

    testWidgets('mantém a árvore legada para TaskFlowTheme.dark()',
        (tester) async {
      expect(await resolveIsLight(tester, TaskFlowTheme.dark()), isFalse);
    });

    testWidgets('mantém a árvore legada para TaskFlowTheme.axia()',
        (tester) async {
      expect(await resolveIsLight(tester, TaskFlowTheme.axia()), isFalse);
    });
  });
}
