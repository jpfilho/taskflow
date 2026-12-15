// ignore_for_file: avoid_relative_lib_imports

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../lib/design_system/taskflow_design_system.dart';
import '../../lib/features/apoios_operacionais/presentation/widgets/task_apoio_mensagens_dialog.dart';
import '../../lib/features/notificacoes/data/notificacoes_gateway_service.dart';
import '../../lib/features/notificacoes/domain/models/notificacao_interna.dart';

class _ClaroViewportProfile {
  final String label;
  final Size size;
  final double textScale;

  const _ClaroViewportProfile({
    required this.label,
    required this.size,
    required this.textScale,
  });

  bool get expectsScopeInScrollableWithoutKeyboard =>
      size.height < 560 || (size.width < 420 && textScale >= 1.8);
}

const List<_ClaroViewportProfile> _claroProfiles = <_ClaroViewportProfile>[
  _ClaroViewportProfile(
    label: '320x640 / 200%',
    size: Size(320, 640),
    textScale: 2.0,
  ),
  _ClaroViewportProfile(
    label: '390x844 / 160%',
    size: Size(390, 844),
    textScale: 1.6,
  ),
  _ClaroViewportProfile(
    label: '768x900 / 160%',
    size: Size(768, 900),
    textScale: 1.6,
  ),
  _ClaroViewportProfile(
    label: '1440x900 / 100%',
    size: Size(1440, 900),
    textScale: 1.0,
  ),
];

const String _solicitacaoId = 'sol-claro-001';
const String _tituloSolicitacao = 'Apoio operacional para inspeção de campo';
const String _usuarioAtualId = 'usr-operacao-01';
const String _usuarioAtualNome = 'Equipe Operação';
const String _escopoTexto =
    'Conversa restrita às unidades envolvidas. Decisões formais devem ser registradas pelos botões de ação.';
const double _fakeKeyboardInset = 240.0;

class _EnvioCall {
  final String solicitacaoId;
  final String mensagem;

  const _EnvioCall({
    required this.solicitacaoId,
    required this.mensagem,
  });
}

class _FakeNotificacoesGateway implements NotificacoesGatewayService {
  final Future<List<ApoioMensagemOperacional>> Function(String solicitacaoId)
      _onListarMensagens;
  final Future<ApoioMensagemOperacional> Function(
    String solicitacaoId,
    String mensagem,
  ) _onEnviarMensagem;

  final List<String> listarCalls = <String>[];
  final List<_EnvioCall> enviarCalls = <_EnvioCall>[];

  _FakeNotificacoesGateway({
    required Future<List<ApoioMensagemOperacional>> Function(
      String solicitacaoId,
    ) onListarMensagens,
    Future<ApoioMensagemOperacional> Function(
      String solicitacaoId,
      String mensagem,
    )? onEnviarMensagem,
  })  : _onListarMensagens = onListarMensagens,
        _onEnviarMensagem = onEnviarMensagem ??
            ((solicitacaoId, mensagem) async => throw UnimplementedError(
                  'enviarMensagemSolicitacao não esperado neste ensaio',
                ));

  @override
  dynamic noSuchMethod(Invocation invocation) {
    if (invocation.isMethod) {
      if (invocation.memberName == #listarMensagensSolicitacao) {
        final solicitacaoId = invocation.positionalArguments[0] as String;
        listarCalls.add(solicitacaoId);
        return _onListarMensagens(solicitacaoId);
      }
      if (invocation.memberName == #enviarMensagemSolicitacao) {
        final solicitacaoId = invocation.positionalArguments[0] as String;
        final mensagem = invocation.positionalArguments[1] as String;
        enviarCalls.add(
          _EnvioCall(solicitacaoId: solicitacaoId, mensagem: mensagem),
        );
        return _onEnviarMensagem(solicitacaoId, mensagem);
      }
    }
    throw UnimplementedError(
      'Método inesperado no gateway de teste: ${invocation.memberName}',
    );
  }
}

