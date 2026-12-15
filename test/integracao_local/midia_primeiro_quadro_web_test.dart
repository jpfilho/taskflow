@TestOn('browser')
library;

import 'dart:convert';
import 'dart:ui' as ui;
import 'dart:ui_web' as ui_web;

import 'package:flutter/foundation.dart' show debugPrintSynchronously;
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:photo_view/photo_view.dart';
import 'package:task2026/design_system/taskflow_design_system.dart';
import 'package:task2026/features/media_albums/data/models/media_image.dart';
import 'package:task2026/features/media_albums/presentation/pages/detail_page.dart';
import 'package:task2026/features/media_albums/presentation/widgets/album_group_list.dart';
import 'package:task2026/features/media_albums/presentation/widgets/media_card.dart';
import 'package:task2026/features/media_albums/presentation/widgets/media_grid.dart';
import 'package:task2026/widgets/task_cards_view.dart';

const _host = String.fromEnvironment('TASKFLOW_MEDIA_FIXTURE');
const _frameKey = ValueKey('midia-fixture-frame');
const _capturar = bool.fromEnvironment('TASKFLOW_CAPTURAS_MIDIA');

Finder _key(String value) => find.byKey(ValueKey(value));

ThemeData _theme() {
  final theme = TaskFlowTheme.light();
  return _capturar
      ? theme.copyWith(textTheme: theme.textTheme.apply(fontFamily: 'Roboto'))
      : theme;
}

Future<void> _esperar(
  WidgetTester tester,
  Future<bool> Function() condicao, {
  required String motivo,
}) async {
  for (var passo = 0; passo < 80; passo++) {
    await tester.pump(const Duration(milliseconds: 50));
    if (await condicao()) return;
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 60)),
    );
  }
  debugPrint(motivo);
  debugPrint(
    'Rótulos visíveis: ${tester.widgetList<Text>(find.byType(Text)).map((text) => text.data).whereType<String>().join(' | ')}',
  );
  for (final raw in find.byType(RawImage).evaluate()) {
    final widget = raw.widget as RawImage;
    final render = raw.findRenderObject();
    debugPrint(
      'Quadro: ${widget.image} / ${render is RenderBox ? render.size : render}',
    );
  }
  await _registrarCaptura(tester, 'diagnostico-midia');
  debugPrint('Exceção: ${tester.takeException()}');
  fail(motivo);
}

Future<bool> _quadroTemCor(
  WidgetTester tester,
  Offset ponto, {
  required int r,
  required int g,
  required int b,
}) async {
  final boundary = tester.renderObject<RenderRepaintBoundary>(
    find.byKey(_frameKey),
  );
  final corresponde = await tester.runAsync(() async {
    final imagem = await boundary.toImage();
    try {
      final pixels = (await imagem.toByteData(
        format: ui.ImageByteFormat.rawRgba,
      ))!;
      final index = (ponto.dy.round() * imagem.width + ponto.dx.round()) * 4;
      return (pixels.getUint8(index) - r).abs() <= 4 &&
          (pixels.getUint8(index + 1) - g).abs() <= 4 &&
          (pixels.getUint8(index + 2) - b).abs() <= 4;
    } finally {
      imagem.dispose();
    }
  });
  return corresponde ?? false;
}

Future<void> _registrarCaptura(WidgetTester tester, String nome) async {
  if (!_capturar) return;
  final boundary = tester.renderObject<RenderRepaintBoundary>(
    find.byKey(_frameKey),
  );
  await tester.runAsync(() async {
    final imagem = await boundary.toImage();
    try {
      final bytes = (await imagem.toByteData(format: ui.ImageByteFormat.png))!;
      debugPrintSynchronously(
        'EVIDENCIA ${nome} ${base64Encode(bytes.buffer.asUint8List())}',
      );
    } finally {
      imagem.dispose();
    }
  });
}

