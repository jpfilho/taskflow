import 'dart:async';
import 'dart:io';
import 'dart:ui' as ui;
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:task2026/design_system/taskflow_design_system.dart';
import 'package:task2026/models/anexo.dart';
import 'package:task2026/models/task.dart';
import 'package:task2026/services/anexo_service.dart';
import 'package:task2026/services/task_service.dart';
import 'package:task2026/widgets/maintenance_calendar_view.dart';
import '../helpers/real_font_loader.dart';

ThemeData _withRealFonts(ThemeData base) => base.copyWith(
      textTheme: base.textTheme.apply(fontFamily: 'Roboto'),
      primaryTextTheme: base.primaryTextTheme.apply(fontFamily: 'Roboto'),
    );

Future<Uint8List> _savePng(
  WidgetTester tester,
  GlobalKey key,
  String path,
) async {
  late Uint8List pngBytes;
  await tester.runAsync(() async {
    final boundary =
        key.currentContext!.findRenderObject() as RenderRepaintBoundary;
    final image = await boundary.toImage(pixelRatio: 1.0);
    final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
    pngBytes = bytes!.buffer.asUint8List();
    final f = File(path);
    f.parent.createSync(recursive: true);
    await f.writeAsBytes(pngBytes);
  });
  return pngBytes;
}

class _FakeTaskService implements TaskService {
  @override
  Future<List<Task>> getAllTasks({
    bool aplicarPerfil = true,
    bool ignoreCache = false,
  }) async =>
      const [];

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _FakeAnexoService implements AnexoService {
  final Map<String, List<Anexo>> byTask;
  final Completer<List<Anexo>>? pendingCompleter;

  _FakeAnexoService({this.byTask = const {}, this.pendingCompleter});

  @override
  Future<List<Anexo>> getAnexosByTaskId(
    String taskId, {
    bool propagarFalha = false,
  }) async {
    if (pendingCompleter != null) return pendingCompleter!.future;
    return byTask[taskId] ?? const [];
  }

  @override
  String getPublicUrl(Anexo anexo) => anexo.caminhoArquivo;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _PendingImageStreamCompleter extends ImageStreamCompleter {}

class _PendingImageProvider extends ImageProvider<_PendingImageProvider> {
  final String tag;

  const _PendingImageProvider(this.tag);

  @override
  Future<_PendingImageProvider> obtainKey(ImageConfiguration configuration) =>
      SynchronousFuture<_PendingImageProvider>(this);

  @override
  ImageStreamCompleter loadImage(
    _PendingImageProvider key,
    ImageDecoderCallback decode,
  ) =>
      _PendingImageStreamCompleter();

  @override
  bool operator ==(Object other) =>
      other is _PendingImageProvider && other.tag == tag;

  @override
  int get hashCode => tag.hashCode;
}

class _FailingImageStreamCompleter extends ImageStreamCompleter {
  final String tag;

  _FailingImageStreamCompleter(this.tag);

  @override
  void addListener(ImageStreamListener listener) {
    super.addListener(listener);
    scheduleMicrotask(() {
      reportError(
        exception: StateError('Falha determinística simulada para $tag'),
        silent: true,
      );
    });
  }
}

class _FailingImageProvider extends ImageProvider<_FailingImageProvider> {
  final String tag;

  const _FailingImageProvider(this.tag);

  @override
  Future<_FailingImageProvider> obtainKey(ImageConfiguration configuration) =>
      SynchronousFuture<_FailingImageProvider>(this);

  @override
  ImageStreamCompleter loadImage(
    _FailingImageProvider key,
    ImageDecoderCallback decode,
  ) =>
      _FailingImageStreamCompleter(tag);

  @override
  bool operator ==(Object other) =>
      other is _FailingImageProvider && other.tag == tag;

  @override
  int get hashCode => tag.hashCode;
}

List<Anexo> _imgs(
  String taskId,
  int count, {
  String scheme = 'mem',
}) {
  return List.generate(count, (i) {
    return Anexo(
      id: '$taskId-a-${i + 1}',
      taskId: taskId,
      nomeArquivo: 'foto_${i + 1}.png',
      tipoArquivo: 'imagem',
      caminhoArquivo: '$scheme://$taskId/img_${i + 1}',
      tamanhoBytes: 1024,
    );
  });
}

Widget? _fakeImageWidget(BuildContext context, String url) {
  if (!url.startsWith('mem://')) {
    return null; // delega ao fluxo real de Image + loading/error do componente
  }
  final parts = url.replaceFirst('mem://', '').split('/');
  final taskLabel = parts.first;
  final imgLabel = parts.last.toUpperCase();
  final palette = <Color>[
    const Color(0xFF1E3A8A),
    const Color(0xFF0F766E),
    const Color(0xFF4338CA),
    const Color(0xFF9A3412),
  ];
  final idx = int.tryParse(imgLabel.replaceAll(RegExp(r'[^0-9]'), '')) ?? 1;
  return Container(
    width: double.infinity,
    height: double.infinity,
    color: palette[(idx - 1) % palette.length],
    child: Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(
            Icons.photo_camera_outlined,
            color: Colors.white70,
            size: 36,
          ),
          const SizedBox(height: 6),
          Text(
            '$taskLabel • $imgLabel',
            style: const TextStyle(
              color: Colors.white,
              fontSize: 16,
              fontWeight: FontWeight.bold,
              decoration: TextDecoration.none,
            ),
          ),
        ],
      ),
    ),
  );
}

