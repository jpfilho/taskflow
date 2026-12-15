import 'dart:async';
import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:task2026/design_system/taskflow_design_system.dart';
import 'package:task2026/widgets/task_cards_view.dart';

/// PNG 1x1 válido para renderização offline sem rede.
final Uint8List _solidPng1x1 = base64Decode(
  'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAIAAACQd1PeAAAADElEQVR4nGNQTX4NAAIkAXSaGkHUAAAAAElFTkSuQmCC',
);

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

ImageProvider<Object>? _offlineImageProvider(String url) {
  if (url.startsWith('pending://')) {
    return _PendingImageProvider(url);
  }
  if (url.startsWith('error://')) {
    return _FailingImageProvider(url);
  }
  if (url.startsWith('mem://')) {
    // scale 0.005 projeta o PNG 1x1 como 200x200 px lógicos no visualizador
    return MemoryImage(_solidPng1x1, scale: 0.005);
  }
  return null;
}

List<String> _urls(int count, {String scheme = 'mem'}) {
  return List.generate(count, (i) => '$scheme://task-1/foto_${i + 1}.png');
}

Widget _wrapCarousel({
  required ThemeData theme,
  required Widget child,
  double width = 420,
  double textScale = 1.0,
}) {
  return MaterialApp(
    debugShowCheckedModeBanner: false,
    theme: theme,
    builder: (context, inner) => MediaQuery(
      data: MediaQuery.of(context).copyWith(
        textScaler: TextScaler.linear(textScale),
      ),
      child: inner!,
    ),
    home: Scaffold(
      body: Center(
        child: SingleChildScrollView(
          child: SizedBox(
            width: width,
            child: child,
          ),
        ),
      ),
    ),
  );
}

class _ControlledCarouselHarness extends StatefulWidget {
  final List<String> initialImages;
  final int initialIndex;

  const _ControlledCarouselHarness({
    super.key,
    required this.initialImages,
    this.initialIndex = 0,
  });

  @override
  State<_ControlledCarouselHarness> createState() =>
      _ControlledCarouselHarnessState();
}

class _ControlledCarouselHarnessState
    extends State<_ControlledCarouselHarness> {
  late List<String> _images = List<String>.from(widget.initialImages);
  late int _currentIndex = widget.initialIndex;
  late final PageController _controller = PageController(
    initialPage: widget.initialIndex,
  );

  void reduceImages(int newLength) {
    setState(() {
      _images = _images.take(newLength).toList();
    });
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return TaskFeedImageCarousel(
      taskId: 'task-controlled',
      imagens: _images,
      controller: _images.length > 1 ? _controller : null,
      currentIndex: _currentIndex,
      fallbackIcon: Icons.build,
      imageProviderBuilder: _offlineImageProvider,
      onPageChanged: (index) {
        setState(() {
          _currentIndex = index;
        });
      },
    );
  }
}

