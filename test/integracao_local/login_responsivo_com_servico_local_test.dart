import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:http/testing.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:task2026/design_system/taskflow_design_system.dart';
import 'package:task2026/widgets/login_screen.dart';

class _ViewportCase {
  final String name;
  final Size size;
  final double textScale;

  const _ViewportCase({
    required this.name,
    required this.size,
    required this.textScale,
  });
}

const _claroViewportCases = <_ViewportCase>[
  _ViewportCase(
    name: '320x640 @ 200%',
    size: Size(320, 640),
    textScale: 2.0,
  ),
  _ViewportCase(
    name: '390x844 @ 160%',
    size: Size(390, 844),
    textScale: 1.6,
  ),
  _ViewportCase(
    name: '768x900 @ 160%',
    size: Size(768, 900),
    textScale: 1.6,
  ),
  _ViewportCase(
    name: '1440x900 @ 100%',
    size: Size(1440, 900),
    textScale: 1.0,
  ),
];

const _desktopSmokeViewport = _ViewportCase(
  name: '1440x900 @ 100%',
  size: Size(1440, 900),
  textScale: 1.0,
);

Future<void> _runWithCapturedErrors(
  Future<void> Function(List<FlutterErrorDetails> errors) body,
) async {
  final errors = <FlutterErrorDetails>[];
  final previousOnError = FlutterError.onError;
  FlutterError.onError = errors.add;
  try {
    await body(errors);
  } finally {
    FlutterError.onError = previousOnError;
  }
}

void _expectNoFlutterErrors(List<FlutterErrorDetails> errors) {
  expect(
    errors,
    isEmpty,
    reason: errors.map((e) => e.exceptionAsString()).join('\n'),
  );
}

void _expectNoNonOverflowErrors(List<FlutterErrorDetails> errors) {
  final nonOverflowErrors = errors.where(
    (e) => !e.exceptionAsString().contains('A RenderFlex overflowed'),
  );
  expect(
    nonOverflowErrors,
    isEmpty,
    reason: nonOverflowErrors.map((e) => e.exceptionAsString()).join('\n'),
  );
}

Future<void> _pumpLoginScreen(
  WidgetTester tester, {
  required Size viewportSize,
  required double textScale,
  double keyboardHeight = 0,
  ThemeData? theme,
}) async {
  tester.view.physicalSize = viewportSize;
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);

  await tester.pumpWidget(
    MaterialApp(
      theme: theme ?? TaskFlowTheme.light(),
      builder: (context, child) {
        final mediaQuery = MediaQuery.of(context);
        return MediaQuery(
          data: mediaQuery.copyWith(
            textScaler: TextScaler.linear(textScale),
            viewInsets: EdgeInsets.only(bottom: keyboardHeight),
          ),
          child: child!,
        );
      },
      home: const LoginScreen(),
    ),
  );
  await tester.pumpAndSettle();
}

void _expectWithinHorizontalBounds(
  WidgetTester tester,
  Finder finder,
  double viewportWidth, {
  required String description,
}) {
  expect(finder, findsOneWidget, reason: '$description deve existir');
  final rect = tester.getRect(finder);
  expect(
    rect.width,
    greaterThan(0),
    reason: '$description deve ter largura positiva',
  );
  expect(
    rect.height,
    greaterThan(0),
    reason: '$description deve ter altura positiva',
  );
  expect(
    rect.left,
    greaterThanOrEqualTo(0),
    reason: '$description não deve ultrapassar a borda esquerda',
  );
  expect(
    rect.right,
    lessThanOrEqualTo(viewportWidth + 0.5),
    reason: '$description não deve ultrapassar a borda direita ($viewportWidth)',
  );
}

Finder _optionInkWell(String label) => find.ancestor(
  of: find.text(label),
  matching: find.byType(InkWell),
);

