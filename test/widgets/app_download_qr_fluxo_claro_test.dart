import 'dart:async';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:qr_flutter/qr_flutter.dart';
import 'package:task2026/design_system/taskflow_design_system.dart';
import 'package:task2026/widgets/app_download_qr_dialog.dart';

import '../helpers/real_font_loader.dart';

const String _kDefaultAndroidUrl =
    'https://example.invalid/taskflow-android.apk';
const String _kDefaultIosUrl = 'https://example.invalid/taskflow-ios';
const String _kDefaultIpaUrl = 'https://example.invalid/taskflow-ios.ipa';
const String _kUpdatedAndroidUrl =
    'https://example.invalid/taskflow-android-v2.apk';
const String _kUpdatedIosUrl = 'https://example.invalid/taskflow-ios-v2';

const List<({double width, double height, double scale, String label})>
    _kViewports = [
  (width: 320.0, height: 640.0, scale: 2.0, label: '320/200%'),
  (width: 390.0, height: 844.0, scale: 1.6, label: '390/160%'),
  (width: 768.0, height: 1024.0, scale: 1.6, label: '768/160%'),
  (width: 1440.0, height: 900.0, scale: 1.0, label: '1440/100%'),
];

class _FakeAppDownloadQrService implements AppDownloadQrServiceAdapter {
  _FakeAppDownloadQrService({
    String? initialAndroidUrl,
    String? initialIosUrl,
    String? initialIpaUrl,
  })  : androidUrl = initialAndroidUrl ?? _kDefaultAndroidUrl,
        iosUrl = initialIosUrl ?? _kDefaultIosUrl,
        ipaUrl = initialIpaUrl ?? _kDefaultIpaUrl;

  String androidUrl;
  String iosUrl;
  String ipaUrl;
  Completer<String>? nextAndroidReadCompleter;
  int androidReads = 0;
  int iosReads = 0;
  int androidDownloads = 0;
  int iosInstalls = 0;
  int saveCalls = 0;

  @override
  String get defaultAndroidUrl => _kDefaultAndroidUrl;

  @override
  String get defaultIosUrl => _kDefaultIosUrl;

  @override
  Future<String> getAndroidUrl() async {
    androidReads++;
    final pending = nextAndroidReadCompleter;
    nextAndroidReadCompleter = null;
    if (pending != null) {
      return pending.future;
    }
    return androidUrl;
  }

  @override
  Future<String> getIosUrl() async {
    iosReads++;
    return iosUrl;
  }

  @override
  Future<String> getIpaUrl() async => ipaUrl;

  @override
  Future<bool> downloadAndroid() async {
    androidDownloads++;
    return androidUrl.trim().isNotEmpty;
  }

  @override
  Future<bool> openIosInstall() async {
    iosInstalls++;
    return iosUrl.trim().isNotEmpty;
  }

  @override
  Future<void> setUrls({
    String? androidUrl,
    String? ipaUrl,
    String? iosUrl,
  }) async {
    saveCalls++;
    if (androidUrl != null) this.androidUrl = androidUrl;
    if (ipaUrl != null) this.ipaUrl = ipaUrl;
    if (iosUrl != null) this.iosUrl = iosUrl;
  }
}

class _SimulatedClipboardChannel {
  final List<String?> setPayloads = <String?>[];
  String? storedText;
  Completer<void>? nextSetCompleter;
  Object? nextSetError;

  void reset() {
    setPayloads.clear();
    storedText = null;
    nextSetCompleter = null;
    nextSetError = null;
  }

  Future<dynamic> handle(MethodCall call) async {
    if (call.method == 'Clipboard.setData') {
      final args = call.arguments as Map<dynamic, dynamic>?;
      final text = args?['text'] as String?;
      setPayloads.add(text);

      final pending = nextSetCompleter;
      nextSetCompleter = null;
      if (pending != null) {
        await pending.future;
      }

      final error = nextSetError;
      nextSetError = null;
      if (error != null) {
        throw error;
      }

      storedText = text;
      return null;
    }
    if (call.method == 'Clipboard.getData') {
      if (storedText == null) return null;
      return <String, dynamic>{'text': storedText};
    }
    return null;
  }
}