void _configureViewport(WidgetTester tester, _ClaroViewportProfile profile) {
  tester.view.devicePixelRatio = 1.0;
  tester.view.physicalSize = profile.size;
  addTearDown(() {
    tester.view.resetPhysicalSize();
    tester.view.resetDevicePixelRatio();
  });
}

Future<ValueNotifier<double>> _pumpAndOpenClaroDialog(
  WidgetTester tester, {
  required _ClaroViewportProfile profile,
  required _FakeNotificacoesGateway gateway,
}) async {
  _configureViewport(tester, profile);

  final keyboardInset = ValueNotifier<double>(0.0);
  addTearDown(keyboardInset.dispose);

  await tester.pumpWidget(
    MaterialApp(
      theme: TaskFlowTheme.light(),
      builder: (context, child) {
        final mq = MediaQuery.of(context);
        return ValueListenableBuilder<double>(
          valueListenable: keyboardInset,
          builder: (context, bottomInset, _) {
            return MediaQuery(
              data: mq.copyWith(
                textScaler: TextScaler.linear(profile.textScale),
                viewInsets: EdgeInsets.only(bottom: bottomInset),
              ),
              child: child!,
            );
          },
        );
      },
      home: Scaffold(
        body: Center(
          child: Builder(
            builder: (context) {
              return ElevatedButton(
                onPressed: () {
                  showDialog<void>(
                    context: context,
                    builder: (_) => TaskApoioMensagensDialog(
                      solicitacaoId: _solicitacaoId,
                      tituloSolicitacao: _tituloSolicitacao,
                      usuarioAtualId: _usuarioAtualId,
                      usuarioAtualNome: _usuarioAtualNome,
                      modoDemonstracao: false,
                      gateway: gateway,
                    ),
                  );
                },
                child: const Text('Abrir conversa'),
              );
            },
          ),
        ),
      ),
    ),
  );

  await tester.tap(find.text('Abrir conversa'));
  await tester.pumpAndSettle();

  expect(tester.takeException(), isNull);
  expect(
    find.byKey(const ValueKey('apoio_mensagens_claro_dialog')),
    findsOneWidget,
  );
  expect(
    find.byKey(const ValueKey('apoio_mensagens_claro_header')),
    findsOneWidget,
  );
  expect(
    find.byKey(const ValueKey('apoio_mensagens_claro_composer')),
    findsOneWidget,
  );

  return keyboardInset;
}

void _expectDialogFitsViewport(
  WidgetTester tester, {
  required _ClaroViewportProfile profile,
  double keyboardInsetBottom = 0.0,
}) {
  final dialogRect = tester.getRect(
    find.byKey(const ValueKey('apoio_mensagens_claro_dialog')),
  );
  final usableHeight = profile.size.height - keyboardInsetBottom;

  expect(dialogRect.left, greaterThanOrEqualTo(0));
  expect(dialogRect.top, greaterThanOrEqualTo(0));
  expect(dialogRect.right, lessThanOrEqualTo(profile.size.width + 0.5));
  expect(dialogRect.bottom, lessThanOrEqualTo(usableHeight + 0.5));

  final composerRect = tester.getRect(
    find.byKey(const ValueKey('apoio_mensagens_claro_composer')),
  );
  expect(composerRect.left, greaterThanOrEqualTo(dialogRect.left - 0.5));
  expect(composerRect.right, lessThanOrEqualTo(dialogRect.right + 0.5));
  expect(composerRect.bottom, lessThanOrEqualTo(usableHeight + 0.5));
}

void _expectScopePlacement({required bool expectedInScrollable}) {
  final scopeFinder = find.byKey(const ValueKey('apoio_mensagens_claro_scope'));
  expect(scopeFinder, findsOneWidget);
  expect(find.text(_escopoTexto), findsOneWidget);

  final scrollableAncestor = find.ancestor(
    of: scopeFinder,
    matching: find.byType(Scrollable),
  );
  expect(
    scrollableAncestor,
    expectedInScrollable ? findsOneWidget : findsNothing,
  );
}