ImageProvider? _deterministicImageProvider(String url) {
  if (url.startsWith('pending://')) {
    return _PendingImageProvider(url);
  }
  if (url.startsWith('error://')) {
    return _FailingImageProvider(url);
  }
  return null;
}

Task _task(String id, String title) => Task(
      id: id,
      status: 'PROG',
      regional: 'PI',
      divisao: 'NEPTRFMT',
      coordenador: 'LEONARDO',
      locais: const ['TSD'],
      tipo: 'MP',
      tarefa: title,
      dataInicio: DateTime(2026, 8, 15),
      dataFim: DateTime(2026, 8, 15),
    );

FocusNode _controlFocusNode(WidgetTester tester, Finder tooltipFinder) {
  final inkWellFinder = find.descendant(
    of: tooltipFinder,
    matching: find.byType(InkWell),
  );
  final focusFinder = find.descendant(
    of: inkWellFinder,
    matching: find.byType(Focus),
  );
  return tester.widget<Focus>(focusFinder).focusNode!;
}

void _expectControlUnfocused(WidgetTester tester, Finder tooltipFinder) {
  expect(tooltipFinder, findsOneWidget);

  final decoratedFinder = find.descendant(
    of: tooltipFinder,
    matching: find.byType(DecoratedBox),
  );
  final materialFinder = find.descendant(
    of: tooltipFinder,
    matching: find.byType(Material),
  );
  final focusNode = _controlFocusNode(tester, tooltipFinder);
  expect(focusNode.hasPrimaryFocus, isFalse);

  final decoration =
      tester.widget<DecoratedBox>(decoratedFinder.first).decoration
          as BoxDecoration;
  expect(decoration.boxShadow, isNull);

  final material = tester.widget<Material>(materialFinder.first);
  final shape = material.shape;
  if (shape is CircleBorder) {
    expect(shape.side.color, Colors.white24);
    expect(shape.side.width, 1);
  } else if (shape is RoundedRectangleBorder) {
    expect(shape.side.color, Colors.white24);
    expect(shape.side.width, 1);
  } else {
    fail('Shape inesperado para controle sem foco: $shape');
  }

  final semantics = tester.widget<Semantics>(
    find.ancestor(of: tooltipFinder, matching: find.byType(Semantics)).first,
  );
  expect(semantics.properties.focused, isFalse);
}

void _expectVisibleRingOnControl(WidgetTester tester, Finder tooltipFinder) {
  expect(tooltipFinder, findsOneWidget);

  final decoratedFinder = find.descendant(
    of: tooltipFinder,
    matching: find.byType(DecoratedBox),
  );
  final materialFinder = find.descendant(
    of: tooltipFinder,
    matching: find.byType(Material),
  );
  final focusNode = _controlFocusNode(tester, tooltipFinder);
  expect(focusNode.hasPrimaryFocus, isTrue);

  final afterDecoration =
      tester.widget<DecoratedBox>(decoratedFinder.first).decoration
          as BoxDecoration;
  expect(afterDecoration.boxShadow, isNotNull);
  expect(afterDecoration.boxShadow!.single.color, const Color(0xCC93C5FD));

  final material = tester.widget<Material>(materialFinder.first);
  final shape = material.shape;
  if (shape is CircleBorder) {
    expect(shape.side.color, const Color(0xFF93C5FD));
    expect(shape.side.width, 2.5);
  } else if (shape is RoundedRectangleBorder) {
    expect(shape.side.color, const Color(0xFF93C5FD));
    expect(shape.side.width, 2.5);
  } else {
    fail('Shape inesperado para anel de foco visível: $shape');
  }

  final semantics = tester.widget<Semantics>(
    find.ancestor(of: tooltipFinder, matching: find.byType(Semantics)).first,
  );
  expect(semantics.properties.focused, isTrue);
}

