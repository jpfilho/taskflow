import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:task2026/design_system/taskflow_design_system.dart';
import 'package:task2026/widgets/login_screen.dart';

import 'captura_r3.dart';

Finder campo(String label) => find.byWidgetPredicate(
  (widget) => widget is TextField && widget.decoration?.labelText == label,
);

double contraste(Color a, Color b) {
  final luminancias = [a.computeLuminance(), b.computeLuminance()];
  return (luminancias.reduce(math.max) + 0.05) /
      (luminancias.reduce(math.min) + 0.05);
}

Color corDoTexto(WidgetTester tester, Finder finder) =>
    tester.renderObject<RenderParagraph>(finder).text.style!.color!;

Future<Color> lerPixel(WidgetTester tester, Offset ponto) async {
  final view = tester.binding.renderViews.single;
  final layer = view.debugLayer! as OffsetLayer;
  return (await tester.runAsync(() async {
    final image = await layer.toImage(ponto & const Size(1, 1));
    try {
      final data = (await image.toByteData(
        format: ui.ImageByteFormat.rawRgba,
      ))!;
      return Color.fromARGB(
        data.getUint8(3),
        data.getUint8(0),
        data.getUint8(1),
        data.getUint8(2),
      );
    } finally {
      image.dispose();
    }
  }))!;
}

Future<void> abrir(
  WidgetTester tester,
  ThemeData theme, {
  Size viewport = const Size(1440, 900),
  double escala = 1,
}) async {
  tester.view.physicalSize = viewport;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  await prepararCapturaR3(tester, mesmoSemCaptura: true);
  await tester.pumpWidget(
    MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: theme,
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(
          context,
        ).copyWith(textScaler: TextScaler.linear(escala)),
        child: child!,
      ),
      home: const LoginScreen(),
    ),
  );
  await tester.pumpAndSettle();
}

Future<void> tocar(WidgetTester tester, String label) async {
  final controle = find.text(label);
  await tester.ensureVisible(controle);
  await tester.tap(controle);
  await tester.pumpAndSettle();
}

Future<void> verificarErro(WidgetTester tester, String mensagem) async {
  final aviso = find.text(mensagem);
  expect(aviso, findsOneWidget);
  final frente = corDoTexto(tester, aviso);
  final rect = tester.getRect(aviso);
  final fundo = await lerPixel(
    tester,
    Offset(rect.right + 3, rect.center.dy.floorToDouble()),
  );
  final razao = contraste(frente, fundo);
  debugPrint(
    '$mensagem • frente=${frente.toARGB32().toRadixString(16)} • fundo=${fundo.toARGB32().toRadixString(16)} • contraste=${razao.toStringAsFixed(2)}',
  );
  expect(razao, greaterThanOrEqualTo(4.5), reason: mensagem);
}

