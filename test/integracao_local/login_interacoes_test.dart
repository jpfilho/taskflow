import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:task2026/design_system/taskflow_design_system.dart';
import 'package:task2026/widgets/login_screen.dart';

import 'captura_r3.dart';

Finder campo(String rotulo) => find.byWidgetPredicate(
  (widget) => widget is TextField && widget.decoration?.labelText == rotulo,
);

Finder erroNoCampo(String rotulo, String erro) => find.descendant(
  of: find.ancestor(of: campo(rotulo), matching: find.byType(TextFormField)),
  matching: find.text(erro),
);

Future<void> abrir(WidgetTester tester) async {
  tester.view.physicalSize = const Size(1440, 900);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  await tester.pumpWidget(MaterialApp(
    theme: TaskFlowTheme.light(),
    home: const LoginScreen(),
  ));
  await tester.pumpAndSettle();
}

Future<void> clicar(WidgetTester tester, String texto) async {
  final target = find.text(texto);
  await tester.ensureVisible(target);
  await tester.tap(target);
  await tester.pumpAndSettle();
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  var consultas = 0;

  setUpAll(() async {
    SharedPreferences.setMockInitialValues({});
    FlutterSecureStorage.setMockInitialValues({});
    await Supabase.initialize(
      url: 'http://127.0.0.1:9',
      anonKey: 'login-form-test-only',
      authOptions: const FlutterAuthClientOptions(
        autoRefreshToken: false,
        detectSessionInUri: false,
        localStorage: EmptyLocalStorage(),
      ),
      httpClient: MockClient((_) {
        consultas++;
        throw StateError('O teste de formulário não deve consultar o backend.');
      }),
    );
  });

  setUp(() {
    consultas = 0;
    SharedPreferences.setMockInitialValues({});
    FlutterSecureStorage.setMockInitialValues({});
  });

  testWidgets('os avisos somem conforme os campos são corrigidos', (tester) async {
    await abrir(tester);
    await clicar(tester, 'ENTRAR');
    expect(erroNoCampo('Email', 'Digite seu email'), findsOneWidget);
    expect(erroNoCampo('Senha', 'Digite sua senha'), findsOneWidget);

    await tester.enterText(campo('Email'), 'auditoria@example.invalid');
    await tester.pumpAndSettle();
    expect(erroNoCampo('Email', 'Digite seu email'), findsNothing);
    expect(erroNoCampo('Senha', 'Digite sua senha'), findsOneWidget);

    await tester.enterText(campo('Senha'), 'somente-teste');
    await tester.pumpAndSettle();
    expect(erroNoCampo('Senha', 'Digite sua senha'), findsNothing);
  });

  testWidgets('a ação do teclado aciona a mesma validação do botão', (tester) async {
    await abrir(tester);
    await tester.showKeyboard(campo('Senha'));
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.pumpAndSettle();

    expect(erroNoCampo('Email', 'Digite seu email'), findsOneWidget);
    expect(erroNoCampo('Senha', 'Digite sua senha'), findsOneWidget);
  });

  testWidgets('clicar no método ativo preserva o preenchimento', (tester) async {
    await abrir(tester);
    await tester.enterText(campo('Email'), 'auditoria@example.invalid');
    await tester.enterText(campo('Senha'), 'somente-teste');
    await clicar(tester, 'Email Task Flow');
    expect(tester.widget<TextField>(campo('Email')).controller?.text, 'auditoria@example.invalid');
    expect(tester.widget<TextField>(campo('Senha')).controller?.text, 'somente-teste');
  });

  testWidgets('ao trocar para AD, o erro de Email não invade Usuário de Rede', (tester) async {
    await abrir(tester);
    await clicar(tester, 'ENTRAR');
    await clicar(tester, 'Rede Chesf (AD)');
    expect(campo('Usuário de Rede (AD)'), findsOneWidget);
    expect(erroNoCampo('Usuário de Rede (AD)', 'Digite seu email'), findsNothing);

    await clicar(tester, 'ENTRAR COM REDE CHESF');
    expect(erroNoCampo('Usuário de Rede (AD)', 'Digite seu usuário de rede'), findsOneWidget);
    expect(erroNoCampo('Senha', 'Digite sua senha'), findsOneWidget);
  });

  testWidgets('o erro de Senha não ocupa Nome ao abrir o cadastro', (tester) async {
    await abrir(tester);
    await clicar(tester, 'ENTRAR');
    await clicar(tester, 'CRIAR UMA CONTA');
    expect(campo('Nome (opcional)'), findsOneWidget);
    expect(erroNoCampo('Nome (opcional)', 'Digite sua senha'), findsNothing);
  });

  testWidgets('o botão de cadastro identifica a criação de conta', (tester) async {
    await abrir(tester);
    await clicar(tester, 'CRIAR UMA CONTA');
    expect(find.widgetWithText(ElevatedButton, 'CRIAR CONTA'), findsOneWidget);
    expect(find.widgetWithText(ElevatedButton, 'ENTRAR'), findsNothing);
  });

  testWidgets('recuperação rejeita endereço sem arroba antes de consultar', (
    tester,
  ) async {
    await prepararCapturaR3(tester);
    await abrir(tester);
    await tester.enterText(campo('Email'), 'endereco-invalido');
    await clicar(tester, 'ESQUECEU A SENHA?');
    expect(find.text('Email inválido'), findsOneWidget);
    expect(consultas, 0);
    final aviso = find.text('Email inválido');
    final foreground = tester.widget<Text>(aviso).style!.color!.computeLuminance();
    final snack = find.ancestor(of: aviso, matching: find.byType(SnackBar));
    final background =
        tester.widget<SnackBar>(snack).backgroundColor!.computeLuminance();
    expect((background + 0.05) / (foreground + 0.05), greaterThanOrEqualTo(4.5));
    await capturarR3(tester, 'login-email-invalido', pasta: 'r6');
  });
}