Future<void> _focusControlAndExpectVisibleRing(
  WidgetTester tester,
  Finder tooltipFinder,
) async {
  // Estado inicial sem foco
  _expectControlUnfocused(tester, tooltipFinder);

  // Foca o controle, aplica a microtask de foco e desenha o frame com o anel
  final focusNode = _controlFocusNode(tester, tooltipFinder);
  focusNode.requestFocus();
  await tester.pump();
  await tester.pump();

  _expectVisibleRingOnControl(tester, tooltipFinder);
}

FocusNode _photoSurfaceFocusNode(WidgetTester tester) {
  final surfaceFinder = find.byKey(const ValueKey('carousel-photo-surface'));
  expect(surfaceFinder, findsOneWidget);
  final detectorFinder = find.descendant(
    of: surfaceFinder,
    matching: find.byType(FocusableActionDetector),
  );
  expect(detectorFinder, findsOneWidget);
  return tester.widget<FocusableActionDetector>(detectorFinder).focusNode!;
}

void _expectPhotoSurfaceVisibleRing(
  WidgetTester tester, {
  required bool focused,
}) {
  final ringFinder = find.byKey(const ValueKey('carousel-photo-focus-ring'));
  final borderFinder = find.byKey(const ValueKey('carousel-photo-focus-border'));
  final surfaceFinder = find.byKey(const ValueKey('carousel-photo-surface'));
  expect(ringFinder, findsOneWidget);
  expect(borderFinder, findsOneWidget);
  expect(surfaceFinder, findsOneWidget);

  final photoFocusNode = _photoSurfaceFocusNode(tester);
  final ringDecoration =
      tester.widget<DecoratedBox>(ringFinder).decoration as BoxDecoration;
  final borderWidget = tester.widget<DecoratedBox>(borderFinder);
  expect(borderWidget.position, DecorationPosition.foreground);
  final borderDecoration = borderWidget.decoration as BoxDecoration;
  final semantics = tester.widget<Semantics>(
    find.descendant(of: surfaceFinder, matching: find.byType(Semantics)).first,
  );

  if (focused) {
    expect(photoFocusNode.hasPrimaryFocus, isTrue);
    expect(ringDecoration.boxShadow, isNotNull);
    expect(ringDecoration.boxShadow!.single.color, const Color(0xCC93C5FD));
    expect(
      borderDecoration.border,
      Border.all(color: const Color(0xFF93C5FD), width: 2.5),
    );
    expect(semantics.properties.focused, isTrue);
  } else {
    expect(photoFocusNode.hasPrimaryFocus, isFalse);
    expect(ringDecoration.boxShadow, isNull);
    expect(borderDecoration.border, isNull);
    expect(semantics.properties.focused, isFalse);
  }
}

Future<void> _focusPhotoSurfaceAndExpectVisibleRing(WidgetTester tester) async {
  final photoFocusNode = _photoSurfaceFocusNode(tester);
  photoFocusNode.requestFocus();
  await tester.pump();
  await tester.pump();
  _expectPhotoSurfaceVisibleRing(tester, focused: true);
}

Future<void> _pressTab(WidgetTester tester) async {
  await tester.sendKeyEvent(LogicalKeyboardKey.tab);
  await tester.pump();
  await tester.pump();
}

Future<void> _pressShiftTab(WidgetTester tester) async {
  await tester.sendKeyDownEvent(LogicalKeyboardKey.shiftLeft);
  await tester.sendKeyEvent(LogicalKeyboardKey.tab);
  await tester.sendKeyUpEvent(LogicalKeyboardKey.shiftLeft);
  await tester.pump();
  await tester.pump();
}

