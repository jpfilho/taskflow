import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:task2026/design_system/taskflow_design_system.dart';
import 'package:task2026/models/divisao.dart';
import 'package:task2026/models/regional.dart';
import 'package:task2026/models/segmento.dart';
import 'package:task2026/widgets/perfil_usuario_view.dart';

import '../integracao_local/captura_r3.dart';

class _FakePerfilDataSource implements PerfilUsuarioDataSource {
  bool sessaoAtiva = true;
  PerfilUsuarioDados usuarioAtual = const PerfilUsuarioDados(
    id: 'usuario-fixture',
    nome: 'Operador fictício da Unidade de Manutenção Norte',
    email: 'operador@example.invalid',
    regionalIds: ['r1'],
    divisaoIds: ['d1'],
    segmentoIds: ['s1'],
  );

  Future<PerfilUsuarioDados?> Function(String id)? onObterUsuario;
  Future<List<Regional>> Function()? onGetRegionais;
  Future<List<Divisao>> Function()? onGetDivisoes;
  Future<List<Segmento>> Function()? onGetSegmentos;

  Future<void> Function()? onRemoverPerfil;
  Future<void> Function()? onAtualizarPerfil;
  int leiturasUsuario = 0;
  int remocoes = 0;
  int chamadasRegionais = 0;
  int chamadasDivisoes = 0;
  int chamadasSegmentos = 0;
  final List<List<List<String>>> savePayloads = [];
  final List<PerfilUsuarioDados> usuariosAtualizadosNoCache = [];

  static final List<Regional> regionaisPadrao = [
    Regional(
      id: 'r1',
      regional: 'Regional Norte',
      divisao: 'Manutenção da Unidade Norte',
      empresa: 'Empresa Fictícia',
    ),
    Regional(
      id: 'r2',
      regional: 'Regional Sul',
      divisao: 'Planejamento da Unidade Sul',
      empresa: 'Empresa Fictícia',
    ),
  ];

  static final List<Divisao> divisoesPadrao = [
    Divisao(
      id: 'd1',
      divisao: 'Manutenção da Unidade Norte',
      regionalIds: const ['r1'],
      regionais: const ['Regional Norte'],
      segmentoIds: const ['s1'],
      segmentos: const ['Proteção e supervisão de equipamentos'],
    ),
    Divisao(
      id: 'd2',
      divisao: 'Planejamento da Unidade Sul',
      regionalIds: const ['r2'],
      regionais: const ['Regional Sul'],
      segmentoIds: const ['s2'],
      segmentos: const ['Planejamento e controle'],
    ),
  ];

  static final List<Segmento> segmentosPadrao = [
    Segmento(
      id: 's1',
      segmento: 'Proteção e supervisão de equipamentos',
    ),
    Segmento(
      id: 's2',
      segmento: 'Planejamento e controle',
    ),
  ];

  @override
  PerfilUsuarioDados? get currentUser => sessaoAtiva ? usuarioAtual : null;

  @override
  Future<PerfilUsuarioDados?> obterUsuarioPorId(String id) async {
    leiturasUsuario++;
    if (onObterUsuario != null) {
      return onObterUsuario!(id);
    }
    return usuarioAtual;
  }

  @override
  Future<List<Regional>> getAllRegionais() async {
    chamadasRegionais++;
    if (onGetRegionais != null) {
      return onGetRegionais!();
    }
    return regionaisPadrao;
  }

  @override
  Future<List<Divisao>> getAllDivisoes() async {
    chamadasDivisoes++;
    if (onGetDivisoes != null) {
      return onGetDivisoes!();
    }
    return divisoesPadrao;
  }

  @override
  Future<List<Segmento>> getAllSegmentos() async {
    chamadasSegmentos++;
    if (onGetSegmentos != null) {
      return onGetSegmentos!();
    }
    return segmentosPadrao;
  }

  @override
  Future<void> removerPerfilCompleto(String id) async {
    remocoes++;
    await onRemoverPerfil?.call();
  }