Material _optionMaterial(WidgetTester tester, String label) =>
    tester.widget<Material>(
      find
          .ancestor(
            of: find.text(label),
            matching: find.byType(Material),
          )
          .first,
    );

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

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
      httpClient: MockClient((_) => throw StateError('O teste de formulário não deve consultar o backend.')),
    );
  });

  group('UI-AUTH-001 — Login responsivo exclusivo do tema Claro', () {
    for (final viewport in _claroViewportCases) {
      testWidgets(
        'renderiza sem overflow com métodos legíveis e acionáveis em ${viewport.name}',
        (tester) async {
          await _runWithCapturedErrors((errors) async {
            await _pumpLoginScreen(
              tester,
              viewportSize: viewport.size,
              textScale: viewport.textScale,
              theme: TaskFlowTheme.light(),
            );

            _expectNoFlutterErrors(errors);

            // Identidade, rótulos e opções preservados
            expect(find.text('Task Flow'), findsOneWidget);
            expect(find.text('Email Task Flow'), findsOneWidget);
            expect(find.text('Rede Chesf (AD)'), findsOneWidget);
            expect(find.text('Email'), findsOneWidget);
            expect(find.text('Senha'), findsOneWidget);
            expect(find.text('ENTRAR'), findsOneWidget);
            expect(find.text('OU'), findsOneWidget);
            expect(
              find.text('Entrar com Microsoft (Entra ID)'),
              findsOneWidget,
            );
            expect(find.text('CRIAR UMA CONTA'), findsOneWidget);
            expect(find.text('ESQUECEU A SENHA?'), findsOneWidget);

            // Aprimoramentos responsivos ativos no Claro
            final emailOption = _optionInkWell('Email Task Flow');
            final adOption = _optionInkWell('Rede Chesf (AD)');
            final submitButton = find.ancestor(
              of: find.text('ENTRAR'),
              matching: find.byType(ElevatedButton),
            );
            final microsoftButton = find.ancestor(
              of: find.text('Entrar com Microsoft (Entra ID)'),
              matching: find.byType(OutlinedButton),
            );
            expect(
              find.ancestor(
                of: find.text('Entrar com Microsoft (Entra ID)'),
                matching: find.byType(Flexible),
              ),
              findsOneWidget,
            );

            _expectWithinHorizontalBounds(
              tester,
              emailOption,
              viewport.size.width,
              description: 'Seletor Email Task Flow',
            );
            _expectWithinHorizontalBounds(
              tester,
              adOption,
              viewport.size.width,
              description: 'Seletor Rede Chesf (AD)',
            );
            _expectWithinHorizontalBounds(
              tester,
              submitButton,
              viewport.size.width,
              description: 'Botão ENTRAR',
            );
            _expectWithinHorizontalBounds(
              tester,
              microsoftButton,
              viewport.size.width,
              description: 'Botão Microsoft (Entra ID)',
            );

            // Ordem e não sobreposição das opções do seletor
            final emailRect = tester.getRect(emailOption);
            final adRect = tester.getRect(adOption);
            expect(emailRect.overlaps(adRect), isFalse);
            expect(emailRect.height, greaterThanOrEqualTo(44));
            expect(adRect.height, greaterThanOrEqualTo(44));
            expect(
              emailRect.top < adRect.top ||
                  (emailRect.top == adRect.top && emailRect.left < adRect.left),
              isTrue,
              reason: 'Email Task Flow deve preceder Rede Chesf (AD)',
            );

            // Cores de seleção preservadas
            expect(
              _optionMaterial(tester, 'Email Task Flow').color,
              AxiaColors.primaryBlue,
            );
            expect(
              _optionMaterial(tester, 'Rede Chesf (AD)').color,
              Colors.transparent,
            );

            // Botões acionáveis sem disparar autenticação real
            await tester.ensureVisible(submitButton);
            await tester.pumpAndSettle();
            expect(
              tester.widget<ElevatedButton>(submitButton).onPressed,
              isNotNull,
            );
            expect(submitButton.hitTestable(), findsOneWidget);

            await tester.ensureVisible(microsoftButton);
            await tester.pumpAndSettle();
            expect(
              tester.widget<OutlinedButton>(microsoftButton).onPressed,
              isNotNull,
            );
            expect(microsoftButton.hitTestable(), findsOneWidget);

            _expectNoFlutterErrors(errors);
          });
        },
      );
    }

    for (final viewport in _claroViewportCases.take(2)) {
      testWidgets(
        'alterna métodos e modo cadastro sem overflow em ${viewport.name}',
        (tester) async {
          await _runWithCapturedErrors((errors) async {
            await _pumpLoginScreen(
              tester,
              viewportSize: viewport.size,
              textScale: viewport.textScale,
              theme: TaskFlowTheme.light(),
            );

            final adOption = _optionInkWell('Rede Chesf (AD)');
            await tester.ensureVisible(adOption);
            await tester.pumpAndSettle();
            await tester.tap(adOption);
            await tester.pumpAndSettle();

            _expectNoFlutterErrors(errors);
            expect(find.text('Usuário de Rede (AD)'), findsOneWidget);
            expect(find.text('Domínio: redechesf.local'), findsOneWidget);
            expect(find.text('ENTRAR COM REDE CHESF'), findsOneWidget);
            expect(
              _optionMaterial(tester, 'Rede Chesf (AD)').color,
              const Color(0xFF0078D4),
            );
            expect(
              _optionMaterial(tester, 'Email Task Flow').color,
              Colors.transparent,
            );

            final adSubmitButton = find.ancestor(
              of: find.text('ENTRAR COM REDE CHESF'),
              matching: find.byType(ElevatedButton),
            );
            _expectWithinHorizontalBounds(
              tester,
              adSubmitButton,
              viewport.size.width,
              description: 'Botão ENTRAR COM REDE CHESF',
            );

            // Retorna ao modo Email Task Flow
            final emailOption = _optionInkWell('Email Task Flow');
            await tester.ensureVisible(emailOption);
            await tester.pumpAndSettle();
            await tester.tap(emailOption);
            await tester.pumpAndSettle();

            _expectNoFlutterErrors(errors);
            expect(find.text('Email'), findsOneWidget);
            expect(find.text('ENTRAR'), findsOneWidget);

            // Alterna para CRIAR UMA CONTA e volta para login (sem enviar formulário)
            final createAccountButton = find.text('CRIAR UMA CONTA');
            await tester.ensureVisible(createAccountButton);
            await tester.pumpAndSettle();
            await tester.tap(createAccountButton);
            await tester.pumpAndSettle();

            _expectNoFlutterErrors(errors);
            expect(find.text('Crie sua conta'), findsOneWidget);
            expect(find.text('Nome (opcional)'), findsOneWidget);
            expect(find.text('JÁ TENHO UMA CONTA'), findsOneWidget);

            final backToLoginButton = find.text('JÁ TENHO UMA CONTA');
            await tester.ensureVisible(backToLoginButton);
            await tester.pumpAndSettle();
            await tester.tap(backToLoginButton);
            await tester.pumpAndSettle();

            _expectNoFlutterErrors(errors);
            expect(find.text('CRIAR UMA CONTA'), findsOneWidget);
          });
        },
      );

      testWidgets(
        'preserva foco e acesso aos métodos com teclado aberto em ${viewport.name}',
        (tester) async {
          const keyboardHeight = 260.0;
          final visibleHeight = viewport.size.height - keyboardHeight;

          await _runWithCapturedErrors((errors) async {
            await _pumpLoginScreen(
              tester,
              viewportSize: viewport.size,
              textScale: viewport.textScale,
              keyboardHeight: keyboardHeight,
              theme: TaskFlowTheme.light(),
            );

            _expectNoFlutterErrors(errors);

            // Ordem de foco por teclado no seletor de métodos
            final emailFocusNode = Focus.of(
              tester.element(find.text('Email Task Flow')),
            );
            final adFocusNode = Focus.of(
              tester.element(find.text('Rede Chesf (AD)')),
            );
            expect(emailFocusNode, isNot(same(adFocusNode)));

            emailFocusNode.requestFocus();
            await tester.pump();
            expect(emailFocusNode.hasPrimaryFocus, isTrue);

            emailFocusNode.nextFocus();
            await tester.pump();
            expect(adFocusNode.hasPrimaryFocus, isTrue);

            // Foco no campo de email sem inserir credenciais
            final emailField = find.byType(TextFormField).first;
            await tester.ensureVisible(emailField);
            await tester.pumpAndSettle();
            await tester.tap(emailField);
            await tester.pumpAndSettle();

            final emailEditable = tester.widget<EditableText>(
              find.descendant(
                of: emailField,
                matching: find.byType(EditableText),
              ),
            );
            expect(emailEditable.focusNode.hasFocus, isTrue);

            // Foco no campo de senha e alternância de visibilidade
            final passwordField = find.byType(TextFormField).last;
            await tester.ensureVisible(passwordField);
            await tester.pumpAndSettle();
            await tester.tap(passwordField);
            await tester.pumpAndSettle();

            final passwordEditable = tester.widget<EditableText>(
              find.descendant(
                of: passwordField,
                matching: find.byType(EditableText),
              ),
            );
            expect(passwordEditable.focusNode.hasFocus, isTrue);

            final visibilityToggle = find.byTooltip('Mostrar senha');
            expect(visibilityToggle, findsOneWidget);
            await tester.ensureVisible(visibilityToggle);
            await tester.pumpAndSettle();
            await tester.tap(visibilityToggle);
            await tester.pumpAndSettle();
            expect(find.byTooltip('Ocultar senha'), findsOneWidget);

            // Métodos principais alcançáveis acima do teclado sem acionar login
            final submitButton = find.ancestor(
              of: find.text('ENTRAR'),
              matching: find.byType(ElevatedButton),
            );
            await tester.ensureVisible(submitButton);
            await tester.pumpAndSettle();
            expect(
              tester.getRect(submitButton).bottom,
              lessThanOrEqualTo(visibleHeight + 1.0),
            );
            expect(submitButton.hitTestable(), findsOneWidget);

            final microsoftButton = find.ancestor(
              of: find.text('Entrar com Microsoft (Entra ID)'),
              matching: find.byType(OutlinedButton),
            );
            await tester.ensureVisible(microsoftButton);
            await tester.pumpAndSettle();
            expect(
              tester.getRect(microsoftButton).bottom,
              lessThanOrEqualTo(visibleHeight + 1.0),
            );
            expect(microsoftButton.hitTestable(), findsOneWidget);

            _expectNoFlutterErrors(errors);
          });
        },
      );
    }
  });

  group('Fumaça desktop — Preservação dos temas Escuro e AXIA', () {
    for (final entry in <String, ThemeData Function()>{
      'Escuro': TaskFlowTheme.dark,
      'AXIA': TaskFlowTheme.axia,
    }.entries) {
      testWidgets(
        'preserva árvore, estilo, foco e ações anteriores no tema ${entry.key} em ${_desktopSmokeViewport.name}',
        (tester) async {
          final themeData = entry.value();
          if (entry.key == 'AXIA') {
            // AXIA usa Brightness.light e deve ser distinguido do Claro via TFDS
            expect(themeData.brightness, Brightness.light);
          }

          await _runWithCapturedErrors((errors) async {
            await _pumpLoginScreen(
              tester,
              viewportSize: _desktopSmokeViewport.size,
              textScale: _desktopSmokeViewport.textScale,
              theme: themeData,
            );

            _expectNoNonOverflowErrors(errors);

            // Rótulos e controles presentes
            expect(find.text('Task Flow'), findsOneWidget);
            expect(find.text('Email Task Flow'), findsOneWidget);
            expect(find.text('Rede Chesf (AD)'), findsOneWidget);
            expect(find.text('Email'), findsOneWidget);
            expect(find.text('Senha'), findsOneWidget);
            expect(find.text('ENTRAR'), findsOneWidget);
            expect(
              find.text('Entrar com Microsoft (Entra ID)'),
              findsOneWidget,
            );

            // Aprimoramentos exclusivos do Claro NÃO ativados em Escuro/AXIA
            expect(_optionInkWell('Email Task Flow'), findsNothing);
            expect(_optionInkWell('Rede Chesf (AD)'), findsNothing);
            expect(
              find.ancestor(
                of: find.text('Entrar com Microsoft (Entra ID)'),
                matching: find.byType(Flexible),
              ),
              findsNothing,
            );
            expect(find.byTooltip('Mostrar senha'), findsNothing);

            // Árvore e estilo anteriores preservados
            final scrollView = tester.widget<SingleChildScrollView>(
              find.byType(SingleChildScrollView),
            );
            expect(scrollView.padding, const EdgeInsets.all(24.0));

            final submitButton = tester.widget<ElevatedButton>(
              find.ancestor(
                of: find.text('ENTRAR'),
                matching: find.byType(ElevatedButton),
              ),
            );
            expect(
              submitButton.style?.padding?.resolve(const <WidgetState>{}),
              const EdgeInsets.symmetric(vertical: 20),
            );

            final microsoftButton = tester.widget<OutlinedButton>(
              find.ancestor(
                of: find.text('Entrar com Microsoft (Entra ID)'),
                matching: find.byType(OutlinedButton),
              ),
            );
            expect(
              microsoftButton.style?.padding?.resolve(const <WidgetState>{}),
              const EdgeInsets.symmetric(vertical: 18),
            );

            // Interação de foco anterior preservada (sem Focus próprio nas opções legadas)
            expect(
              Focus.maybeOf(tester.element(find.text('Email Task Flow'))),
              isNull,
            );
            expect(
              Focus.maybeOf(tester.element(find.text('Rede Chesf (AD)'))),
              isNull,
            );

            // Ações de alternância de método compartilhadas via GestureDetector legado
            final adGesture = find
                .ancestor(
                  of: find.text('Rede Chesf (AD)'),
                  matching: find.byType(GestureDetector),
                )
                .first;
            expect(adGesture, findsOneWidget);
            await tester.tap(adGesture);
            await tester.pumpAndSettle();

            _expectNoNonOverflowErrors(errors);
            expect(find.text('Usuário de Rede (AD)'), findsOneWidget);
            expect(find.text('ENTRAR COM REDE CHESF'), findsOneWidget);

            final emailGesture = find
                .ancestor(
                  of: find.text('Email Task Flow'),
                  matching: find.byType(GestureDetector),
                )
                .first;
            expect(emailGesture, findsOneWidget);
            await tester.tap(emailGesture);
            await tester.pumpAndSettle();

            _expectNoNonOverflowErrors(errors);
            expect(find.text('Email'), findsOneWidget);
            expect(find.text('ENTRAR'), findsOneWidget);
          });
        },
      );
    }
  });
}