void main() {
  setUpAll(() {
    TestWidgetsFlutterBinding.ensureInitialized();
  });

  final phase = const String.fromEnvironment('PHASE', defaultValue: 'depois');
  final outDir =
      'docs/design/taskflow-design-2.0/live_audit/frente3a_day_task_carousel/$phase';

  Future<GlobalKey> openModalWithAnexos(
    WidgetTester tester, {
    required String id,
    required ThemeData theme,
    required Size size,
    required List<Task> tasks,
    required AnexoService anexoService,
    Widget? Function(BuildContext, String)? imageBuilder,
    ImageProvider? Function(String)? imageProviderBuilder,
  }) async {
    final targetMonth = DateTime(2026, 8, 1);
    final now = DateTime.now();
    final diffMonths =
        (targetMonth.year - now.year) * 12 + (targetMonth.month - now.month);

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump();
    tester.view.devicePixelRatio = 1.0;
    tester.view.physicalSize = size;
    final key = GlobalKey(debugLabel: 'rb-$id');

    await tester.pumpWidget(
      RepaintBoundary(
        key: key,
        child: MaterialApp(
          key: ValueKey('app-$id'),
          debugShowCheckedModeBanner: false,
          theme: _withRealFonts(theme),
          home: Scaffold(
            body: MaintenanceCalendarView(
              taskService: _FakeTaskService(),
              filteredTasks: tasks,
              anexoService: anexoService,
              imageBuilder: imageBuilder ?? _fakeImageWidget,
              imageProviderBuilder:
                  imageProviderBuilder ?? _deterministicImageProvider,
            ),
          ),
        ),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 200));

    final navIcon = diffMonths >= 0 ? Icons.chevron_right : Icons.chevron_left;
    for (var i = 0; i < diffMonths.abs(); i++) {
      await tester.tap(find.byIcon(navIcon));
      await tester.pump();
    }
    await tester.pumpAndSettle();

    await tester.tap(find.text('15'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 350));
    return key;
  }

  testWidgets(
      'Capturar carrossel e visualizador ($phase) — Claro, Escuro e AXIA, ordem, gestos e contador compacto',
      (tester) async {
    await tester.runAsync(() async => loadRealTestFonts());
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final tasks = [
      _task('t-multi', 'TSD: Carrossel múltiplas imagens'),
      _task('t-single', 'BPE: Imagem única'),
      _task('t-zero', 'PPN: Sem imagens'),
    ];
    final fake = _FakeAnexoService(
      byTask: {
        't-multi': _imgs('t-multi', 3),
        't-single': _imgs('t-single', 1),
        't-zero': const [],
      },
    );

    final viewerBytesByTheme = <String, Uint8List>{};

    for (final entry in <String, ThemeData>{
      'claro': TaskFlowTheme.light(),
      'escuro': TaskFlowTheme.dark(),
      'axia': TaskFlowTheme.axia(),
    }.entries) {
      final key = await openModalWithAnexos(
        tester,
        id: '$phase-${entry.key}',
        theme: entry.value,
        size: const Size(1440, 900),
        tasks: tasks,
        anexoService: fake,
      );
      expect(find.text('t-multi • IMG_1'), findsOneWidget);
      expect(find.text('1/3'), findsOneWidget);
      await _savePng(
        tester,
        key,
        '$outDir/carousel_multi_${entry.key}_1440.png',
      );

      // Preserva ordem: 1 -> 2 -> 3 -> 2
      await tester.tap(find.byTooltip('Próxima imagem'));
      await tester.pumpAndSettle();
      expect(find.text('t-multi • IMG_2'), findsOneWidget);
      expect(find.text('2/3'), findsOneWidget);

      await tester.tap(find.byTooltip('Próxima imagem'));
      await tester.pumpAndSettle();
      expect(find.text('t-multi • IMG_3'), findsOneWidget);
      expect(find.text('3/3'), findsOneWidget);

      await tester.tap(find.byTooltip('Imagem anterior'));
      await tester.pumpAndSettle();
      expect(find.text('t-multi • IMG_2'), findsOneWidget);
      expect(find.text('2/3'), findsOneWidget);

      // Abre visualizador na posição 2/3 e confirma InteractiveViewer (gestos de ampliação)
      await tester.tap(find.text('Ampliar'));
      await tester.pumpAndSettle();
      expect(find.text('2 de 3'), findsOneWidget);
      final viewer = tester.widget<InteractiveViewer>(
        find.byType(InteractiveViewer),
      );
      expect(viewer.minScale, 0.8);
      expect(viewer.maxScale, 4.0);
      viewerBytesByTheme[entry.key] =
          await _savePng(tester, key, '$outDir/viewer_${entry.key}_1440.png');

      // Fecha visualizador e confirma retorno ao mesmo item (2/3)
      await tester.tap(find.byTooltip('Fechar visualizador'));
      await tester.pumpAndSettle();
      expect(find.text('2/3'), findsOneWidget);
      expect(find.text('t-multi • IMG_2'), findsOneWidget);
    }

    // Registra equivalência entre temas dos PNGs do visualizador
    expect(viewerBytesByTheme['claro'], isNotEmpty);
    expect(viewerBytesByTheme['escuro'], isNotEmpty);
    expect(viewerBytesByTheme['axia'], isNotEmpty);
    final claroVsEscuro =
        listEquals(viewerBytesByTheme['claro'], viewerBytesByTheme['escuro']);
    final claroVsAxia =
        listEquals(viewerBytesByTheme['claro'], viewerBytesByTheme['axia']);
    debugPrint(
      '[UI-ATIV-004] Viewer PNG equivalence: claro==escuro=$claroVsEscuro, claro==axia=$claroVsAxia',
    );

    // Imagem única: valida gesto de toque direto na imagem para ampliar
    final kSingle = await openModalWithAnexos(
      tester,
      id: '$phase-single',
      theme: TaskFlowTheme.dark(),
      size: const Size(1440, 900),
      tasks: [tasks[1]],
      anexoService: fake,
    );
    expect(find.text('t-single • IMG_1'), findsOneWidget);
    expect(find.text('Ampliar'), findsOneWidget);
    await _savePng(tester, kSingle, '$outDir/carousel_single_escuro_1440.png');

    await tester.tap(find.text('t-single • IMG_1'));
    await tester.pumpAndSettle();
    expect(find.byType(InteractiveViewer), findsOneWidget);
    expect(find.byTooltip('Fechar visualizador'), findsOneWidget);
    await tester.tap(find.byTooltip('Fechar visualizador'));
    await tester.pumpAndSettle();
    expect(find.byType(InteractiveViewer), findsNothing);

    // Zero imagens
    await openModalWithAnexos(
      tester,
      id: '$phase-zero',
      theme: TaskFlowTheme.dark(),
      size: const Size(1440, 900),
      tasks: [tasks[2]],
      anexoService: fake,
    );
    expect(find.text('Ampliar'), findsNothing);

    // 20 imagens em tela estreita (520x700) — contador compacto preservado
    final kMany = await openModalWithAnexos(
      tester,
      id: '$phase-20',
      theme: TaskFlowTheme.dark(),
      size: const Size(520, 700),
      tasks: [_task('t-20', 'TSD: 20 imagens')],
      anexoService: _FakeAnexoService(byTask: {'t-20': _imgs('t-20', 20)}),
    );
    if (phase == 'depois') {
      await tester.ensureVisible(find.text('1 / 20'));
      await tester.pumpAndSettle();
      expect(find.text('1 / 20'), findsOneWidget);
      expect(find.byTooltip('Ampliar imagem'), findsOneWidget);
      expect(find.byTooltip('Próxima imagem'), findsOneWidget);
    }
    await _savePng(tester, kMany, '$outDir/carousel_20_escuro_520.png');
  });

  testWidgets(
      'Carregamento e falha determinística de imagem em carrossel e visualizador (sem spinner no erro)',
      (tester) async {
    await tester.runAsync(() async => loadRealTestFonts());
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    // 1) Carregamento determinístico em carrossel e visualizador
    final kLoading = await openModalWithAnexos(
      tester,
      id: '$phase-loading',
      theme: TaskFlowTheme.dark(),
      size: const Size(1440, 900),
      tasks: [_task('t-load', 'TSD: Carregamento de imagem')],
      anexoService: _FakeAnexoService(
        byTask: {'t-load': _imgs('t-load', 1, scheme: 'pending')},
      ),
    );
    await tester.pump(const Duration(milliseconds: 100));
    expect(find.byType(CircularProgressIndicator), findsOneWidget);
    expect(find.text('Imagem indisponível no servidor'), findsNothing);
    expect(tester.takeException(), isNull);
    await _savePng(tester, kLoading, '$outDir/carousel_loading_escuro_1440.png');

    await tester.tap(find.byTooltip('Ampliar imagem'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 350));
    final loadingViewer = find.byType(InteractiveViewer);
    expect(loadingViewer, findsOneWidget);
    expect(
      find.descendant(
        of: loadingViewer,
        matching: find.byType(CircularProgressIndicator),
      ),
      findsOneWidget,
    );
    expect(
      find.descendant(
        of: loadingViewer,
        matching: find.text('Imagem indisponível no servidor'),
      ),
      findsNothing,
    );
    expect(tester.takeException(), isNull);
    await _savePng(tester, kLoading, '$outDir/viewer_loading_escuro_1440.png');

    await tester.tap(find.byTooltip('Fechar visualizador'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 350));

    // 2) Falha determinística em carrossel e visualizador (sem spinner)
    final kError = await openModalWithAnexos(
      tester,
      id: '$phase-error',
      theme: TaskFlowTheme.dark(),
      size: const Size(1440, 900),
      tasks: [_task('t-err', 'TSD: Falha determinística de imagem')],
      anexoService: _FakeAnexoService(
        byTask: {'t-err': _imgs('t-err', 1, scheme: 'error')},
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Imagem indisponível no servidor'), findsOneWidget);
    expect(
      find.text('Arquivo não encontrado no armazenamento'),
      findsOneWidget,
    );
    expect(find.byIcon(Icons.broken_image_outlined), findsOneWidget);
    expect(find.byType(CircularProgressIndicator), findsNothing);
    expect(tester.takeException(), isNull);
    await _savePng(tester, kError, '$outDir/carousel_error_escuro_1440.png');

    // Abre visualizador da imagem com erro e afirma mensagem final sem spinner
    await tester.tap(find.byTooltip('Ampliar imagem'));
    await tester.pumpAndSettle();

    final errorViewer = find.byType(InteractiveViewer);
    expect(errorViewer, findsOneWidget);
    expect(
      find.descendant(
        of: errorViewer,
        matching: find.text('Imagem indisponível no servidor'),
      ),
      findsOneWidget,
    );
    expect(
      find.descendant(
        of: errorViewer,
        matching: find.text('Arquivo não encontrado no armazenamento'),
      ),
      findsOneWidget,
    );
    expect(
      find.descendant(
        of: errorViewer,
        matching: find.byIcon(Icons.broken_image_outlined),
      ),
      findsOneWidget,
    );
    expect(find.byType(CircularProgressIndicator), findsNothing);
    expect(
      find.descendant(
        of: errorViewer,
        matching: find.byType(CircularProgressIndicator),
      ),
      findsNothing,
    );
    expect(tester.takeException(), isNull);
    await _savePng(tester, kError, '$outDir/viewer_error_escuro_1440.png');
  });

  testWidgets(
      'Foco visível, navegação por Tab, acionamento por teclado e retorno do foco à foto no carrossel e visualizador',
      (tester) async {
    await tester.runAsync(() async => loadRealTestFonts());
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final key = await openModalWithAnexos(
      tester,
      id: '$phase-keyboard',
      theme: TaskFlowTheme.dark(),
      size: const Size(1440, 900),
      tasks: [_task('t-kbd', 'TSD: Navegação por teclado e foco visível')],
      anexoService: _FakeAnexoService(
        byTask: {'t-kbd': _imgs('t-kbd', 3)},
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('1/3'), findsOneWidget);
    expect(find.text('t-kbd • IMG_1'), findsOneWidget);

    final carouselPrev = find.byTooltip('Imagem anterior');
    final carouselNext = find.byTooltip('Próxima imagem');
    final carouselExpand = find.byTooltip('Ampliar imagem');

    // Estado inicial sem foco na foto e nos controles
    _expectPhotoSurfaceVisibleRing(tester, focused: false);
    _expectControlUnfocused(tester, carouselNext);
    _expectControlUnfocused(tester, carouselExpand);

    // 1) Carrossel (1/3) — foco na foto -> Tab para Próxima imagem -> Enter (2/3)
    await _focusPhotoSurfaceAndExpectVisibleRing(tester);
    await _pressTab(tester);
    _expectPhotoSurfaceVisibleRing(tester, focused: false);
    _expectVisibleRingOnControl(tester, carouselNext);

    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pumpAndSettle();
    expect(find.text('2/3'), findsOneWidget);
    expect(find.text('t-kbd • IMG_2'), findsOneWidget);
    // Sem herança indevida de foco: Imagem anterior entra sem foco; Próxima imagem mantém foco
    _expectControlUnfocused(tester, carouselPrev);
    _expectVisibleRingOnControl(tester, carouselNext);

    // 2) Ativa Próxima imagem até a última foto (3/3): botão desaparece e foco retorna à foto
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pumpAndSettle();
    expect(find.text('3/3'), findsOneWidget);
    expect(find.text('t-kbd • IMG_3'), findsOneWidget);
    expect(carouselNext, findsNothing);
    _expectPhotoSurfaceVisibleRing(tester, focused: true);

    // 3) Na última foto (3/3): Tab leva da foto para Imagem anterior; Space volta até 1/3 com retorno à foto
    await _pressTab(tester);
    _expectPhotoSurfaceVisibleRing(tester, focused: false);
    _expectVisibleRingOnControl(tester, carouselPrev);

    await tester.sendKeyEvent(LogicalKeyboardKey.space);
    await tester.pumpAndSettle();
    expect(find.text('2/3'), findsOneWidget);
    expect(find.text('t-kbd • IMG_2'), findsOneWidget);
    _expectVisibleRingOnControl(tester, carouselPrev);
    _expectControlUnfocused(tester, carouselNext);

    await tester.sendKeyEvent(LogicalKeyboardKey.space);
    await tester.pumpAndSettle();
    expect(find.text('1/3'), findsOneWidget);
    expect(find.text('t-kbd • IMG_1'), findsOneWidget);
    expect(carouselPrev, findsNothing);
    _expectPhotoSurfaceVisibleRing(tester, focused: true);

    // 4) Retorna para 2/3 e valida ciclo completo de Tab e Shift+Tab no carrossel:
    //    Foto <-> Anterior <-> Próxima <-> Ampliar
    await _pressTab(tester);
    _expectVisibleRingOnControl(tester, carouselNext);
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pumpAndSettle();
    expect(find.text('2/3'), findsOneWidget);
    expect(find.text('t-kbd • IMG_2'), findsOneWidget);

    await _focusPhotoSurfaceAndExpectVisibleRing(tester);
    await _pressTab(tester);
    _expectPhotoSurfaceVisibleRing(tester, focused: false);
    _expectVisibleRingOnControl(tester, carouselPrev);

    await _pressTab(tester);
    _expectControlUnfocused(tester, carouselPrev);
    _expectVisibleRingOnControl(tester, carouselNext);

    await _pressTab(tester);
    _expectControlUnfocused(tester, carouselNext);
    _expectVisibleRingOnControl(tester, carouselExpand);

    // Ciclo reverso com Shift+Tab: Ampliar -> Próxima -> Anterior -> Foto
    await _pressShiftTab(tester);
    _expectControlUnfocused(tester, carouselExpand);
    _expectVisibleRingOnControl(tester, carouselNext);

    await _pressShiftTab(tester);
    _expectControlUnfocused(tester, carouselNext);
    _expectVisibleRingOnControl(tester, carouselPrev);

    await _pressShiftTab(tester);
    _expectControlUnfocused(tester, carouselPrev);
    _expectPhotoSurfaceVisibleRing(tester, focused: true);

    // Avança de volta para Ampliar via Tab (3 passos)
    await _pressTab(tester);
    _expectVisibleRingOnControl(tester, carouselPrev);
    await _pressTab(tester);
    _expectVisibleRingOnControl(tester, carouselNext);
    await _pressTab(tester);
    _expectVisibleRingOnControl(tester, carouselExpand);

    // 5) Carrossel — Ampliar por teclado (Enter) com foco visível
    await tester.pumpAndSettle();
    _expectPhotoSurfaceVisibleRing(tester, focused: false);
    _expectControlUnfocused(tester, carouselPrev);
    _expectControlUnfocused(tester, carouselNext);
    _expectVisibleRingOnControl(tester, carouselExpand);
    await _savePng(tester, key, '$outDir/carousel_focus_escuro_1440.png');
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pumpAndSettle();
    expect(find.text('2 de 3'), findsOneWidget);
    expect(find.byType(InteractiveViewer), findsOneWidget);

    // Isola os controles do visualizador (rota superior)
    final viewerStack = find
        .ancestor(
          of: find.byType(InteractiveViewer),
          matching: find.byType(Stack),
        )
        .first;
    final viewerPrev = find.descendant(
      of: viewerStack,
      matching: find.byTooltip('Imagem anterior'),
    );
    final viewerNext = find.descendant(
      of: viewerStack,
      matching: find.byTooltip('Próxima imagem'),
    );
    final viewerClose = find.descendant(
      of: viewerStack,
      matching: find.byTooltip('Fechar visualizador'),
    );

    // 6) Visualizador — Próxima imagem por teclado (Enter) até 3/3 com fallback de foco para Fechar
    await _focusControlAndExpectVisibleRing(tester, viewerNext);
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pumpAndSettle();
    expect(find.text('3 de 3'), findsOneWidget);
    expect(
      find.descendant(
        of: find.byType(InteractiveViewer),
        matching: find.text('t-kbd • IMG_3'),
      ),
      findsOneWidget,
    );
    expect(viewerNext, findsNothing);
    _expectVisibleRingOnControl(tester, viewerClose);

    // 7) Visualizador — Imagem anterior por teclado (Space) -> 2/3 e Tab até Fechar visualizador
    await _focusControlAndExpectVisibleRing(tester, viewerPrev);
    await tester.sendKeyEvent(LogicalKeyboardKey.space);
    await tester.pumpAndSettle();
    expect(find.text('2 de 3'), findsOneWidget);
    expect(
      find.descendant(
        of: find.byType(InteractiveViewer),
        matching: find.text('t-kbd • IMG_2'),
      ),
      findsOneWidget,
    );
    _expectVisibleRingOnControl(tester, viewerPrev);

    await _pressTab(tester);
    _expectControlUnfocused(tester, viewerPrev);
    _expectVisibleRingOnControl(tester, viewerNext);

    await _pressTab(tester);
    _expectControlUnfocused(tester, viewerNext);
    _expectVisibleRingOnControl(tester, viewerClose);

    // Ciclo reverso com Shift+Tab no visualizador: Fechar -> Próxima -> Anterior -> (Tab) -> Fechar
    await _pressShiftTab(tester);
    _expectControlUnfocused(tester, viewerClose);
    _expectVisibleRingOnControl(tester, viewerNext);

    await _pressShiftTab(tester);
    _expectControlUnfocused(tester, viewerNext);
    _expectVisibleRingOnControl(tester, viewerPrev);

    await _pressTab(tester);
    _expectVisibleRingOnControl(tester, viewerNext);
    await _pressTab(tester);
    _expectVisibleRingOnControl(tester, viewerClose);

    // 8) Visualizador — Fechar visualizador por teclado (Enter) e retorno explícito do foco à foto
    await tester.pumpAndSettle();
    _expectControlUnfocused(tester, viewerPrev);
    _expectControlUnfocused(tester, viewerNext);
    _expectVisibleRingOnControl(tester, viewerClose);
    await _savePng(tester, key, '$outDir/viewer_focus_escuro_1440.png');
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pumpAndSettle();

    expect(find.byTooltip('Fechar visualizador'), findsNothing);
    expect(find.byType(InteractiveViewer), findsNothing);
    // Confirma retorno ao mesmo item no carrossel (2/3) com foco primário e halo visível na foto
    expect(find.text('2/3'), findsOneWidget);
    expect(find.text('t-kbd • IMG_2'), findsOneWidget);
    _expectPhotoSurfaceVisibleRing(tester, focused: true);

    Future<void> closeReopenedViewerAndExpectPhotoFocus() async {
      final reopenedViewerStack = find
          .ancestor(
            of: find.byType(InteractiveViewer),
            matching: find.byType(Stack),
          )
          .first;
      final reopenedClose = find.descendant(
        of: reopenedViewerStack,
        matching: find.byTooltip('Fechar visualizador'),
      );
      await _focusControlAndExpectVisibleRing(tester, reopenedClose);
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.pumpAndSettle();

      expect(find.byType(InteractiveViewer), findsNothing);
      expect(find.text('2/3'), findsOneWidget);
      expect(find.text('t-kbd • IMG_2'), findsOneWidget);
      _expectPhotoSurfaceVisibleRing(tester, focused: true);
    }

    // 9) Acionamento direto da foto focada por Enter reabre o visualizador em 2/3 e fechar retorna à foto
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pumpAndSettle();
    expect(find.text('2 de 3'), findsOneWidget);
    expect(find.byType(InteractiveViewer), findsOneWidget);
    await closeReopenedViewerAndExpectPhotoFocus();

    // 10) Acionamento direto da foto focada por Space reabre o visualizador em 2/3 e fechar retorna à foto
    await tester.sendKeyEvent(LogicalKeyboardKey.space);
    await tester.pumpAndSettle();
    expect(find.text('2 de 3'), findsOneWidget);
    expect(find.byType(InteractiveViewer), findsOneWidget);
    await closeReopenedViewerAndExpectPhotoFocus();

    // 11) ButtonActivateIntent (atalho de Enter no Flutter Web) na foto focada também abre o visualizador em 2/3
    final photoFocusContext = _photoSurfaceFocusNode(tester).context!;
    Actions.invoke(photoFocusContext, const ButtonActivateIntent());
    await tester.pumpAndSettle();
    expect(find.text('2 de 3'), findsOneWidget);
    expect(find.byType(InteractiveViewer), findsOneWidget);
    await closeReopenedViewerAndExpectPhotoFocus();
  });

  testWidgets(
      'Fechar modal durante carregamento pendente não chama setState após dispose',
      (tester) async {
    await tester.runAsync(() async => loadRealTestFonts());
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final completer = Completer<List<Anexo>>();
    final fake = _FakeAnexoService(pendingCompleter: completer);

    await openModalWithAnexos(
      tester,
      id: '$phase-dispose',
      theme: TaskFlowTheme.dark(),
      size: const Size(1440, 900),
      tasks: [_task('t-pend', 'TSD: Carregamento pendente')],
      anexoService: fake,
    );

    // Fecha o modal enquanto o serviço ainda não respondeu
    await tester.tap(find.byTooltip('Fechar'));
    await tester.pumpAndSettle();

    // Completa a requisição após o modal já ter sido descartado
    completer.complete(_imgs('t-pend', 2));
    await tester.pump();
    expect(tester.takeException(), isNull);
  });
}