void main() {
  Future<void> precacheOfflineSuccessImage(WidgetTester tester) async {
    await tester.runAsync(() async {
      final provider = _offlineImageProvider(_urls(1).single)!;
      final stream = provider.resolve(ImageConfiguration.empty);
      final completer = Completer<ImageInfo>();
      late final ImageStreamListener listener;
      listener = ImageStreamListener(
        (ImageInfo info, bool synchronousCall) {
          if (!completer.isCompleted) {
            completer.complete(info);
          } else {
            info.dispose();
          }
        },
        onError: (Object error, StackTrace? stackTrace) {
          if (!completer.isCompleted) {
            completer.completeError(error, stackTrace);
          }
        },
      );
      stream.addListener(listener);
      ImageInfo? received;
      try {
        received = await completer.future;
      } finally {
        stream.removeListener(listener);
        received?.dispose();
      }
    });
  }

  group('TaskFeedImageCarousel & TaskFeedFullscreenImageViewer (UI-ATIV-005)', () {
    testWidgets(
      'renderiza 1, 3 e 20 fotos com proporção 1:1, BoxFit.cover, pontos clicáveis (<=10) e contador compacto (>10) sem overflow em 320px/1.25',
      (tester) async {
        tester.view.devicePixelRatio = 1.0;
        tester.view.physicalSize = const Size(320, 720);
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        await precacheOfflineSuccessImage(tester);

        // 1 foto: sem PageView, sem dots, sem botões de navegação, proporção 1:1 e BoxFit.cover
        await tester.pumpWidget(
          _wrapCarousel(
            theme: TaskFlowTheme.light(),
            width: 320,
            textScale: 1.25,
            child: TaskFeedImageCarousel(
              key: const ValueKey('c-1'),
              taskId: 't-1',
              imagens: _urls(1),
              imageProviderBuilder: _offlineImageProvider,
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(tester.takeException(), isNull);
        final carouselSize =
            tester.getSize(find.byType(TaskFeedImageCarousel));
        expect(carouselSize.width, closeTo(320, 0.5));
        expect(carouselSize.height, closeTo(320, 0.5));
        expect(find.byType(PageView), findsNothing);
        expect(
          find.byKey(const ValueKey('feed-carousel-indicator')),
          findsNothing,
        );
        expect(find.byType(CircularProgressIndicator), findsNothing);
        expect(
          find.byKey(const ValueKey('feed-carousel-error-0')),
          findsNothing,
        );
        expect(
          tester.widget<Image>(find.byType(Image)).fit,
          BoxFit.cover,
        );

        // 3 fotos: contador 1/3 + 3 pontos clicáveis, clique no ponto 3 vai para 3/3
        await tester.pumpWidget(
          _wrapCarousel(
            theme: TaskFlowTheme.dark(),
            width: 320,
            textScale: 1.25,
            child: TaskFeedImageCarousel(
              key: const ValueKey('c-3'),
              taskId: 't-3',
              imagens: _urls(3),
              imageProviderBuilder: _offlineImageProvider,
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(tester.takeException(), isNull);
        expect(find.text('1/3'), findsOneWidget);
        expect(find.byKey(const ValueKey('feed-carousel-dot-0')), findsOneWidget);
        expect(find.byKey(const ValueKey('feed-carousel-dot-1')), findsOneWidget);
        expect(find.byKey(const ValueKey('feed-carousel-dot-2')), findsOneWidget);

        await tester.tap(find.byKey(const ValueKey('feed-carousel-dot-2')));
        await tester.pumpAndSettle();
        expect(find.text('3/3'), findsOneWidget);

        // 20 fotos em 320px com TextScaler 1.25: sem dots, contador "1 / 20", acesso a todas as posições sem overflow
        await tester.pumpWidget(
          _wrapCarousel(
            theme: TaskFlowTheme.axia(),
            width: 320,
            textScale: 1.25,
            child: TaskFeedImageCarousel(
              key: const ValueKey('c-20'),
              taskId: 't-20',
              imagens: _urls(20),
              imageProviderBuilder: _offlineImageProvider,
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(tester.takeException(), isNull);
        expect(find.text('1 / 20'), findsOneWidget);
        expect(find.byKey(const ValueKey('feed-carousel-dot-0')), findsNothing);

        // Navega até a posição 20/20 pelo botão Próxima imagem (acesso a todas as posições)
        final nextFinder =
            find.byKey(const ValueKey('feed-carousel-next-overlay-button'));
        for (var step = 0; step < 19; step++) {
          await tester.tap(nextFinder);
          await tester.pumpAndSettle();
        }
        expect(find.text('20 / 20'), findsOneWidget);
        expect(nextFinder, findsNothing);
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'trata redução da lista de imagens durante atualização sem índices órfãos ou exceções',
      (tester) async {
        await precacheOfflineSuccessImage(tester);
        final harnessKey = GlobalKey<_ControlledCarouselHarnessState>();

        await tester.pumpWidget(
          _wrapCarousel(
            theme: TaskFlowTheme.dark(),
            child: _ControlledCarouselHarness(
              key: harnessKey,
              initialImages: _urls(3),
              initialIndex: 2,
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(find.text('3/3'), findsOneWidget);

        // Reduz de 3 para 2 fotos enquanto está no índice 2 -> clampa para 2/2 (índice 1)
        harnessKey.currentState!.reduceImages(2);
        await tester.pumpAndSettle();

        expect(tester.takeException(), isNull);
        expect(find.text('2/2'), findsOneWidget);

        // Reduz de 2 para 1 foto -> remove indicador e exibe única foto sem erro
        harnessKey.currentState!.reduceImages(1);
        await tester.pumpAndSettle();

        expect(tester.takeException(), isNull);
        expect(
          find.byKey(const ValueKey('feed-carousel-indicator')),
          findsNothing,
        );
        expect(find.byType(Image), findsOneWidget);
      },
    );

    testWidgets(
      'navegação por teclado no carrossel protege foco nas extremidades, abre visualizador na página atual e retorna foco com Esc preservando posição',
      (tester) async {
        bool isPhotoFocused() {
          final detector = tester.widget<FocusableActionDetector>(
            find.descendant(
              of: find.byKey(const ValueKey('feed-carousel-photo-surface')),
              matching: find.byType(FocusableActionDetector),
            ),
          );
          final borderBox = tester.widget<DecoratedBox>(
            find.byKey(const ValueKey('feed-carousel-photo-focus-border')),
          );
          return (detector.focusNode?.hasPrimaryFocus ?? false) &&
              (borderBox.decoration as BoxDecoration).border != null;
        }

        final semantics = tester.ensureSemantics();
        try {
          await precacheOfflineSuccessImage(tester);
          await tester.pumpWidget(
            _wrapCarousel(
              theme: TaskFlowTheme.dark(),
              child: TaskFeedImageCarousel(
                key: const ValueKey('c-kbd'),
                taskId: 't-kbd',
                imagens: _urls(3),
                imageProviderBuilder: _offlineImageProvider,
              ),
            ),
          );
          await tester.pumpAndSettle();

          final photoSurface =
              find.byKey(const ValueKey('feed-carousel-photo-surface'));
          final prevFinder =
              find.byKey(const ValueKey('feed-carousel-prev-overlay-button'));
          final nextFinder =
              find.byKey(const ValueKey('feed-carousel-next-overlay-button'));

          expect(
            tester.getSemantics(photoSurface).label,
            contains('Foto 1 de 3, abrir imagem ampliada'),
          );

          // 1) Tab foca foto com anel visível; 2º Tab foca Próxima imagem
          await tester.sendKeyEvent(LogicalKeyboardKey.tab);
          await tester.pump();
          expect(isPhotoFocused(), isTrue);

          await tester.sendKeyEvent(LogicalKeyboardKey.tab);
          await tester.pump();
          expect(nextFinder, findsOneWidget);

          // Enter avança 1/3 -> 2/3 -> 3/3; na extremidade (3/3), Próxima some e foco retorna à foto
          await tester.sendKeyEvent(LogicalKeyboardKey.enter);
          await tester.pumpAndSettle();
          expect(find.text('2/3'), findsOneWidget);
          expect(prevFinder, findsOneWidget);

          await tester.sendKeyEvent(LogicalKeyboardKey.enter);
          await tester.pumpAndSettle();
          expect(find.text('3/3'), findsOneWidget);
          expect(nextFinder, findsNothing);
          expect(isPhotoFocused(), isTrue);

          // Volta para 2/3 por swipe para validar abertura na página 2/3
          await tester.drag(find.byType(PageView), const Offset(300, 0));
          await tester.pumpAndSettle();
          expect(find.text('2/3'), findsOneWidget);

          // Foca foto e pressiona Enter para abrir o visualizador ampliado em 2 de 3
          if (!isPhotoFocused()) {
            await tester.sendKeyEvent(LogicalKeyboardKey.tab);
            await tester.pump();
          }
          await tester.sendKeyEvent(LogicalKeyboardKey.enter);
          await tester.pumpAndSettle();

          expect(find.byType(TaskFeedFullscreenImageViewer), findsOneWidget);
          expect(find.text('2 de 3'), findsOneWidget);
          expect(find.byType(InteractiveViewer), findsOneWidget);

          // Navega no visualizador até 3 de 3 e confirma foco no botão Fechar na extremidade
          final viewerNext =
              find.byKey(const ValueKey('feed-viewer-next-overlay-button'));
          final viewerClose =
              find.byKey(const ValueKey('feed-viewer-close-overlay-button'));
          expect(
            tester.getSemantics(viewerClose).label,
            contains('Fechar visualizador'),
          );
          expect(find.byTooltip('Fechar visualizador'), findsOneWidget);
          await tester.tap(viewerNext);
          await tester.pumpAndSettle();
          expect(find.text('3 de 3'), findsOneWidget);
          expect(viewerNext, findsNothing);

          // Fecha com Esc: visualizador fecha, carrossel preserva 2/3 e foco volta à foto
          await tester.sendKeyEvent(LogicalKeyboardKey.escape);
          await tester.pumpAndSettle();

          expect(find.byType(TaskFeedFullscreenImageViewer), findsNothing);
          expect(viewerClose, findsNothing);
          expect(find.text('2/3'), findsOneWidget);
          expect(isPhotoFocused(), isTrue);
        } finally {
          semantics.dispose();
        }
      },
    );

    testWidgets(
      'no visualizador ampliado, toque na foto e zoom/pan não fecham acidentalmente; clique fora fecha',
      (tester) async {
        tester.view.devicePixelRatio = 1.0;
        tester.view.physicalSize = const Size(800, 600);
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        await precacheOfflineSuccessImage(tester);

        await tester.pumpWidget(
          _wrapCarousel(
            theme: TaskFlowTheme.light(),
            child: TaskFeedImageCarousel(
              taskId: 't-viewer',
              imagens: _urls(2),
              imageProviderBuilder: _offlineImageProvider,
            ),
          ),
        );
        await tester.pumpAndSettle();

        // Abre visualizador pelo clique na foto
        await tester.tap(
          find.byKey(const ValueKey('feed-carousel-photo-surface')),
        );
        await tester.pumpAndSettle();
        expect(find.byType(TaskFeedFullscreenImageViewer), findsOneWidget);
        expect(find.text('1 de 2'), findsOneWidget);

        // Foto de 200 px lógicos expande para a área útil (688x456 em 800x600) em BoxFit.contain,
        // preservando margens externas clicáveis (56px horizontal / 72px vertical)
        final photoHit = find.byKey(const ValueKey('feed-viewer-photo-hit-0'));
        expect(photoHit, findsOneWidget);
        final viewerImageFinder = find.descendant(
          of: photoHit,
          matching: find.byType(Image),
        );
        expect(viewerImageFinder, findsOneWidget);
        expect(tester.widget<Image>(viewerImageFinder).fit, BoxFit.contain);
        final viewerImageSize = tester.getSize(viewerImageFinder);
        expect(viewerImageSize.width, greaterThan(200));
        expect(viewerImageSize.height, greaterThan(200));
        expect(viewerImageSize.width, closeTo(688, 0.5));
        expect(viewerImageSize.height, closeTo(456, 0.5));
        final photoRect = tester.getRect(photoHit);
        expect(photoRect.left, closeTo(56, 0.5));
        expect(photoRect.top, closeTo(72, 0.5));
        expect(photoRect.right, closeTo(744, 0.5));
        expect(photoRect.bottom, closeTo(528, 0.5));

        // Toque dentro da foto NÃO fecha
        await tester.tap(photoHit);
        await tester.pumpAndSettle();
        expect(find.byType(TaskFeedFullscreenImageViewer), findsOneWidget);

        // Gesto de zoom (pinch) + pan dentro do InteractiveViewer NÃO fecha
        final center = tester.getCenter(photoHit);
        final pointer1 = await tester.startGesture(center - const Offset(20, 0));
        final pointer2 = await tester.startGesture(center + const Offset(20, 0));
        await tester.pump();
        await pointer1.moveBy(const Offset(-40, 0));
        await pointer2.moveBy(const Offset(40, 0));
        await tester.pump();
        await pointer1.moveBy(const Offset(10, 10));
        await pointer2.moveBy(const Offset(10, 10));
        await tester.pump();
        await pointer1.up();
        await pointer2.up();
        await tester.pumpAndSettle();
        expect(find.byType(TaskFeedFullscreenImageViewer), findsOneWidget);

        // Clique fora da foto (canto superior esquerdo do backdrop) fecha o visualizador
        await tester.tapAt(const Offset(12, 12));
        await tester.pumpAndSettle();
        expect(find.byType(TaskFeedFullscreenImageViewer), findsNothing);
      },
    );

    testWidgets(
      'exibe estados determinísticos de loading e erro com tokens TFDS nos 3 temas sem renderizar spinner como falha',
      (tester) async {
        final themes = <String, ThemeData>{
          'claro': TaskFlowTheme.light(),
          'escuro': TaskFlowTheme.dark(),
          'axia': TaskFlowTheme.axia(),
        };

        for (final entry in themes.entries) {
          final ext = entry.value.extension<TaskFlowThemeExtension>()!;
          final isDark = entry.value.brightness == Brightness.dark;

          // Estado LOADING determinístico
          await tester.pumpWidget(
            _wrapCarousel(
              theme: entry.value,
              child: TaskFeedImageCarousel(
                key: ValueKey('loading-${entry.key}'),
                taskId: 't-load-${entry.key}',
                imagens: _urls(1, scheme: 'pending'),
                imageProviderBuilder: _offlineImageProvider,
              ),
            ),
          );
          await tester.pump();
          await tester.pump(const Duration(milliseconds: 300));

          expect(tester.takeException(), isNull, reason: 'loading ${entry.key}');
          expect(
            find.byKey(const ValueKey('feed-carousel-loading-0')),
            findsOneWidget,
          );
          expect(find.text('Carregando imagem...'), findsOneWidget);
          final spinner = tester.widget<CircularProgressIndicator>(
            find.byType(CircularProgressIndicator),
          );
          expect(
            spinner.color,
            isDark ? ext.colors.info : ext.colors.primary,
          );
          expect(
            find.byKey(const ValueKey('feed-carousel-error-0')),
            findsNothing,
          );

          // Estado ERRO determinístico (nunca mostra spinner)
          await tester.pumpWidget(
            _wrapCarousel(
              theme: entry.value,
              child: TaskFeedImageCarousel(
                key: ValueKey('error-${entry.key}'),
                taskId: 't-err-${entry.key}',
                imagens: _urls(1, scheme: 'error'),
                fallbackIcon: Icons.build,
                imageProviderBuilder: _offlineImageProvider,
              ),
            ),
          );
          await tester.pumpAndSettle();

          expect(tester.takeException(), isNull, reason: 'erro ${entry.key}');
          final errorBox = tester.widget<Container>(
            find.byKey(const ValueKey('feed-carousel-error-0')),
          );
          expect(errorBox.color, ext.colors.surfaceSecondary);
          expect(find.byType(CircularProgressIndicator), findsNothing);
          expect(find.text('Imagem indisponível'), findsOneWidget);
          expect(
            find.text('Não foi possível carregar o arquivo'),
            findsOneWidget,
          );
          expect(find.byIcon(Icons.build), findsOneWidget);
        }
      },
    );
  });
}
