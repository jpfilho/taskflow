import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:qr_flutter/qr_flutter.dart';
import 'package:task2026/design_system/taskflow_design_system.dart';
import 'package:task2026/widgets/app_download_qr_dialog.dart';

const String _fakeAndroidUrl = 'https://example.invalid/taskflow-test.apk';
const String _fakeIosUrl = 'https://example.invalid/testflight-invite';

void _setViewport(WidgetTester tester, Size size) {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
}

Widget _buildClaroApp({
  required Widget home,
  double textScale = 1.0,
}) {
  return MaterialApp(
    theme: TaskFlowTheme.light(),
    builder: (context, child) {
      final mediaQuery = MediaQuery.of(context);
      return MediaQuery(
        data: mediaQuery.copyWith(
          textScaler: TextScaler.linear(textScale),
        ),
        child: child!,
      );
    },
    home: home,
  );
}

void main() {
  String? copiedClipboardText;
  final List<MethodCall> clipboardSetCalls = <MethodCall>[];

  setUp(() {
    copiedClipboardText = null;
    clipboardSetCalls.clear();
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(SystemChannels.platform, (MethodCall call) async {
      if (call.method == 'Clipboard.setData') {
        clipboardSetCalls.add(call);
        final args = call.arguments as Map<dynamic, dynamic>?;
        copiedClipboardText = args?['text'] as String?;
        return null;
      }
      if (call.method == 'Clipboard.getData') {
        return <String, dynamic>{'text': copiedClipboardText};
      }
      return null;
    });
  });

  tearDown(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(SystemChannels.platform, null);
  });

  group('AppDownloadQrDialogView — Tema Claro', () {
    testWidgets(
      'fecha o diálogo pelo botão Concluído em 320x568 com escala 200% sem overflow',
      (tester) async {
        _setViewport(tester, const Size(320, 568));

        await tester.pumpWidget(
          _buildClaroApp(
            textScale: 2.0,
            home: Scaffold(
              body: Builder(
                builder: (context) => Center(
                  child: ElevatedButton(
                    onPressed: () {
                      showDialog<void>(
                        context: context,
                        builder: (dialogContext) => AppDownloadQrDialogView(
                          androidUrl: _fakeAndroidUrl,
                          iosUrl: _fakeIosUrl,
                          onDownloadAndroid: () {},
                          onOpenIosInstall: () {},
                          onConfigureLinks: () {},
                          onClose: () => Navigator.of(dialogContext).pop(),
                        ),
                      );
                    },
                    child: const Text('Abrir QR'),
                  ),
                ),
              ),
            ),
          ),
        );

        await tester.tap(find.text('Abrir QR'));
        await tester.pumpAndSettle();

        expect(tester.takeException(), isNull);
        expect(find.byType(AppDownloadQrDialogView), findsOneWidget);
        expect(find.text('Concluído'), findsOneWidget);

        final doneRect = tester.getRect(find.text('Concluído'));
        expect(doneRect.left, greaterThanOrEqualTo(0));
        expect(doneRect.right, lessThanOrEqualTo(320));
        expect(doneRect.top, greaterThanOrEqualTo(0));
        expect(doneRect.bottom, lessThanOrEqualTo(568));

        await tester.tap(find.text('Concluído'));
        await tester.pumpAndSettle();

        expect(find.byType(AppDownloadQrDialogView), findsNothing);
      },
    );

    testWidgets('fecha o diálogo pelo botão Fechar do cabeçalho', (tester) async {
      _setViewport(tester, const Size(390, 844));

      await tester.pumpWidget(
        _buildClaroApp(
          home: Scaffold(
            body: Builder(
              builder: (context) => Center(
                child: ElevatedButton(
                  onPressed: () {
                    showDialog<void>(
                      context: context,
                      builder: (_) => AppDownloadQrDialogView(
                        androidUrl: _fakeAndroidUrl,
                        iosUrl: _fakeIosUrl,
                        onDownloadAndroid: () {},
                        onOpenIosInstall: () {},
                        onConfigureLinks: () {},
                      ),
                    );
                  },
                  child: const Text('Abrir QR'),
                ),
              ),
            ),
          ),
        ),
      );

      await tester.tap(find.text('Abrir QR'));
      await tester.pumpAndSettle();

      expect(find.byType(AppDownloadQrDialogView), findsOneWidget);

      await tester.tap(find.byTooltip('Fechar'));
      await tester.pumpAndSettle();

      expect(find.byType(AppDownloadQrDialogView), findsNothing);
    });

    testWidgets(
      'alterna entre abas Android e iOS em 320x568 com escala 200% sem overflow',
      (tester) async {
        _setViewport(tester, const Size(320, 568));

        await tester.pumpWidget(
          _buildClaroApp(
            textScale: 2.0,
            home: Scaffold(
              body: AppDownloadQrDialogView(
                androidUrl: _fakeAndroidUrl,
                iosUrl: _fakeIosUrl,
                onDownloadAndroid: () {},
                onOpenIosInstall: () {},
                onConfigureLinks: () {},
                onClose: () {},
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(tester.takeException(), isNull);
        expect(find.text('Android'), findsOneWidget);
        expect(find.text('Baixar APK'), findsOneWidget);
        expect(find.text('Abrir no TestFlight'), findsNothing);
        expect(find.byType(QrImageView), findsOneWidget);

        await tester.ensureVisible(find.text('iOS (TestFlight)'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('iOS (TestFlight)'));
        await tester.pumpAndSettle();

        expect(tester.takeException(), isNull);
        expect(find.text('iOS (iPhone / iPad)'), findsOneWidget);
        expect(find.text('Apple TestFlight'), findsOneWidget);
        expect(find.text('Abrir no TestFlight'), findsOneWidget);
        expect(find.text('Baixar APK'), findsNothing);
        expect(find.byType(QrImageView), findsOneWidget);

        await tester.ensureVisible(find.text('Android (APK)'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Android (APK)'));
        await tester.pumpAndSettle();

        expect(tester.takeException(), isNull);
        expect(find.text('Android'), findsOneWidget);
        expect(find.text('Baixar APK'), findsOneWidget);
        expect(find.text('Abrir no TestFlight'), findsNothing);
      },
    );

    testWidgets('respeita initialTab iOS no layout mobile', (tester) async {
      _setViewport(tester, const Size(390, 844));

      await tester.pumpWidget(
        _buildClaroApp(
          home: Scaffold(
            body: AppDownloadQrDialogView(
              initialTab: 'ios',
              androidUrl: _fakeAndroidUrl,
              iosUrl: _fakeIosUrl,
              onDownloadAndroid: () {},
              onOpenIosInstall: () {},
              onConfigureLinks: () {},
              onClose: () {},
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
      expect(find.text('iOS (iPhone / iPad)'), findsOneWidget);
      expect(find.text('Abrir no TestFlight'), findsOneWidget);
      expect(find.text('Baixar APK'), findsNothing);
    });

    testWidgets(
      'copia link com clipboard simulado, exibe feedback visual e SnackBar para Android e iOS',
      (tester) async {
        _setViewport(tester, const Size(390, 844));

        await tester.pumpWidget(
          _buildClaroApp(
            home: Scaffold(
              body: AppDownloadQrDialogView(
                androidUrl: _fakeAndroidUrl,
                iosUrl: _fakeIosUrl,
                onDownloadAndroid: () {},
                onOpenIosInstall: () {},
                onConfigureLinks: () {},
                onClose: () {},
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('Copiar Link'), findsOneWidget);
        expect(find.text('Copiado!'), findsNothing);

        await tester.ensureVisible(find.text('Copiar Link'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Copiar Link'));
        await tester.pump();

        expect(clipboardSetCalls, hasLength(1));
        expect(copiedClipboardText, _fakeAndroidUrl);
        final androidClipboard = await Clipboard.getData(Clipboard.kTextPlain);
        expect(androidClipboard?.text, _fakeAndroidUrl);
        expect(find.text('Copiado!'), findsOneWidget);
        expect(find.byIcon(Icons.check_circle_rounded), findsAtLeastNWidgets(1));

        await tester.pump(const Duration(milliseconds: 300));
        expect(
          find.text('Link do Android copiado para a área de transferência!'),
          findsOneWidget,
        );

        await tester.pump(const Duration(seconds: 4));
        await tester.pumpAndSettle();
        expect(find.text('Copiar Link'), findsOneWidget);
        expect(find.text('Copiado!'), findsNothing);

        await tester.ensureVisible(find.text('iOS (TestFlight)'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('iOS (TestFlight)'));
        await tester.pumpAndSettle();

        await tester.ensureVisible(find.text('Copiar Link'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Copiar Link'));
        await tester.pump();

        expect(clipboardSetCalls, hasLength(2));
        expect(copiedClipboardText, _fakeIosUrl);
        final iosClipboard = await Clipboard.getData(Clipboard.kTextPlain);
        expect(iosClipboard?.text, _fakeIosUrl);
        expect(find.text('Copiado!'), findsOneWidget);

        await tester.pump(const Duration(milliseconds: 300));
        expect(
          find.text(
            'Link do iOS (iPhone / iPad) copiado para a área de transferência!',
          ),
          findsOneWidget,
        );

        await tester.pump(const Duration(seconds: 4));
        await tester.pumpAndSettle();
        expect(find.text('Copiar Link'), findsOneWidget);
      },
    );

    testWidgets(
      'renderiza sem overflow em 390x844 com escala 160%',
      (tester) async {
        _setViewport(tester, const Size(390, 844));

        await tester.pumpWidget(
          _buildClaroApp(
            textScale: 1.6,
            home: Scaffold(
              body: AppDownloadQrDialogView(
                androidUrl: _fakeAndroidUrl,
                iosUrl: _fakeIosUrl,
                onDownloadAndroid: () {},
                onOpenIosInstall: () {},
                onConfigureLinks: () {},
                onClose: () {},
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(tester.takeException(), isNull);
        expect(find.text('Android (APK)'), findsOneWidget);
        expect(find.text('iOS (TestFlight)'), findsOneWidget);
        expect(find.text('Configurar Links'), findsOneWidget);
        expect(find.text('Concluído'), findsOneWidget);
      },
    );

    testWidgets(
      'renderiza lado a lado em tablet e desktop reaproveitando ações sem tocar URLs reais',
      (tester) async {
        var androidDownloadCalls = 0;
        var iosInstallCalls = 0;
        var configureLinksCalls = 0;

        for (final viewport in const [Size(768, 1024), Size(1280, 800)]) {
          _setViewport(tester, viewport);

          await tester.pumpWidget(
            _buildClaroApp(
              home: Scaffold(
                body: AppDownloadQrDialogView(
                  androidUrl: _fakeAndroidUrl,
                  iosUrl: _fakeIosUrl,
                  onDownloadAndroid: () => androidDownloadCalls++,
                  onOpenIosInstall: () => iosInstallCalls++,
                  onConfigureLinks: () => configureLinksCalls++,
                  onClose: () {},
                ),
              ),
            ),
          );
          await tester.pumpAndSettle();

          expect(tester.takeException(), isNull);
          expect(find.text('Android (APK)'), findsNothing);
          expect(find.text('iOS (TestFlight)'), findsNothing);
          expect(find.text('Baixar APK'), findsOneWidget);
          expect(find.text('Abrir no TestFlight'), findsOneWidget);
          expect(find.byType(QrImageView), findsNWidgets(2));
        }

        await tester.ensureVisible(find.text('Baixar APK'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Baixar APK'));
        await tester.pump();

        await tester.ensureVisible(find.text('Abrir no TestFlight'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Abrir no TestFlight'));
        await tester.pump();

        await tester.ensureVisible(find.text('Configurar Links'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Configurar Links'));
        await tester.pump();

        expect(androidDownloadCalls, 1);
        expect(iosInstallCalls, 1);
        expect(configureLinksCalls, 1);
      },
    );

    testWidgets(
      'temas Escuro e AXIA preservam roteamento legado em desktop (1440×900) e mobile (640×900)',
      (tester) async {
        final legacyHeaderFinder = find.byWidgetPredicate(
          (widget) =>
              widget is Container &&
              widget.decoration is BoxDecoration &&
              (widget.decoration as BoxDecoration).color ==
                  const Color(0xFF0F172A),
        );

        Widget buildLegacyHost(ThemeData theme) {
          return MaterialApp(
            theme: theme,
            builder: (context, child) {
              final mediaQuery = MediaQuery.of(context);
              return MediaQuery(
                data: mediaQuery.copyWith(
                  textScaler: const TextScaler.linear(0.5),
                ),
                child: child!,
              );
            },
            home: Scaffold(
              body: AppDownloadQrDialogView(
                androidUrl: _fakeAndroidUrl,
                iosUrl: _fakeIosUrl,
                onDownloadAndroid: () {},
                onOpenIosInstall: () {},
                onConfigureLinks: () {},
                onClose: () {},
              ),
            ),
          );
        }

        for (final theme in [TaskFlowTheme.dark(), TaskFlowTheme.axia()]) {
          _setViewport(tester, const Size(1440, 900));
          await tester.pumpWidget(buildLegacyHost(theme));
          await tester.pumpAndSettle();

          expect(tester.takeException(), isNull);
          expect(legacyHeaderFinder, findsOneWidget);
          expect(find.byType(Divider), findsNothing);
          expect(find.byType(TabBar), findsNothing);
          expect(find.byType(QrImageView), findsNWidgets(2));
          expect(find.text('Baixar APK'), findsOneWidget);
          expect(find.text('Abrir no TestFlight'), findsOneWidget);
          expect(find.text('Configurar Links'), findsOneWidget);
          expect(find.text('Concluído'), findsOneWidget);

          _setViewport(tester, const Size(640, 900));
          await tester.pumpWidget(buildLegacyHost(theme));
          await tester.pumpAndSettle();

          expect(tester.takeException(), isNull);
          expect(legacyHeaderFinder, findsOneWidget);
          expect(find.byType(Divider), findsNothing);
          expect(find.byType(TabBar), findsOneWidget);
          expect(find.byType(TabBarView), findsOneWidget);
        }
      },
    );
  });
}