Future<void> _closeDialogAndVerify(WidgetTester tester) async {
  final closeButton = find.byTooltip('Fechar');
  expect(closeButton, findsOneWidget);

  await tester.tap(closeButton);
  await tester.pumpAndSettle();

  expect(tester.takeException(), isNull);
  expect(find.byType(TaskApoioMensagensDialog), findsNothing);
  expect(
    find.byKey(const ValueKey('apoio_mensagens_claro_dialog')),
    findsNothing,
  );
}

void main() {
  group('Ensaio 1 Claro — abrir conversa, exibir mensagens e fechar', () {
    for (final profile in _claroProfiles) {
      testWidgets('abre conversa Claro e fecha em ${profile.label}', (
        tester,
      ) async {
        final gateway = _FakeNotificacoesGateway(
          onListarMensagens: (solicitacaoId) async =>
              <ApoioMensagemOperacional>[
            ApoioMensagemOperacional(
              id: 'msg-1',
              solicitacaoId: solicitacaoId,
              autorUsuarioId: 'usr-solicitante-01',
              autorNome: 'Coordenação Manutenção',
              mensagem: 'Favor confirmar disponibilidade para acesso.',
              createdAt: DateTime(2026, 4, 15, 9, 15),
            ),
            ApoioMensagemOperacional(
              id: 'msg-2',
              solicitacaoId: solicitacaoId,
              autorUsuarioId: _usuarioAtualId,
              autorNome: _usuarioAtualNome,
              mensagem: 'Equipe confirmada para janela da manhã.',
              createdAt: DateTime(2026, 4, 15, 9, 30),
            ),
          ],
        );

        await _pumpAndOpenClaroDialog(
          tester,
          profile: profile,
          gateway: gateway,
        );

        expect(gateway.listarCalls, <String>[_solicitacaoId]);

        final headerContainer = tester.widget<Container>(
          find.byKey(const ValueKey('apoio_mensagens_claro_header')),
        );
        expect(headerContainer.color, TFPrimitiveColors.navy800);
        expect(find.text('Esclarecimentos'), findsOneWidget);
        expect(find.text(_tituloSolicitacao), findsOneWidget);

        _expectScopePlacement(
          expectedInScrollable: profile.expectsScopeInScrollableWithoutKeyboard,
        );

        final listScrollable = find.descendant(
          of: find.byType(ListView),
          matching: find.byType(Scrollable),
        );
        final msg1Finder = find.byKey(
          const ValueKey('apoio_mensagens_claro_msg_msg-1'),
        );
        final msg2Finder = find.byKey(
          const ValueKey('apoio_mensagens_claro_msg_msg-2'),
        );

        await tester.scrollUntilVisible(
          msg1Finder,
          180.0,
          scrollable: listScrollable,
        );
        expect(msg1Finder, findsOneWidget);
        expect(
          find.descendant(
            of: msg1Finder,
            matching: find.text('Favor confirmar disponibilidade para acesso.'),
          ),
          findsOneWidget,
        );
        expect(
          find.descendant(of: msg1Finder, matching: find.text('Você')),
          findsNothing,
        );

        await tester.scrollUntilVisible(
          msg2Finder,
          180.0,
          scrollable: listScrollable,
        );
        expect(msg2Finder, findsOneWidget);
        expect(
          find.descendant(
            of: msg2Finder,
            matching: find.text('Equipe confirmada para janela da manhã.'),
          ),
          findsOneWidget,
        );
        expect(
          find.descendant(of: msg2Finder, matching: find.text('Você')),
          findsOneWidget,
        );

        _expectDialogFitsViewport(tester, profile: profile);
        expect(tester.takeException(), isNull);

        await _closeDialogAndVerify(tester);
      });
    }
  });

  group(
    'Ensaio 2 Claro — teclado falso, digitar, falha conserva rascunho e reenviar uma única vez',
    () {
      for (final profile in _claroProfiles) {
        testWidgets(
          'mantém rascunho na falha e reenvia uma única vez com teclado falso em ${profile.label}',
          (tester) async {
            const rascunho = 'Acesso liberado na portaria principal.';
            var tentativaEnvio = 0;
            final retryCompleter = Completer<ApoioMensagemOperacional>();

            final gateway = _FakeNotificacoesGateway(
              onListarMensagens: (solicitacaoId) async =>
                  <ApoioMensagemOperacional>[
                ApoioMensagemOperacional(
                  id: 'msg-inicial',
                  solicitacaoId: solicitacaoId,
                  autorUsuarioId: 'usr-solicitante-01',
                  autorNome: 'Coordenação Manutenção',
                  mensagem: 'Aguardando confirmação da liberação.',
                  createdAt: DateTime(2026, 4, 15, 10, 0),
                ),
              ],
              onEnviarMensagem: (solicitacaoId, mensagem) async {
                tentativaEnvio += 1;
                if (tentativaEnvio == 1) {
                  throw Exception('Falha de envio');
                }
                return retryCompleter.future;
              },
            );

            final keyboardInset = await _pumpAndOpenClaroDialog(
              tester,
              profile: profile,
              gateway: gateway,
            );

            _expectScopePlacement(
              expectedInScrollable:
                  profile.expectsScopeInScrollableWithoutKeyboard,
            );

            // Ativa teclado falso via MediaQuery.viewInsets.bottom.
            keyboardInset.value = _fakeKeyboardInset;
            await tester.pumpAndSettle();

            expect(tester.takeException(), isNull);
            _expectScopePlacement(expectedInScrollable: true);
            _expectDialogFitsViewport(
              tester,
              profile: profile,
              keyboardInsetBottom: _fakeKeyboardInset,
            );

            final composerFinder = find.byKey(
              const ValueKey('apoio_mensagens_claro_composer'),
            );
            final textFieldFinder = find.descendant(
              of: composerFinder,
              matching: find.byType(TextField),
            );
            final sendButtonFinder = find.descendant(
              of: composerFinder,
              matching: find.byType(IconButton),
            );

            expect(textFieldFinder, findsOneWidget);
            expect(sendButtonFinder, findsOneWidget);
            expect(
              tester.widget<IconButton>(sendButtonFinder).tooltip,
              'Enviar mensagem',
            );

            // Digita o rascunho com teclado falso ativo.
            await tester.enterText(textFieldFinder, rascunho);
            await tester.pump();
            expect(
              tester.widget<TextField>(textFieldFinder).controller?.text,
              rascunho,
            );

            // 1a tentativa falha: exibe SnackBar e conserva o rascunho intacto.
            await tester.tap(sendButtonFinder);
            await tester.pump();
            await tester.pump(const Duration(milliseconds: 300));

            expect(tester.takeException(), isNull);
            expect(gateway.enviarCalls.length, 1);
            expect(gateway.enviarCalls.single.solicitacaoId, _solicitacaoId);
            expect(gateway.enviarCalls.single.mensagem, rascunho);
            expect(
              find.textContaining('Erro ao enviar mensagem:'),
              findsOneWidget,
            );
            expect(
              tester.widget<TextField>(textFieldFinder).controller?.text,
              rascunho,
            );
            expect(
              find.descendant(
                of: find.byType(ListView),
                matching: find.text(rascunho),
              ),
              findsNothing,
            );
            expect(
              tester.widget<IconButton>(sendButtonFinder).onPressed,
              isNotNull,
            );

            // 2a tentativa (reenvio único): trava enquanto envia e ignora toque repetido.
            await tester.tap(sendButtonFinder);
            await tester.pump();

            expect(gateway.enviarCalls.length, 2);
            expect(
              tester.widget<TextField>(textFieldFinder).readOnly,
              isTrue,
            );
            expect(
              tester.widget<IconButton>(sendButtonFinder).onPressed,
              isNull,
            );
            expect(
              find.descendant(
                of: sendButtonFinder,
                matching: find.byType(CircularProgressIndicator),
              ),
              findsOneWidget,
            );

            // Novo toque durante envio em andamento não dispara envio duplicado.
            await tester.tap(sendButtonFinder, warnIfMissed: false);
            await tester.pump();
            expect(gateway.enviarCalls.length, 2);

            retryCompleter.complete(
              ApoioMensagemOperacional(
                id: 'msg-reenviada',
                solicitacaoId: _solicitacaoId,
                autorUsuarioId: _usuarioAtualId,
                autorNome: _usuarioAtualNome,
                mensagem: rascunho,
                createdAt: DateTime(2026, 4, 15, 10, 5),
              ),
            );
            await tester.pumpAndSettle();

            final listScrollable = find.descendant(
              of: find.byType(ListView),
              matching: find.byType(Scrollable),
            );
            final resentCardFinder = find.byKey(
              const ValueKey('apoio_mensagens_claro_msg_msg-reenviada'),
            );
            await tester.scrollUntilVisible(
              resentCardFinder,
              180.0,
              scrollable: listScrollable,
            );

            expect(tester.takeException(), isNull);
            expect(gateway.enviarCalls.length, 2);
            expect(
              tester.widget<TextField>(textFieldFinder).controller?.text,
              isEmpty,
            );
            expect(resentCardFinder, findsOneWidget);
            expect(
              find.descendant(
                of: resentCardFinder,
                matching: find.text(rascunho),
              ),
              findsOneWidget,
            );
            expect(
              find.descendant(of: resentCardFinder, matching: find.text('Você')),
              findsOneWidget,
            );

            // Toque adicional com campo limpo não reenvia.
            await tester.tap(sendButtonFinder);
            await tester.pump();
            expect(gateway.enviarCalls.length, 2);

            _expectDialogFitsViewport(
              tester,
              profile: profile,
              keyboardInsetBottom: _fakeKeyboardInset,
            );

            await _closeDialogAndVerify(tester);
          },
        );
      }
    },
  );

  group('Ensaio 3 Claro — estado vazio e fechar', () {
    for (final profile in _claroProfiles) {
      testWidgets('exibe estado vazio Claro e fecha em ${profile.label}', (
        tester,
      ) async {
        final gateway = _FakeNotificacoesGateway(
          onListarMensagens: (_) async => const <ApoioMensagemOperacional>[],
        );

        await _pumpAndOpenClaroDialog(
          tester,
          profile: profile,
          gateway: gateway,
        );

        expect(gateway.listarCalls, <String>[_solicitacaoId]);
        _expectScopePlacement(
          expectedInScrollable: profile.expectsScopeInScrollableWithoutKeyboard,
        );
        expect(find.byIcon(Icons.forum_outlined), findsOneWidget);
        expect(
          find.text('Nenhuma mensagem registrada ainda.'),
          findsOneWidget,
        );

        _expectDialogFitsViewport(tester, profile: profile);
        expect(tester.takeException(), isNull);

        await _closeDialogAndVerify(tester);
      });
    }
  });

  group('Ensaio 4 Claro — erro de consulta e fechar', () {
    for (final profile in _claroProfiles) {
      testWidgets(
        'exibe erro de consulta Claro sem ação Tentar novamente e fecha em ${profile.label}',
        (tester) async {
          const mensagemErro = 'Falha simulada na consulta de mensagens';
          final gateway = _FakeNotificacoesGateway(
            onListarMensagens: (_) async => throw Exception(mensagemErro),
          );

          await _pumpAndOpenClaroDialog(
            tester,
            profile: profile,
            gateway: gateway,
          );

          expect(gateway.listarCalls, <String>[_solicitacaoId]);
          _expectScopePlacement(
            expectedInScrollable:
                profile.expectsScopeInScrollableWithoutKeyboard,
          );
          expect(find.byIcon(Icons.error_outline), findsOneWidget);
          expect(find.textContaining(mensagemErro), findsOneWidget);

          // Pendência registrada separadamente: o estado de erro de consulta
          // ainda não oferece ação "Tentar novamente" na interface atual.
          expect(find.textContaining('Tentar novamente'), findsNothing);

          _expectDialogFitsViewport(tester, profile: profile);
          expect(tester.takeException(), isNull);

          await _closeDialogAndVerify(tester);
        },
      );
    }
  });
}