  @override
  Future<void> atualizarPerfil({
    required String usuarioId,
    required List<String> regionalIds,
    required List<String> divisaoIds,
    required List<String> segmentoIds,
  }) async {
    savePayloads.add([
      List<String>.from(regionalIds),
      List<String>.from(divisaoIds),
      List<String>.from(segmentoIds),
    ]);
    await onAtualizarPerfil?.call();
    usuarioAtual = PerfilUsuarioDados(
      id: usuarioAtual.id,
      nome: usuarioAtual.nome,
      email: usuarioAtual.email,
      regionalIds: List<String>.from(regionalIds),
      divisaoIds: List<String>.from(divisaoIds),
      segmentoIds: List<String>.from(segmentoIds),
    );
  }

  @override
  Future<void> atualizarUsuarioAtual(PerfilUsuarioDados usuario) async {
    usuariosAtualizadosNoCache.add(usuario);
  }
}

class _PerfilRouteHarness {
  bool voltou = false;
  bool? resultado;
  int chamadasAtualizacaoTelaChamadora = 0;

  Future<void> abrir(
    WidgetTester tester, {
    required PerfilUsuarioDataSource dataSource,
    required Size size,
    required double textScale,
    ThemeData? theme,
  }) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    var tema = theme ?? TaskFlowTheme.light();
    if (const bool.fromEnvironment('TASKFLOW_CAPTURAS_R3')) {
      tema = tema.copyWith(
        textTheme: tema.textTheme.apply(fontFamily: 'Roboto'),
        primaryTextTheme: tema.primaryTextTheme.apply(fontFamily: 'Roboto'),
        appBarTheme: tema.appBarTheme.copyWith(
          titleTextStyle: tema.appBarTheme.titleTextStyle?.copyWith(fontFamily: 'Roboto'),
        ),
      );
    }