Future<void> _mountAndOpenDialog(
  WidgetTester tester, {
  required GlobalKey boundaryKey,
  required Size size,
  required double textScale,
  required AppDownloadQrServiceAdapter service,
  String? initialTab,
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);

  final baseTheme = TaskFlowTheme.light();
  final theme = baseTheme.copyWith(
    textTheme: baseTheme.textTheme.apply(fontFamily: 'Roboto'),
  );

  await tester.pumpWidget(
    RepaintBoundary(
      key: boundaryKey,
      child: MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: theme,
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context).copyWith(
            textScaler: TextScaler.linear(textScale),
          ),
          child: child!,
        ),
        home: Scaffold(
          body: Builder(
            builder: (context) => Center(
              child: TextButton(
                onPressed: () => AppDownloadQrDialog.show(
                  context,
                  initialTab: initialTab,
                  service: service,
                ),
                child: const Text('Abrir instalação'),
              ),
            ),
          ),
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();

  await tester.tap(find.text('Abrir instalação'));
  await tester.pumpAndSettle();
  expect(find.byType(AppDownloadQrDialog), findsOneWidget);
  expect(tester.takeException(), isNull);
}

Future<void> _tapVisible(
  WidgetTester tester,
  Finder finder, {
  bool settle = true,
}) async {
  await tester.ensureVisible(finder.first);
  await tester.pumpAndSettle();
  await tester.tap(finder.hitTestable().first);
  if (settle) {
    await tester.pumpAndSettle();
  } else {
    await tester.pump();
  }
}

Future<void> _captureIfConfigured(
  WidgetTester tester,
  GlobalKey boundaryKey,
  String fileName,
) async {
  final dirPath = Platform.environment['TASKFLOW_QR_CAPTURE_DIR'];
  if (dirPath == null || dirPath.trim().isEmpty) return;
  final boundary =
      boundaryKey.currentContext?.findRenderObject() as RenderRepaintBoundary?;
  if (boundary == null) return;

  await tester.runAsync(() async {
    final dir = Directory(dirPath);
    if (!dir.existsSync()) {
      dir.createSync(recursive: true);
    }
    final image = await boundary.toImage();
    try {
      final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
      if (bytes != null) {
        await File('${dir.path}/$fileName.png')
            .writeAsBytes(bytes.buffer.asUint8List());
      }
    } finally {
      image.dispose();
    }
  });
}

void main() {
  final clipboardChannel = _SimulatedClipboardChannel();

  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    await loadRealTestFonts();
  });

  setUp(() {
    clipboardChannel.reset();
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
      SystemChannels.platform,
      clipboardChannel.handle,
    );
  });

  tearDown(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(SystemChannels.platform, null);
  });

  group('UI-AUTH-005 — Fluxo completo no tema Claro (AppDownloadQrDialog)', () {
    for (final vp in _kViewports) {
      testWidgets(
        'preserva links válidos, QR, Android, iOS e Concluído em ${vp.label}',
        (tester) async {
          final boundaryKey = GlobalKey();
          final service = _FakeAppDownloadQrService();

          await _mountAndOpenDialog(
            tester,
            boundaryKey: boundaryKey,
            size: Size(vp.width, vp.height),
            textScale: vp.scale,
            service: service,
          );

          expect(
            find.byType(QrImageView),
            vp.width < 720 ? findsOneWidget : findsNWidgets(2),
          );
          await _captureIfConfigured(
            tester,
            boundaryKey,
            'qr-fluxo-${vp.width.toInt()}-android',
          );

          await _tapVisible(tester, find.text('Baixar APK'));
          expect(service.androidDownloads, 1);

          if (vp.width < 720) {
            await _tapVisible(tester, find.text('iOS (TestFlight)'));
          }
          await _tapVisible(tester, find.text('Abrir no TestFlight'));
          expect(service.iosInstalls, 1);
          await _captureIfConfigured(
            tester,
            boundaryKey,
            'qr-fluxo-${vp.width.toInt()}-ios',
          );

          await _tapVisible(tester, find.text('Concluído'));
          expect(find.byType(AppDownloadQrDialog), findsNothing);
          expect(tester.takeException(), isNull);
        },
      );
    }

    for (final vp in _kViewports) {
      testWidgets(
        'Configurar Links mantém rota válida após >700 ms, cancela na mesma plataforma e atualiza após salvar em ${vp.label}',
        (tester) async {
          final boundaryKey = GlobalKey();
          final service = _FakeAppDownloadQrService();

          await _mountAndOpenDialog(
            tester,
            boundaryKey: boundaryKey,
            size: Size(vp.width, vp.height),
            textScale: vp.scale,
            service: service,
            initialTab: 'ios',
          );

          if (vp.width < 720) {
            expect(find.text('iOS (iPhone / iPad)'), findsOneWidget);
            expect(find.text('Abrir no TestFlight'), findsOneWidget);
          }

          final pendingRead = Completer<String>();
          service.nextAndroidReadCompleter = pendingRead;

          await _tapVisible(tester, find.text('Configurar Links'));
          expect(service.androidReads, 2);
          expect(find.byType(AppDownloadQrDialog), findsOneWidget);
          expect(find.text('Carregando links...'), findsOneWidget);
          expect(
            find.text('Configurar Links de Download Mobile'),
            findsNothing,
          );

          // Simula resposta demorada superior a 700 ms mantendo a rota montada.
          await tester.pump(const Duration(milliseconds: 750));
          expect(find.byType(AppDownloadQrDialog), findsOneWidget);
          expect(
            find.text('Configurar Links de Download Mobile'),
            findsNothing,
          );

          pendingRead.complete(service.androidUrl);
          await tester.pumpAndSettle();

          expect(tester.takeException(), isNull);
          expect(find.byType(AppDownloadQrDialog), findsOneWidget);
          expect(
            find.text('Configurar Links de Download Mobile'),
            findsOneWidget,
          );
          expect(service.saveCalls, 0);
          await _captureIfConfigured(
            tester,
            boundaryKey,
            'qr-fluxo-${vp.width.toInt()}-config-lenta',
          );

          // Cancelar volta ao diálogo original na mesma plataforma (iOS).
          await _tapVisible(tester, find.text('Cancelar'));
          expect(
            find.text('Configurar Links de Download Mobile'),
            findsNothing,
          );
          expect(find.byType(AppDownloadQrDialog), findsOneWidget);
          expect(service.saveCalls, 0);
          if (vp.width < 720) {
            expect(find.text('iOS (iPhone / iPad)'), findsOneWidget);
            expect(find.text('Abrir no TestFlight'), findsOneWidget);
          }

          // Reabre o editor, altera ambos os links fictícios e salva na fixture.
          await _tapVisible(tester, find.text('Configurar Links'));
          expect(
            find.text('Configurar Links de Download Mobile'),
            findsOneWidget,
          );

          final androidField =
              find.byKey(const ValueKey('config_android_url_field'));
          final iosField = find.byKey(const ValueKey('config_ios_url_field'));
          await tester.ensureVisible(androidField);
          await tester.pumpAndSettle();
          await tester.enterText(androidField, _kUpdatedAndroidUrl);

          await tester.ensureVisible(iosField);
          await tester.pumpAndSettle();
          await tester.enterText(iosField, _kUpdatedIosUrl);

          await _tapVisible(tester, find.text('Salvar Alterações'));
          expect(tester.takeException(), isNull);
          expect(
            find.text('Configurar Links de Download Mobile'),
            findsNothing,
          );
          expect(find.byType(AppDownloadQrDialog), findsOneWidget);
          expect(service.saveCalls, 1);
          expect(service.androidUrl, _kUpdatedAndroidUrl);
          expect(service.iosUrl, _kUpdatedIosUrl);

          final view = tester.widget<AppDownloadQrDialogView>(
            find.byType(AppDownloadQrDialogView),
          );
          expect(view.androidUrl, _kUpdatedAndroidUrl);
          expect(view.iosUrl, _kUpdatedIosUrl);

          if (vp.width < 720) {
            expect(find.text('iOS (iPhone / iPad)'), findsOneWidget);
            expect(find.text('Abrir no TestFlight'), findsOneWidget);
          }

          // Confirma que a cópia já entrega o link atualizado da fixture.
          final iosCard = find.byKey(const ValueKey('qr_platform_card_ios'));
          final iosCopyBtn = find.descendant(
            of: iosCard,
            matching: find.widgetWithText(OutlinedButton, 'Copiar Link'),
          );
          await _tapVisible(tester, iosCopyBtn, settle: false);
          expect(clipboardChannel.storedText, _kUpdatedIosUrl);
          expect(find.text('Copiado!'), findsOneWidget);

          await _captureIfConfigured(
            tester,
            boundaryKey,
            'qr-fluxo-${vp.width.toInt()}-links-atualizados',
          );

          await tester.pump(const Duration(seconds: 4));
          await tester.pumpAndSettle();
          await _tapVisible(tester, find.text('Concluído'));
          expect(find.byType(AppDownloadQrDialog), findsNothing);
        },
      );
    }

    for (final vp in _kViewports) {
      testWidgets(
        'link Android vazio mostra indisponibilidade, desabilita ações Android e preserva iOS utilizável em ${vp.label}',
        (tester) async {
          final boundaryKey = GlobalKey();
          final service = _FakeAppDownloadQrService(
            initialAndroidUrl: '',
            initialIosUrl: _kDefaultIosUrl,
          );

          await _mountAndOpenDialog(
            tester,
            boundaryKey: boundaryKey,
            size: Size(vp.width, vp.height),
            textScale: vp.scale,
            service: service,
          );

          final androidCard =
              find.byKey(const ValueKey('qr_platform_card_android'));
          expect(androidCard, findsOneWidget);
          expect(find.text('URL não definida'), findsOneWidget);
          expect(find.text('Link indisponível para Android'), findsOneWidget);
          expect(find.text('Link indisponível'), findsOneWidget);

          final androidCopyFinder = find.descendant(
            of: androidCard,
            matching: find.widgetWithText(OutlinedButton, 'Copiar Link'),
          );
          final androidDownloadFinder = find.descendant(
            of: androidCard,
            matching: find.widgetWithText(ElevatedButton, 'Baixar APK'),
          );

          expect(
            tester.widget<OutlinedButton>(androidCopyFinder).onPressed,
            isNull,
          );
          expect(
            tester.widget<ElevatedButton>(androidDownloadFinder).onPressed,
            isNull,
          );

          await _captureIfConfigured(
            tester,
            boundaryKey,
            'qr-fluxo-${vp.width.toInt()}-android-ausente',
          );

          // Tentar interagir com ações desabilitadas não grava vazio nem dispara callback.
          await tester.ensureVisible(androidCopyFinder);
          await tester.pumpAndSettle();
          await tester.tap(androidCopyFinder, warnIfMissed: false);
          await tester.pump();

          await tester.ensureVisible(androidDownloadFinder);
          await tester.pumpAndSettle();
          await tester.tap(androidDownloadFinder, warnIfMissed: false);
          await tester.pump();

          expect(clipboardChannel.setPayloads, isEmpty);
          final clipboardAfterMissing =
              await Clipboard.getData(Clipboard.kTextPlain);
          expect(clipboardAfterMissing?.text, isNull);
          expect(find.text('Copiado!'), findsNothing);
          expect(service.androidDownloads, 0);

          // A outra plataforma (iOS) permanece totalmente utilizável.
          if (vp.width < 720) {
            await _tapVisible(tester, find.text('iOS (TestFlight)'));
          }

          final iosCard = find.byKey(const ValueKey('qr_platform_card_ios'));
          expect(iosCard, findsOneWidget);
          expect(
            find.descendant(of: iosCard, matching: find.byType(QrImageView)),
            findsOneWidget,
          );

          final iosCopyFinder = find.descendant(
            of: iosCard,
            matching: find.widgetWithText(OutlinedButton, 'Copiar Link'),
          );
          final iosActionFinder = find.descendant(
            of: iosCard,
            matching:
                find.widgetWithText(ElevatedButton, 'Abrir no TestFlight'),
          );

          expect(
            tester.widget<OutlinedButton>(iosCopyFinder).onPressed,
            isNotNull,
          );
          expect(
            tester.widget<ElevatedButton>(iosActionFinder).onPressed,
            isNotNull,
          );

          await _tapVisible(tester, iosCopyFinder, settle: false);
          expect(clipboardChannel.setPayloads, [_kDefaultIosUrl]);
          expect(find.text('Copiado!'), findsOneWidget);

          await _tapVisible(tester, iosActionFinder);
          expect(service.iosInstalls, 1);

          await _captureIfConfigured(
            tester,
            boundaryKey,
            'qr-fluxo-${vp.width.toInt()}-ios-disponivel',
          );

          await tester.pump(const Duration(seconds: 4));
          await tester.pumpAndSettle();
          await _tapVisible(tester, find.text('Concluído'));
          expect(find.byType(AppDownloadQrDialog), findsNothing);
          expect(tester.takeException(), isNull);
        },
      );
    }

    testWidgets(
      'link iOS em branco desabilita iOS e mantém Android utilizável',
      (tester) async {
        final boundaryKey = GlobalKey();
        final service = _FakeAppDownloadQrService(
          initialAndroidUrl: _kDefaultAndroidUrl,
          initialIosUrl: '   ',
        );

        await _mountAndOpenDialog(
          tester,
          boundaryKey: boundaryKey,
          size: const Size(768, 1024),
          textScale: 1.6,
          service: service,
        );

        final androidCard =
            find.byKey(const ValueKey('qr_platform_card_android'));
        final iosCard = find.byKey(const ValueKey('qr_platform_card_ios'));

        expect(
          find.descendant(of: iosCard, matching: find.text('URL não definida')),
          findsOneWidget,
        );
        expect(
          find.descendant(
            of: iosCard,
            matching: find.text('Link indisponível para iOS'),
          ),
          findsOneWidget,
        );

        final iosCopy = find.descendant(
          of: iosCard,
          matching: find.widgetWithText(OutlinedButton, 'Copiar Link'),
        );
        final iosAction = find.descendant(
          of: iosCard,
          matching: find.widgetWithText(ElevatedButton, 'Abrir no TestFlight'),
        );
        expect(tester.widget<OutlinedButton>(iosCopy).onPressed, isNull);
        expect(tester.widget<ElevatedButton>(iosAction).onPressed, isNull);

        final androidAction = find.descendant(
          of: androidCard,
          matching: find.widgetWithText(ElevatedButton, 'Baixar APK'),
        );
        expect(
          tester.widget<ElevatedButton>(androidAction).onPressed,
          isNotNull,
        );
        await _tapVisible(tester, androidAction);
        expect(service.androidDownloads, 1);
        expect(service.iosInstalls, 0);
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'clipboard simulado não anuncia cópia antes do retorno do canal e exibe feedback de sucesso',
      (tester) async {
        final boundaryKey = GlobalKey();
        final service = _FakeAppDownloadQrService();

        await _mountAndOpenDialog(
          tester,
          boundaryKey: boundaryKey,
          size: const Size(390, 844),
          textScale: 1.6,
          service: service,
        );

        final pendingCopy = Completer<void>();
        clipboardChannel.nextSetCompleter = pendingCopy;

        await _tapVisible(
          tester,
          find.widgetWithText(OutlinedButton, 'Copiar Link'),
          settle: false,
        );

        // Antes do retorno do canal: nenhum anúncio de sucesso.
        expect(clipboardChannel.setPayloads, [_kDefaultAndroidUrl]);
        expect(find.text('Copiando...'), findsOneWidget);
        expect(find.text('Copiado!'), findsNothing);
        expect(
          find.text('Link do Android copiado para a área de transferência!'),
          findsNothing,
        );
        final beforeReturn = await Clipboard.getData(Clipboard.kTextPlain);
        expect(beforeReturn?.text, isNull);

        // Após o canal retornar com sucesso: exibe confirmação no botão e SnackBar.
        pendingCopy.complete();
        await tester.pump();

        expect(find.text('Copiado!'), findsOneWidget);
        final afterReturn = await Clipboard.getData(Clipboard.kTextPlain);
        expect(afterReturn?.text, _kDefaultAndroidUrl);

        await tester.pump(const Duration(milliseconds: 300));
        expect(
          find.text('Link do Android copiado para a área de transferência!'),
          findsOneWidget,
        );
        await _captureIfConfigured(
          tester,
          boundaryKey,
          'qr-fluxo-390-clipboard-sucesso',
        );

        await tester.pump(const Duration(seconds: 4));
        await tester.pumpAndSettle();
        expect(find.text('Copiar Link'), findsOneWidget);
        expect(find.text('Copiado!'), findsNothing);
      },
    );

    testWidgets(
      'clipboard simulado exibe feedback de falha sem anunciar Copiado quando o canal lança erro',
      (tester) async {
        final boundaryKey = GlobalKey();
        final service = _FakeAppDownloadQrService();

        await _mountAndOpenDialog(
          tester,
          boundaryKey: boundaryKey,
          size: const Size(390, 844),
          textScale: 1.6,
          service: service,
        );

        clipboardChannel.nextSetError = PlatformException(
          code: 'clipboard_unavailable',
          message: 'Falha simulada no canal de clipboard',
        );

        await _tapVisible(
          tester,
          find.widgetWithText(OutlinedButton, 'Copiar Link'),
          settle: false,
        );

        expect(clipboardChannel.setPayloads, [_kDefaultAndroidUrl]);
        expect(find.text('Copiado!'), findsNothing);
        expect(
          find.text('Link do Android copiado para a área de transferência!'),
          findsNothing,
        );
        expect(
          find.text('Não foi possível copiar o link. Tente novamente.'),
          findsOneWidget,
        );

        await tester.pump(const Duration(milliseconds: 300));
        expect(
          find.text('Não foi possível copiar o link do Android.'),
          findsOneWidget,
        );
        final clipboardAfterError =
            await Clipboard.getData(Clipboard.kTextPlain);
        expect(clipboardAfterError?.text, isNull);

        // O botão continua habilitado para permitir nova tentativa.
        final copyButton = tester.widget<OutlinedButton>(
          find.widgetWithText(OutlinedButton, 'Copiar Link'),
        );
        expect(copyButton.onPressed, isNotNull);

        await _captureIfConfigured(
          tester,
          boundaryKey,
          'qr-fluxo-390-clipboard-falha',
        );

        await tester.pump(const Duration(seconds: 4));
        await tester.pumpAndSettle();
        expect(
          find.text('Não foi possível copiar o link. Tente novamente.'),
          findsNothing,
        );
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'recupera plataforma sem URL após configurar link fictício válido',
      (tester) async {
        final boundaryKey = GlobalKey();
        final service = _FakeAppDownloadQrService(
          initialAndroidUrl: '',
          initialIosUrl: _kDefaultIosUrl,
        );

        await _mountAndOpenDialog(
          tester,
          boundaryKey: boundaryKey,
          size: const Size(390, 844),
          textScale: 1.6,
          service: service,
        );

        expect(find.text('URL não definida'), findsOneWidget);
        expect(
          tester
              .widget<ElevatedButton>(
                find.widgetWithText(ElevatedButton, 'Baixar APK'),
              )
              .onPressed,
          isNull,
        );

        await _tapVisible(tester, find.text('Configurar Links'));
        final androidField =
            find.byKey(const ValueKey('config_android_url_field'));
        await tester.ensureVisible(androidField);
        await tester.pumpAndSettle();
        await tester.enterText(androidField, _kUpdatedAndroidUrl);
        await _tapVisible(tester, find.text('Salvar Alterações'));

        expect(find.text('URL não definida'), findsNothing);
        expect(find.byType(QrImageView), findsOneWidget);
        expect(
          tester
              .widget<ElevatedButton>(
                find.widgetWithText(ElevatedButton, 'Baixar APK'),
              )
              .onPressed,
          isNotNull,
        );

        await _tapVisible(
          tester,
          find.widgetWithText(OutlinedButton, 'Copiar Link'),
          settle: false,
        );
        expect(clipboardChannel.storedText, _kUpdatedAndroidUrl);
        expect(find.text('Copiado!'), findsOneWidget);

        await _tapVisible(tester, find.text('Baixar APK'));
        expect(service.androidDownloads, 1);

        await tester.pump(const Duration(seconds: 4));
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
      },
    );
  });
}