void main() {
  ui_web.TestEnvironment? ambienteAnterior;
  setUpAll(() async {
    final fixture = Uri.parse(_host);
    expect(fixture.scheme, 'http');
    expect(fixture.host, '127.0.0.1');
    expect(fixture.hasPort, isTrue);
    if (_capturar) {
      final roboto = await http.readBytes(
        Uri.parse('$_host/Roboto-Regular.ttf'),
      );
      final icons = await http.readBytes(
        Uri.parse('$_host/MaterialIcons-Regular.otf'),
      );
      for (final (name, bytes) in [
        ('Roboto', roboto),
        ('MaterialIcons', icons),
      ]) {
        final loader = FontLoader(name)
          ..addFont(Future.value(ByteData.sublistView(bytes)));
        await loader.load();
      }
      final ambiente = ui_web.TestEnvironment.instance;
      ambienteAnterior = ambiente;
      ui_web.TestEnvironment.setUp(ui_web.TestEnvironment(
        ignorePlatformMessages: ambiente.ignorePlatformMessages,
        disableFontFallbacks: ambiente.disableFontFallbacks,
        keepSemanticsDisabledOnUpdate: ambiente.keepSemanticsDisabledOnUpdate,
        defaultToTestUrlStrategy: ambiente.defaultToTestUrlStrategy,
      ));
    }
  });
  tearDownAll(() {
    final ambiente = ambienteAnterior;
    if (ambiente != null) ui_web.TestEnvironment.setUp(ambiente);
  });

  testWidgets('Feed volta da foto indisponível para o quadro da foto anterior', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(800, 600);
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        theme: _theme(),
        home: Scaffold(
          backgroundColor: Colors.black,
          body: RepaintBoundary(
            key: _frameKey,
            child: TaskFeedFullscreenImageViewer(
              imagens: ['$_host/a.png', '$_host/b.png', '$_host/c.png'],
              initialIndex: 0,
            ),
          ),
        ),
      ),
    );

    const centro = Offset(400, 300);
    await _esperar(
      tester,
      () => _quadroTemCor(tester, centro, r: 27, g: 103, b: 196),
      motivo: 'A foto 1 precisa ser efetivamente pintada em azul.',
    );
    await tester.tap(_key('feed-viewer-next-overlay-button'));
    await _esperar(
      tester,
      () => _quadroTemCor(tester, centro, r: 31, g: 159, b: 85),
      motivo: 'A foto 2 precisa ser efetivamente pintada em verde.',
    );
    for (var repeticao = 0; repeticao < 2; repeticao++) {
      final pagina = tester
          .widget<PageView>(_key('feed-viewer-pageview'))
          .controller!;
      await tester.tap(_key('feed-viewer-next-overlay-button'));
      await _esperar(
        tester,
        () async =>
            pagina.page == 2 &&
            _key('feed-viewer-error-2').hitTestable().evaluate().isNotEmpty,
        motivo: 'A foto 3 com HTTP 404 precisa mostrar erro visível.',
      );
      if (repeticao == 1)
        await _registrarCaptura(tester, 'feed-foto-3-indisponivel');
      await tester.tap(_key('feed-viewer-prev-overlay-button'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      final verde = await _quadroTemCor(tester, centro, r: 31, g: 159, b: 85);
      final carregando = _key(
        'feed-viewer-loading-1',
      ).hitTestable().evaluate().isNotEmpty;
      debugPrint(
        'Volta ${repeticao + 1}: página=${pagina.page}, quadro verde=$verde, progresso=$carregando',
      );
      expect(
        verde || carregando,
        isTrue,
        reason: 'O retorno deve exibir quadro ou progresso.',
      );
      await _esperar(
        tester,
        () => _quadroTemCor(tester, centro, r: 31, g: 159, b: 85),
        motivo: 'A foto 2 precisa voltar a pintar em verde.',
      );
      if (repeticao == 1)
        await _registrarCaptura(tester, 'feed-foto-2-restaurada');
    }
    expect(tester.takeException(), isNull);
  });

  testWidgets('Álbuns recupera a miniatura original em Pastas e Galeria', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(1440, 900);
    addTearDown(tester.view.reset);
    final foto = MediaImage(
      id: 'fixture-imagem-1',
      title: 'Foto fictícia de teste',
      roomName: 'Sala Fictícia',
      filePath: 'fotos-ficticias/original.png',
      fileUrl: '$_host/original.png',
      annotatedFileUrl: '$_host/a.png?album',
      createdBy: 'fixture',
      createdAt: DateTime(2026, 1, 2),
      updatedAt: DateTime(2026, 1, 2),
    );
    final miniaturaIndisponivel = foto.copyWith(
      annotatedFileUrl: '$_host/lenta-invalida.png?album',
    );
    var pastas = false;
    var trocouModo = false;
    await tester.pumpWidget(
      MaterialApp(
        theme: _theme(),
        builder: (context, child) => RepaintBoundary(key: _frameKey, child: child!),
        home: Scaffold(
          body: StatefulBuilder(
            builder: (context, atualizar) {
              void abrirOriginal(MediaImage imagem) {
                Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (context) => DetailPage(
                      imageId: imagem.id,
                      loadImageOverride: (id) async => imagem,
                    ),
                  ),
                );
              }
              return Column(
                children: [
                  Wrap(
                    children: [
                      TextButton(
                        onPressed: () => atualizar(() => pastas = false),
                        child: const Text('Galeria de teste'),
                      ),
                      TextButton(
                        onPressed: () => atualizar(() {
                          pastas = true;
                          trocouModo = true;
                        }),
                        child: const Text('Pastas de teste'),
                      ),
                    ],
                  ),
                  Expanded(
                    child: pastas
                        ? AlbumGroupList(
                            groupedImages: {
                              'Unidade Fictícia': [miniaturaIndisponivel],
                            },
                            onImageTap: abrirOriginal,
                          )
                        : MediaGrid(
                            images: [
                              trocouModo ? miniaturaIndisponivel : foto,
                            ],
                            onImageTap: abrirOriginal,
                          ),
                  ),
                ],
              );
            },
          ),
        ),
      ),
    );
    final heroDoCartao = find.descendant(
      of: find.byType(MediaCard),
      matching: find.byType(Hero),
    );
    await _esperar(
      tester,
      () => _quadroTemCor(
        tester,
        tester.getCenter(heroDoCartao),
        r: 27,
        g: 103,
        b: 196,
      ),
      motivo: 'A miniatura da galeria precisa ser pintada em azul.',
    );
    expect(find.text('Original sem anotações'), findsNothing);

    await tester.tap(find.text('Pastas de teste'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Unidade Fictícia'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Sala Fictícia'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('Carregando miniatura...'), findsOneWidget);

    Future<bool> originalPintado() async {
      if (find.text('Original sem anotações').evaluate().isEmpty) return false;
      final cartao = tester.getRect(heroDoCartao);
      return _quadroTemCor(
        tester,
        Offset(cartao.center.dx, cartao.top + cartao.height * .40),
        r: 202,
        g: 104,
        b: 42,
      );
    }

    await _esperar(tester, originalPintado,
      motivo: 'Pastas deve pintar o original e informar a versão exibida.',
    );
    await _registrarCaptura(tester, 'pastas-previa-original');

    await tester.tap(find.text('Galeria de teste'));
    await _esperar(tester, originalPintado,
      motivo: 'A Galeria deve pintar o original ao voltar de Pastas.',
    );
    await _registrarCaptura(tester, 'galeria-previa-original');
    await tester.ensureVisible(heroDoCartao);
    final cartao = tester.getRect(heroDoCartao);
    await tester.tapAt(cartao.topLeft + const Offset(30, 30));
    await _esperar(
      tester,
      () async => find.text('A imagem com anotações não carregou.').evaluate().isNotEmpty,
      motivo: 'O detalhe deve identificar a versão que falhou.',
    );
    await _registrarCaptura(tester, 'detalhe-acesso-ao-original');
    await tester.tap(find.text('Ver original'));
    final visualizador = find.byType(PhotoView);
    await _esperar(tester,
      () => _quadroTemCor(tester, tester.getCenter(visualizador), r: 202, g: 104, b: 42),
      motivo: 'O detalhe deve pintar o quadro original após escolher a versão.',
    );
    expect(find.text('A imagem com anotações não carregou.'), findsNothing);
    await _registrarCaptura(tester, 'detalhe-imagem-original');
    await tester.tap(find.byTooltip('Voltar'));
    await _esperar(
      tester,
      () async => find.byType(DetailPage).evaluate().isEmpty && await originalPintado(),
      motivo: 'A imagem original precisa continuar disponível ao voltar do detalhe.',
    );
    if (_capturar) {
      tester.view.physicalSize = const Size(390, 844);
      await _esperar(tester, originalPintado,
        motivo: 'A versão original precisa continuar identificada no celular.',
      );
      await _registrarCaptura(tester, 'galeria-previa-original-celular');
    }
    final erro = tester.takeException();
    if (erro != null) debugPrint('Exceção no percurso de Álbuns: $erro');
    expect(erro, isNull);
  });

  testWidgets('Álbuns distingue falha das versões, foto sem URL e foto recuperada', (tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(390, 844);
    addTearDown(tester.view.reset);
    final data = DateTime(2026, 1, 2);
    final semUrl = MediaImage(
      id: 'foto-transicao-ficticia',
      title: 'Foto de teste',
      filePath: 'fotos-ficticias/original.png',
      createdBy: 'fixture',
      createdAt: data,
      updatedAt: data,
    );
    final comFalha = semUrl.copyWith(
      annotatedFileUrl: '$_host/sem-anotacao.png',
      fileUrl: '$_host/sem-original.png',
    );
    final disponivel = semUrl.copyWith(fileUrl: '$_host/b.png?nova-previa');
    var imagem = comFalha;
    await tester.pumpWidget(MaterialApp(
      theme: _theme(),
      home: Scaffold(
        body: RepaintBoundary(
          key: _frameKey,
          child: StatefulBuilder(
            builder: (context, update) => Column(
              children: [
                TextButton(
                  onPressed: () => update(() => imagem = semUrl),
                  child: const Text('Registro sem URL'),
                ),
                TextButton(
                  onPressed: () => update(() => imagem = disponivel),
                  child: const Text('Registro com foto'),
                ),
                SizedBox(
                  width: 340,
                  height: 320,
                  child: MediaCard(image: imagem, onTap: () {}),
                ),
              ],
            ),
          ),
        ),
      ),
    ));

    await _esperar(tester,
      () async => find.text('Miniatura indisponível').evaluate().isNotEmpty,
      motivo: 'A falha dos dois endereços deve aparecer no cartão.',
    );
    expect(find.text('Original sem anotações'), findsNothing);
    await tester.tap(find.text('Registro sem URL'));
    await tester.pumpAndSettle();
    expect(find.text('Sem imagem para prévia'), findsOneWidget);
    expect(find.text('Miniatura indisponível'), findsNothing);

    await tester.tap(find.text('Registro com foto'));
    final hero = find.descendant(of: find.byType(MediaCard), matching: find.byType(Hero));
    await _esperar(tester,
      () => _quadroTemCor(tester, tester.getCenter(hero), r: 31, g: 159, b: 85),
      motivo: 'A nova foto original deve ser pintada sem manter a mensagem antiga.',
    );
    expect(find.text('Original sem anotações'), findsNothing);
    expect(tester.takeException(), isNull);
  });
}