    await tester.pumpWidget(
      MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: tema,
        builder: (context, child) {
          return MediaQuery(
            data: MediaQuery.of(context).copyWith(
              textScaler: TextScaler.linear(textScale),
            ),
            child: child!,
          );
        },
        home: Scaffold(
          body: Builder(
            builder: (context) => Center(
              child: TextButton(
                onPressed: () async {
                  resultado = await Navigator.of(context).push<bool>(
                    MaterialPageRoute(
                      builder: (_) => PerfilUsuarioView(
                        dataSource: dataSource,
                      ),
                    ),
                  );
                  voltou = true;
                  if (resultado == true) {
                    chamadasAtualizacaoTelaChamadora++;
                  }
                },
                child: const Text('Abrir Meu Perfil'),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Abrir Meu Perfil'));
  }
}

Finder _iconeSalvarPerfil() => find.byWidgetPredicate(
  (widget) => widget is IconButton && widget.tooltip == 'Salvar perfil',
);

void main() {
  group('PerfilUsuarioView — Percurso normal e persistência simulada (Tema Claro)', () {
    const viewports = <({String label, Size size, double textScale})>[
      (label: '320x640 / 200%', size: Size(320, 640), textScale: 2.0),
      (label: '390x844 / 160%', size: Size(390, 844), textScale: 1.6),
      (label: '768x1024 / 160%', size: Size(768, 1024), textScale: 1.6),
      (label: '1440x900 / 100%', size: Size(1440, 900), textScale: 1.0),
    ];

    for (final vp in viewports) {
      testWidgets(
        'Carrega perfil completo, preserva layout Claro, salva uma vez e retorna true em ${vp.label}',
        (tester) async {
          final errors = <FlutterErrorDetails>[];
          final originalOnError = FlutterError.onError;
          FlutterError.onError = errors.add;

          final dataSource = _FakePerfilDataSource();
          final harness = _PerfilRouteHarness();

          try {
            await harness.abrir(
              tester,
              dataSource: dataSource,
              size: vp.size,
              textScale: vp.textScale,
            );
            await tester.pumpAndSettle();

            expect(errors, isEmpty, reason: 'Sem overflow em ${vp.label}');
            expect(tester.takeException(), isNull);
            expect(find.text('Meu Perfil'), findsOneWidget);
            expect(
              find.byKey(const Key('claro_perfil_user_card')),
              findsOneWidget,
            );
            expect(
              find.text('Operador fictício da Unidade de Manutenção Norte'),
              findsOneWidget,
            );
            expect(find.text('operador@example.invalid'), findsOneWidget);

            final regional = find.text('Regional Norte');
            await tester.ensureVisible(regional);
            await tester.pumpAndSettle();
            expect(regional.hitTestable(), findsOneWidget);

            final segmento = find.text('Proteção e supervisão de equipamentos');
            await tester.ensureVisible(segmento);
            await tester.pumpAndSettle();
            expect(segmento.hitTestable(), findsOneWidget);

            final salvarAppBar = find.byTooltip('Salvar perfil');
            expect(salvarAppBar.hitTestable(), findsOneWidget);
            expect(tester.widget<IconButton>(_iconeSalvarPerfil()).onPressed, isNull);
            final regionalSul = find.text('Regional Sul');
            await tester.ensureVisible(regionalSul);
            await tester.tap(regionalSul);
            await tester.pumpAndSettle();
            await tester.tap(salvarAppBar.hitTestable());
            await tester.pumpAndSettle();

            expect(errors, isEmpty);
            expect(dataSource.remocoes, 1);
            expect(dataSource.savePayloads.single, [
              ['r1', 'r2'],
              ['d1'],
              ['s1'],
            ]);
            expect(dataSource.usuariosAtualizadosNoCache.length, 1);
            expect(harness.resultado, isTrue);
            expect(harness.voltou, isTrue);
            expect(harness.chamadasAtualizacaoTelaChamadora, 1);
          } finally {
            FlutterError.onError = originalOnError;
          }
        },
      );
    }

    testWidgets(
      'Preserva hierarquia Regional -> Divisão -> Segmento e salva nova combinação',
      (tester) async {
        final dataSource = _FakePerfilDataSource()
          ..usuarioAtual = const PerfilUsuarioDados(
            id: 'usuario-fixture',
            nome: 'Operador fictício da Unidade de Manutenção Norte',
            email: 'operador@example.invalid',
          );
        final harness = _PerfilRouteHarness();

        await harness.abrir(
          tester,
          dataSource: dataSource,
          size: const Size(1440, 900),
          textScale: 1.0,
        );
        await tester.pumpAndSettle();

        expect(
          find.textContaining('Sem perfil configurado'),
          findsOneWidget,
        );

        await tester.tap(find.text('Regional Sul'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Planejamento da Unidade Sul'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Planejamento e controle'));
        await tester.pumpAndSettle();

        await tester.ensureVisible(find.text('Salvar Perfil'));
        await tester.tap(find.text('Salvar Perfil'));
        await tester.pumpAndSettle();

        expect(dataSource.remocoes, 1);
        expect(dataSource.savePayloads.single, [
          ['r2'],
          ['d2'],
          ['s2'],
        ]);
        expect(harness.resultado, isTrue);
        expect(harness.voltou, isTrue);
      },
    );
  });

  group('PerfilUsuarioView — Condições de borda, recuperação e concorrência', () {
    testWidgets(
      'Sem registro de perfil encerra o spinner, mantém erro recuperável sem Salvar e recupera ao tentar novamente',
      (tester) async {
        final errors = <FlutterErrorDetails>[];
        final originalOnError = FlutterError.onError;
        FlutterError.onError = errors.add;

        var retornarNulo = true;
        final dataSource = _FakePerfilDataSource();
        dataSource.onObterUsuario = (_) async {
          if (retornarNulo) return null;
          return dataSource.usuarioAtual;
        };
        final harness = _PerfilRouteHarness();

        try {
          await harness.abrir(
            tester,
            dataSource: dataSource,
            size: const Size(390, 844),
            textScale: 1.6,
          );
          await tester.pump();
          await tester.pump(const Duration(milliseconds: 600));

          expect(find.text('Erro ao carregar perfil do usuário'), findsOneWidget);
          expect(find.byType(CircularProgressIndicator), findsNothing);
          expect(
            find.byKey(const Key('perfil_usuario_error_state')),
            findsOneWidget,
          );
          expect(find.text('Sem nome'), findsNothing);
          expect(find.byTooltip('Salvar perfil'), findsNothing);
          expect(find.text('Salvar Perfil'), findsNothing);

          // Após o encerramento do SnackBar (~7s), o erro recuperável permanece sem spinner
          for (var passo = 0; passo < 14; passo++) {
            await tester.pump(const Duration(milliseconds: 500));
          }
          expect(find.text('Erro ao carregar perfil do usuário'), findsNothing);
          expect(find.byType(CircularProgressIndicator), findsNothing);
          expect(
            find.byKey(const Key('perfil_usuario_error_state')),
            findsOneWidget,
          );
          expect(dataSource.savePayloads, isEmpty);

          final retryFinder = find.byKey(const Key('perfil_usuario_retry_button'));
          expect(retryFinder, findsOneWidget);
          final retryRect = tester.getRect(retryFinder);
          expect(retryRect.height, greaterThanOrEqualTo(48.0));
          expect(retryRect.right, lessThanOrEqualTo(390.5));

          // Nova tentativa bem-sucedida
          retornarNulo = false;
          await tester.tap(retryFinder);
          await tester.pumpAndSettle();

          expect(errors, isEmpty);
          expect(
            find.text('Operador fictício da Unidade de Manutenção Norte'),
            findsOneWidget,
          );
          expect(find.byTooltip('Salvar perfil'), findsOneWidget);

          final regionalSul = find.text('Regional Sul');
          await tester.ensureVisible(regionalSul);
          await tester.tap(regionalSul);
          await tester.pumpAndSettle();
          await tester.tap(find.byTooltip('Salvar perfil'));
          await tester.pumpAndSettle();

          expect(dataSource.remocoes, 1);
          expect(dataSource.savePayloads.single, [
            ['r1', 'r2'],
            ['d1'],
            ['s1'],
          ]);
          expect(harness.resultado, isTrue);
          expect(harness.voltou, isTrue);
        } finally {
          FlutterError.onError = originalOnError;
        }
      },
    );

    for (final vp in const [
      (label: '320x640 / 200%', size: Size(320, 640), scale: 2.0),
      (label: '390x844 / 160%', size: Size(390, 844), scale: 1.6),
    ]) {
      testWidgets(
        'Catálogo indisponível não exibe Sem nome nem habilita Salvar e recupera após nova tentativa em ${vp.label}',
        (tester) async {
          final errors = <FlutterErrorDetails>[];
          final originalOnError = FlutterError.onError;
          FlutterError.onError = errors.add;

          var catalogoIndisponivel = true;
          final dataSource = _FakePerfilDataSource();
          dataSource.onGetRegionais = () async {
            if (catalogoIndisponivel) {
              throw StateError('Catálogo fictício indisponível');
            }
            return _FakePerfilDataSource.regionaisPadrao;
          };
          final harness = _PerfilRouteHarness();

          try {
            await harness.abrir(
              tester,
              dataSource: dataSource,
              size: vp.size,
              textScale: vp.scale,
            );
            await tester.pumpAndSettle();

            expect(errors, isEmpty);
            expect(tester.takeException(), isNull);
            expect(find.text('Sem nome'), findsNothing);
            expect(find.byType(CircularProgressIndicator), findsNothing);
            expect(find.byTooltip('Salvar perfil'), findsNothing);
            expect(find.text('Salvar Perfil'), findsNothing);
            expect(
              find.byKey(const Key('perfil_usuario_error_state')),
              findsOneWidget,
            );
            expect(
              find.text('Não foi possível carregar as opções do perfil'),
              findsOneWidget,
            );

            final retryFinder =
                find.byKey(const Key('perfil_usuario_retry_button'));
            expect(retryFinder, findsOneWidget);
            final retryRect = tester.getRect(retryFinder);
            expect(retryRect.height, greaterThanOrEqualTo(48.0));
            expect(retryRect.right, lessThanOrEqualTo(vp.size.width + 0.5));
            expect(dataSource.savePayloads, isEmpty);

            // Recupera ao tentar novamente
            catalogoIndisponivel = false;
            await tester.ensureVisible(retryFinder);
            await tester.tap(retryFinder);
            await tester.pumpAndSettle();

            expect(errors, isEmpty);
            expect(
              find.byKey(const Key('claro_perfil_user_card')),
              findsOneWidget,
            );
            expect(
              find.text('Operador fictício da Unidade de Manutenção Norte'),
              findsOneWidget,
            );
            expect(find.byTooltip('Salvar perfil'), findsOneWidget);
          } finally {
            FlutterError.onError = originalOnError;
          }
        },
      );
    }

    testWidgets(
      'Sair enquanto a consulta está pendente ignora resultado tardio sem setState após dispose',
      (tester) async {
        final errors = <FlutterErrorDetails>[];
        final originalOnError = FlutterError.onError;
        FlutterError.onError = errors.add;

        final pendente = Completer<PerfilUsuarioDados?>();
        final dataSource = _FakePerfilDataSource()
          ..onObterUsuario = (_) => pendente.future;
        final harness = _PerfilRouteHarness();

        try {
          await harness.abrir(
            tester,
            dataSource: dataSource,
            size: const Size(390, 844),
            textScale: 1.6,
          );
          await tester.pump();
          await tester.pump(const Duration(milliseconds: 400));

          expect(find.byType(CircularProgressIndicator), findsOneWidget);
          expect(find.byTooltip('Salvar perfil'), findsNothing);

          final voltar = find.byType(BackButton).hitTestable();
          expect(voltar, findsOneWidget);
          await tester.tap(voltar);
          await tester.pumpAndSettle();

          expect(harness.voltou, isTrue);
          expect(find.byType(PerfilUsuarioView), findsNothing);

          pendente.complete(dataSource.usuarioAtual);
          await tester.pumpAndSettle();

          expect(errors, isEmpty);
          expect(tester.takeException(), isNull);
          expect(dataSource.chamadasRegionais, 0);
          expect(dataSource.savePayloads, isEmpty);
        } finally {
          FlutterError.onError = originalOnError;
        }
      },
    );

    testWidgets(
      'Protege contra resultados concorrentes e tardios em novas tentativas sobrepostas',
      (tester) async {
        final errors = <FlutterErrorDetails>[];
        final originalOnError = FlutterError.onError;
        FlutterError.onError = errors.add;

        var tentativa = 0;
        final tentativaLenta = Completer<PerfilUsuarioDados?>();
        final tentativaRecente = Completer<PerfilUsuarioDados?>();
        final dataSource = _FakePerfilDataSource();
        dataSource.onObterUsuario = (_) {
          tentativa++;
          if (tentativa == 1) {
            return Future<PerfilUsuarioDados?>.value(null);
          }
          if (tentativa == 2) {
            return tentativaLenta.future;
          }
          return tentativaRecente.future;
        };
        final harness = _PerfilRouteHarness();

        try {
          await harness.abrir(
            tester,
            dataSource: dataSource,
            size: const Size(390, 844),
            textScale: 1.6,
          );
          await tester.pumpAndSettle();

          final retryFinder = find.byKey(const Key('perfil_usuario_retry_button'));
          expect(retryFinder, findsOneWidget);

          // Dispara duas tentativas sobrepostas antes do rebuild
          final button = tester.widget<ElevatedButton>(retryFinder);
          button.onPressed!.call();
          button.onPressed!.call();
          await tester.pump();

          expect(tentativa, 3);

          // A tentativa mais recente (3) conclui primeiro com dados atualizados
          tentativaRecente.complete(
            const PerfilUsuarioDados(
              id: 'usuario-fixture',
              nome: 'Operador Atualizado Concorrência',
              email: 'atualizado@example.invalid',
              regionalIds: ['r2'],
              divisaoIds: ['d2'],
              segmentoIds: ['s2'],
            ),
          );
          await tester.pumpAndSettle();

          expect(find.text('Operador Atualizado Concorrência'), findsOneWidget);

          // A tentativa antiga (2) chega tarde com dados obsoletos e deve ser ignorada
          tentativaLenta.complete(
            const PerfilUsuarioDados(
              id: 'usuario-fixture',
              nome: 'Operador Obsoleto Tardio',
              email: 'obsoleto@example.invalid',
              regionalIds: ['r1'],
              divisaoIds: ['d1'],
              segmentoIds: ['s1'],
            ),
          );
          await tester.pumpAndSettle();

          expect(errors, isEmpty);
          expect(find.text('Operador Atualizado Concorrência'), findsOneWidget);
          expect(find.text('Operador Obsoleto Tardio'), findsNothing);
        } finally {
          FlutterError.onError = originalOnError;
        }
      },
    );

    testWidgets(
      'Abrir sem sessão encaminha com segurança no ciclo da rota sem erro em initState',
      (tester) async {
        final errors = <FlutterErrorDetails>[];
        final originalOnError = FlutterError.onError;
        FlutterError.onError = errors.add;

        final dataSource = _FakePerfilDataSource()..sessaoAtiva = false;
        final harness = _PerfilRouteHarness();

        try {
          await harness.abrir(
            tester,
            dataSource: dataSource,
            size: const Size(390, 844),
            textScale: 1.6,
          );
          await tester.pump();
          await tester.pump(const Duration(milliseconds: 450));

          expect(errors, isEmpty);
          expect(tester.takeException(), isNull);
          expect(harness.voltou, isTrue);
          expect(harness.resultado, isNull);
          expect(find.byType(PerfilUsuarioView), findsNothing);
          expect(find.text('Usuário não autenticado'), findsOneWidget);
          expect(dataSource.savePayloads, isEmpty);
        } finally {
          FlutterError.onError = originalOnError;
        }
      },
    );

    testWidgets(
      'Sem sessão na rota raiz exibe estado explícito de sessão encerrada sem spinner e sem Salvar',
      (tester) async {
        final errors = <FlutterErrorDetails>[];
        final originalOnError = FlutterError.onError;
        FlutterError.onError = errors.add;

        tester.view.physicalSize = const Size(390, 844);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        final dataSource = _FakePerfilDataSource()..sessaoAtiva = false;

        try {
          await tester.pumpWidget(
            MaterialApp(
              theme: TaskFlowTheme.light(),
              builder: (context, child) {
                return MediaQuery(
                  data: MediaQuery.of(context).copyWith(
                    textScaler: const TextScaler.linear(1.6),
                  ),
                  child: child!,
                );
              },
              home: PerfilUsuarioView(dataSource: dataSource),
            ),
          );
          await tester.pumpAndSettle();

          expect(errors, isEmpty);
          expect(tester.takeException(), isNull);
          expect(
            find.byKey(const Key('perfil_usuario_unauthenticated_state')),
            findsOneWidget,
          );
          expect(find.text('Sessão encerrada'), findsOneWidget);
          expect(find.byType(CircularProgressIndicator), findsNothing);
          expect(find.byTooltip('Salvar perfil'), findsNothing);
          expect(find.text('Salvar Perfil'), findsNothing);
          expect(dataSource.savePayloads, isEmpty);
        } finally {
          FlutterError.onError = originalOnError;
        }
      },
    );
  });

  group('Meu Perfil — Confirmação da gravação R21', () {
    Future<void> marcar(WidgetTester tester, String nome) async {
      final alvo = find.text(nome);
      await tester.ensureVisible(alvo);
      await tester.tap(alvo);
      await tester.pumpAndSettle();
    }

    testWidgets('evita gravar quando a seleção não mudou e ao desfazer a alteração', (tester) async {
      final fonte = _FakePerfilDataSource();
      final rota = _PerfilRouteHarness();
      await rota.abrir(tester, dataSource: fonte, size: const Size(1440, 900), textScale: 1);
      await tester.pumpAndSettle();

      final salvar = find.byTooltip('Salvar perfil');
      expect(tester.widget<IconButton>(_iconeSalvarPerfil()).onPressed, isNull);
      await marcar(tester, 'Regional Sul');
      expect(tester.widget<IconButton>(_iconeSalvarPerfil()).onPressed, isNotNull);
      await marcar(tester, 'Regional Sul');
      expect(tester.widget<IconButton>(_iconeSalvarPerfil()).onPressed, isNull);
      await tester.tap(salvar);
      await tester.pumpAndSettle();

      expect(fonte.remocoes, 0);
      expect(fonte.savePayloads, isEmpty);
      expect(rota.voltou, isFalse);
    });

    testWidgets('trava saída, edição e segundo clique enquanto grava a seleção original', (tester) async {
      final pendente = Completer<void>();
      final fonte = _FakePerfilDataSource()..onRemoverPerfil = () => pendente.future;
      final rota = _PerfilRouteHarness();
      await prepararCapturaR3(tester, mesmoSemCaptura: true);
      await rota.abrir(tester, dataSource: fonte, size: const Size(1440, 900), textScale: 1);
      await tester.pumpAndSettle();
      await marcar(tester, 'Regional Sul');
      await capturarR3(tester, 'meu-perfil-alteracoes-pendentes', pasta: 'r21');
      final acao = tester.widget<IconButton>(_iconeSalvarPerfil()).onPressed!;
      acao();
      acao();
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.text('Salvando alterações do perfil'), findsOneWidget);

      final navigator = tester.state<NavigatorState>(find.byType(Navigator).first);
      await navigator.maybePop();
      await tester.tap(find.text('Regional Norte'), warnIfMissed: false);
      await tester.pump(const Duration(milliseconds: 100));
      expect(rota.voltou, isFalse);
      expect(fonte.remocoes, 1);
      expect(fonte.savePayloads, isEmpty);
      await capturarR3(tester, 'meu-perfil-salvando', pasta: 'r21');

      pendente.complete();
      await tester.pumpAndSettle();
      expect(fonte.savePayloads.single, [['r1', 'r2'], ['d1'], ['s1']]);
      expect(fonte.leiturasUsuario, 2);
      expect(fonte.chamadasRegionais, 1);
      expect(rota.resultado, isTrue);
    });

    testWidgets('sem confirmação, a recuperação só consulta e atualiza o cache', (tester) async {
      final fonte = _FakePerfilDataSource();
      final rota = _PerfilRouteHarness();
      var confirmar = false;
      fonte.onObterUsuario = (_) async =>
          fonte.savePayloads.isEmpty || confirmar ? fonte.usuarioAtual : null;
      await prepararCapturaR3(tester, mesmoSemCaptura: true);
      await rota.abrir(tester, dataSource: fonte, size: const Size(390, 844), textScale: 1.6);
      await tester.pumpAndSettle();
      await marcar(tester, 'Regional Sul');
      await tester.tap(find.byTooltip('Salvar perfil'));
      await tester.pumpAndSettle();

      expect(rota.voltou, isFalse);
      expect(find.text('Confirmação do perfil pendente'), findsOneWidget);
      expect(find.textContaining('Perfil salvo'), findsNothing);
      expect(fonte.usuariosAtualizadosNoCache, isEmpty);
      final mensagem = find.text('Confirmação do perfil pendente');
      await Scrollable.ensureVisible(tester.element(mensagem), alignment: 0.22);
      await tester.pumpAndSettle();
      await capturarR3(tester, 'meu-perfil-confirmacao-pendente', pasta: 'r21');

      confirmar = true;
      final sincronizar = find.widgetWithText(TextButton, 'Tentar sincronizar perfil');
      await tester.ensureVisible(sincronizar);
      await tester.tap(sincronizar);
      await tester.pumpAndSettle();
      expect(fonte.remocoes, 1);
      expect(fonte.savePayloads, hasLength(1));
      expect(fonte.usuariosAtualizadosNoCache, hasLength(1));
      expect(fonte.leiturasUsuario, 3);
      expect(rota.resultado, isTrue);
    });

    testWidgets('falha de gravação mantém o rascunho e permite tentar salvar novamente', (tester) async {
      var falhar = true;
      final fonte = _FakePerfilDataSource()..onAtualizarPerfil = () async {
        if (falhar) throw StateError('Falha fictícia de gravação');
      };
      final rota = _PerfilRouteHarness();
      await rota.abrir(tester, dataSource: fonte, size: const Size(1440, 900), textScale: 1);
      await tester.pumpAndSettle();
      await marcar(tester, 'Regional Sul');
      await tester.tap(find.byTooltip('Salvar perfil'));
      await tester.pumpAndSettle();

      expect(find.text('Atualização do perfil incompleta'), findsOneWidget);
      expect(find.textContaining('Perfil salvo'), findsNothing);
      expect(fonte.usuariosAtualizadosNoCache, isEmpty);
      expect(rota.voltou, isFalse);
      falhar = false;
      await tester.tap(find.byTooltip('Salvar perfil'));
      await tester.pumpAndSettle();
      expect(fonte.savePayloads, [
        [['r1', 'r2'], ['d1'], ['s1']],
        [['r1', 'r2'], ['d1'], ['s1']],
      ]);
      expect(rota.resultado, isTrue);
    });
  });

}