void verificarAviso(WidgetTester tester, String mensagem) {
  final aviso = find.text(mensagem);
  expect(aviso, findsOneWidget);
  final ancestral = find.ancestor(of: aviso, matching: find.byType(SnackBar));
  final snackbar = tester.widget<SnackBar>(ancestral);
  final frente = corDoTexto(tester, aviso);
  final fundo = snackbar.backgroundColor!;
  final razao = contraste(frente, fundo);
  debugPrint(
    '$mensagem • frente=${frente.toARGB32().toRadixString(16)} • fundo=${fundo.toARGB32().toRadixString(16)} • contraste=${razao.toStringAsFixed(2)}',
  );
  expect(razao, greaterThanOrEqualTo(4.5), reason: mensagem);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  var consultas = 0;

  setUpAll(() async {
    SharedPreferences.setMockInitialValues({});
    FlutterSecureStorage.setMockInitialValues({});
    await Supabase.initialize(
      url: 'http://127.0.0.1:9',
      anonKey: 'login-contraste-fixture',
      authOptions: const FlutterAuthClientOptions(
        autoRefreshToken: false,
        detectSessionInUri: false,
        localStorage: EmptyLocalStorage(),
      ),
      httpClient: MockClient((_) {
        consultas++;
        throw StateError('Formulário de teste não deve consultar o backend.');
      }),
    );
  });

  setUp(() {
    consultas = 0;
    SharedPreferences.setMockInitialValues({});
    FlutterSecureStorage.setMockInitialValues({});
  });

  for (final (nome, theme) in [
    ('Claro', TaskFlowTheme.light()),
    ('Escuro', TaskFlowTheme.dark()),
    ('AXIA', TaskFlowTheme.axia()),
  ]) {
    testWidgets('erros de Email e Senha são legíveis no tema $nome', (
      tester,
    ) async {
      await abrir(tester, theme);
      await tester.enterText(campo('Email'), 'endereco-invalido');
      await tester.showKeyboard(campo('Senha'));
      await tester.testTextInput.receiveAction(TextInputAction.done);
      await tester.pumpAndSettle();

      await verificarErro(tester, 'Email inválido');
      await verificarErro(tester, 'Digite sua senha');
      expect(consultas, 0);
      if (nome == 'Claro') {
        await capturarR3(tester, 'login-erros-claro', pasta: 'r20');
      }
    });

    testWidgets('recuperação distingue vazio e formato inválido no tema $nome', (
      tester,
    ) async {
      await abrir(tester, theme);
      await tocar(tester, 'ESQUECEU A SENHA?');
      verificarAviso(tester, 'Digite seu email para redefinir a senha');

      // Encerra o primeiro aviso para verificar a segunda mensagem isoladamente.
      await tester.pump(const Duration(seconds: 5));
      await tester.pumpAndSettle();
      await tester.enterText(campo('Email'), 'endereco-invalido');
      await tocar(tester, 'ESQUECEU A SENHA?');
      verificarAviso(tester, 'Email inválido');
      expect(consultas, 0);
    });
  }

  testWidgets('AD mostra seus avisos no celular a 160%', (tester) async {
    await abrir(
      tester,
      TaskFlowTheme.light(),
      viewport: const Size(390, 844),
      escala: 1.6,
    );
    await tocar(tester, 'Rede Chesf (AD)');
    await tocar(tester, 'ENTRAR COM REDE CHESF');
    await tester.ensureVisible(find.text('Digite seu usuário de rede'));
    await tester.pumpAndSettle();
    await verificarErro(tester, 'Digite seu usuário de rede');
    await verificarErro(tester, 'Digite sua senha');
    expect(find.text('Digite seu email'), findsNothing);
    expect(tester.takeException(), isNull);
    expect(consultas, 0);
    await capturarR3(tester, 'login-rede-chesf-erros', pasta: 'r20');
  });

  testWidgets(
    'cadastro aplica o erro ao campo certo e recupera enquanto digita',
    (tester) async {
      await abrir(tester, TaskFlowTheme.light());
      await tocar(tester, 'CRIAR UMA CONTA');
      await tocar(tester, 'CRIAR CONTA');
      await verificarErro(tester, 'Digite seu email');
      await verificarErro(tester, 'Digite sua senha');
      await tester.enterText(campo('Email'), 'auditoria@example.invalid');
      await tester.pumpAndSettle();
      expect(find.text('Digite seu email'), findsNothing);
      expect(find.text('Digite sua senha'), findsOneWidget);
      expect(consultas, 0);
    },
  );

  testWidgets(
    'Tab chega aos campos e os indicadores de foco e erro têm contraste',
    (tester) async {
      await abrir(tester, TaskFlowTheme.light());
      final email = campo('Email');
      final senha = campo('Senha');
      await tester.tap(email);
      await tester.pumpAndSettle();
      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.pumpAndSettle();
      bool focado(Finder finder) => tester
          .widget<EditableText>(
            find.descendant(of: finder, matching: find.byType(EditableText)),
          )
          .focusNode
          .hasFocus;
      expect(focado(senha), isTrue);

      final retangulo = tester.getRect(senha);
      final fundos = [
        await lerPixel(tester, retangulo.topLeft + const Offset(9, 23)),
        await lerPixel(tester, retangulo.topLeft + const Offset(-3, 23)),
      ];
      final estilo = tester.widget<TextField>(senha).decoration!;
      for (final borda in [
        estilo.focusedBorder,
        estilo.errorBorder,
        estilo.focusedErrorBorder,
      ]) {
        for (final fundo in fundos) {
          final cor = Color.alphaBlend(borda!.borderSide.color, fundo);
          final razao = contraste(cor, fundo);
          debugPrint(
            'Indicador de campo • contraste=${razao.toStringAsFixed(2)}',
          );
          expect(razao, greaterThanOrEqualTo(3));
        }
      }
      await tester.testTextInput.receiveAction(TextInputAction.done);
      await tester.pumpAndSettle();
      expect(focado(email), isTrue);
      expect(find.text('Digite seu email'), findsOneWidget);
      expect(find.text('Digite sua senha'), findsOneWidget);

      await tester.enterText(email, 'auditoria@example.invalid');
      await tester.tap(senha);
      await tester.pumpAndSettle();
      await tester.testTextInput.receiveAction(TextInputAction.done);
      await tester.pumpAndSettle();
      expect(focado(senha), isTrue);
      expect(find.text('Digite seu email'), findsNothing);
      expect(find.text('Digite sua senha'), findsOneWidget);
      expect(consultas, 0);
    },
  );

  testWidgets(
    'email em formato aceito informa indisponibilidade sem consultar cadastro',
    (tester) async {
      await abrir(
        tester,
        TaskFlowTheme.light(),
        viewport: const Size(390, 844),
        escala: 1.6,
      );
      await tester.enterText(campo('Email'), 'auditoria@example.invalid');
      await tocar(tester, 'ESQUECEU A SENHA?');
      const aviso =
          'A recuperação por email ainda não está disponível. Procure o suporte do Task Flow.';
      verificarAviso(tester, aviso);
      expect(find.text('Email de redefinição de senha enviado!'), findsNothing);
      expect(consultas, 0);
      expect(tester.takeException(), isNull);
      await capturarR3(tester, 'recuperacao-indisponivel-claro', pasta: 'r20');
    },
  );
}
