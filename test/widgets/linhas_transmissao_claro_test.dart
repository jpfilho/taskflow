import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:task2026/config/app_menu_config.dart';
import 'package:task2026/design_system/taskflow_design_system.dart';
import 'package:task2026/widgets/linhas_transmissao_view.dart';

class _SyntheticMapTiles extends TileProvider {
  _SyntheticMapTiles();

  static final _tileBytes = base64Decode(
    'iVBORw0KGgoAAAANSUhEUgAAABAAAAAQCAIAAACQkWg2AAAAI0lEQVR4nGN89vYLAymAiSTVDKMaiANMRKqDg1ENxACSNQAAsFwC51v7riEAAAAASUVORK5CYII=',
  );

  @override
  ImageProvider getImage(TileCoordinates coordinates, TileLayer options) =>
      MemoryImage(_tileBytes);
}

class _FakeLinhasRepository {
  final List<String> divisoesRequested = <String>[];
  final List<String> eventosRequested = <String>[];
  final List<String> detalhesRequested = <String>[];
  int arquivosCalls = 0;

  LinhasTransmissaoView buildView() {
    return LinhasTransmissaoView(
      regionaisLoader: () async => const [
        {'id': 'r1', 'nome': 'Regional Norte de Demonstração'},
        {'id': 'r2', 'nome': 'Regional Sul de Demonstração'},
      ],
      divisoesLoader: (regional) async {
        divisoesRequested.add(regional);
        return [
          {
            'id': '$regional-div',
            'nome': regional == 'r1'
                ? 'Divisão Norte de Teste'
                : 'Divisão Sul de Teste',
          },
        ];
      },
      arquivosLoader: (_, _) async {
        arquivosCalls++;
        return const [
          {'id': 'arquivo-ficticio', 'nome': 'Mapa fictício'},
        ];
      },
      featuresLoader: (_) async => const [
        {
          'nome': 'Linha fictícia',
          'is_line': true,
          'coords': [
            {'lat': 1.002, 'lng': -25.003},
            {'lat': 0.998, 'lng': -24.997},
            {'lat': 1.006, 'lng': -24.993},
          ],
        },
        {
          'nome': 'Marco fictício',
          'is_line': false,
          'coords': [
            {'lat': 1.009, 'lng': -24.991},
          ],
        },
      ],
      eventosLoader: (query) async {
        eventosRequested.add(query);
        return const [
          {'id': 'evento-ficticio', 'lat': 1.001, 'lon': -25.0},
        ];
      },
      detalheQueimadaLoader: (id) async {
        detalhesRequested.add(id);
        return const {
          'ok': true,
          'evento': {
            'longitude': -25.0,
            'latitude': 1.001,
            'data_hora': '2026-12-13 09:00',
          },
          'mais_proximo': {
            'nome': 'Marco de demonstração',
            'tipo': 'Sintético',
            'distancia_m': 125,
          },
        };
      },
      tileProvider: _SyntheticMapTiles(),
    );
  }
}

void main() {
  setUpAll(() {
    SharedPreferences.setMockInitialValues({});
  });

  group('LinhasTransmissaoView — Tema Claro responsivo e interativo', () {
    const viewports = <({String name, Size size, double scale})>[
      (name: '320x640/200%', size: Size(320, 640), scale: 2.0),
      (name: '390x844/160%', size: Size(390, 844), scale: 1.6),
      (name: '768x900/160%', size: Size(768, 900), scale: 1.6),
      (name: '1440x900/100%', size: Size(1440, 900), scale: 1.0),
    ];

    for (final viewport in viewports) {
      testWidgets(
        'Exercita regional, atualizar, mapa-base, camadas, arraste e detalhe em ${viewport.name}',
        (tester) async {
          tester.view.devicePixelRatio = 1.0;
          tester.view.physicalSize = viewport.size;
          addTearDown(tester.view.reset);

          final overflows = <String>{};
          final defaultHandler = FlutterError.onError;
          FlutterError.onError = (details) {
            final firstLine = details.exceptionAsString().split('\n').first;
            if (firstLine.startsWith('A RenderFlex overflowed')) {
              overflows.add(firstLine);
            } else {
              defaultHandler?.call(details);
            }
          };
          addTearDown(() {
            FlutterError.onError = defaultHandler;
          });

          final repo = _FakeLinhasRepository();
          await tester.pumpWidget(
            MaterialApp(
              theme: TaskFlowTheme.light(),
              debugShowCheckedModeBanner: false,
              builder: (context, child) => MediaQuery(
                data: MediaQuery.of(context).copyWith(
                  textScaler: TextScaler.linear(viewport.scale),
                ),
                child: child!,
              ),
              home: repo.buildView(),
            ),
          );
          await tester.pumpAndSettle();

          // Identidade navy e componentes TFDS no Claro
          final appBar = tester.widget<AppBar>(find.byType(AppBar));
          expect(appBar.backgroundColor, TFPrimitiveColors.navy800);
          expect(find.byType(TFCard), findsNWidgets(2));
          expect(find.byType(TFButton), findsOneWidget);
          expect(find.byType(TFIconButton), findsOneWidget);

          expect(find.text('Linhas de Transmissão'), findsOneWidget);
          expect(find.textContaining('Features carregadas: 2'), findsOneWidget);
          expect(find.byType(PolylineLayer), findsOneWidget);
          expect(find.byType(MarkerLayer), findsOneWidget);

          // 1. Troca de Regional pela área visível
          final regionals = find.byType(DropdownButtonFormField<String>);
          await tester.ensureVisible(regionals.first);
          await tester.pumpAndSettle();
          final regionalButton = find
              .descendant(
                of: regionals.first,
                matching: find.byType(DropdownButton<String>),
              )
              .hitTestable();
          expect(regionalButton, findsWidgets, reason: 'Regional visível');
          await tester.tap(regionalButton.first);
          await tester.pumpAndSettle();

          final sulOption = find
              .text('Regional Sul de Demonstração')
              .hitTestable();
          expect(sulOption, findsWidgets);
          await tester.tap(sulOption.last);
          await tester.pumpAndSettle();
          expect(find.text('Divisão Sul de Teste'), findsOneWidget);
          expect(repo.divisoesRequested, contains('r2'));

          // 2. Botão Atualizar pela área visível
          final atualizarFinder = find.text('Atualizar');
          await tester.ensureVisible(atualizarFinder);
          await tester.pumpAndSettle();
          final atualizarHit = atualizarFinder.hitTestable();
          expect(atualizarHit, findsWidgets, reason: 'Atualizar visível');
          final prevArquivosCalls = repo.arquivosCalls;
          await tester.tap(atualizarHit.first);
          await tester.pumpAndSettle();
          expect(repo.arquivosCalls, greaterThan(prevArquivosCalls));

          // 3. Troca de Mapa-base (Satélite -> Mapa de ruas) e atribuição
          final baseMapText = find.text('Satélite').first;
          await tester.ensureVisible(baseMapText);
          await tester.pumpAndSettle();
          final baseMapHit = find.text('Satélite').hitTestable();
          expect(baseMapHit, findsWidgets, reason: 'Mapa-base após rolar');
          await tester.tap(baseMapHit.first);
          await tester.pumpAndSettle();

          final streetOption = find.text('Mapa de ruas').hitTestable();
          expect(streetOption, findsWidgets);
          await tester.tap(streetOption.last);
          await tester.pumpAndSettle();

          final tileLayer = tester.widget<TileLayer>(find.byType(TileLayer));
          expect(
            tileLayer.urlTemplate,
            'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
          );
          expect(find.text('© OpenStreetMap contributors'), findsOneWidget);

          // 4. Filtro Queimadas
          final fireFinder = find.text('🔥 Queimadas');
          await tester.ensureVisible(fireFinder.first);
          await tester.pumpAndSettle();
          final fireHit = fireFinder.hitTestable();
          expect(fireHit, findsWidgets, reason: 'Queimadas após rolar');
          await tester.tap(fireHit.first);
          await tester.pumpAndSettle();
          expect(find.byIcon(Icons.local_fire_department), findsWidgets);
          expect(
            repo.eventosRequested.any((q) => q.startsWith('/eventos/queimadas')),
            isTrue,
          );

          // 5. Verifica alcance de Raios antes de rolar até o mapa
          final thunderFinder = find.text('⚡ Raios');
          await tester.ensureVisible(thunderFinder.first);
          await tester.pumpAndSettle();
          expect(
            thunderFinder.hitTestable(),
            findsWidgets,
            reason: 'Raios após rolar',
          );

          // 6. Rola até o mapa, arrasta e verifica movimento da câmera
          final mapFinder = find.byType(FlutterMap);
          await tester.ensureVisible(mapFinder);
          await tester.pumpAndSettle();
          final polylineFinder = find.byType(PolylineLayer);
          final beforeCenter =
              MapCamera.of(tester.element(polylineFinder)).center;
          final mapHit = mapFinder.hitTestable();
          expect(mapHit, findsWidgets, reason: 'Mapa visível');
          await tester.drag(mapHit.first, const Offset(-38, 0));
          await tester.pumpAndSettle();
          final afterCenter =
              MapCamera.of(tester.element(polylineFinder)).center;
          expect(afterCenter, isNot(equals(beforeCenter)));

          // 7. Abre e valida detalhe da queimada
          final fireMarkerHit =
              find.byIcon(Icons.local_fire_department).hitTestable();
          expect(
            fireMarkerHit,
            findsWidgets,
            reason: 'Marcador de queimada tocável',
          );
          await tester.tap(fireMarkerHit.last);
          await tester.pumpAndSettle();

          expect(repo.detalhesRequested, contains('evento-ficticio'));
          expect(find.text('Queimada'), findsOneWidget);
          expect(find.text('Data/hora: 2026-12-13 09:00'), findsOneWidget);
          expect(find.text('Mais próximo:'), findsOneWidget);
          expect(find.text('Nome: Marco de demonstração'), findsOneWidget);
          expect(find.text('Tipo: Sintético'), findsOneWidget);
          expect(find.text('Distância: 125.0 m'), findsOneWidget);

          Navigator.of(tester.element(find.byType(BottomSheet))).pop();
          await tester.pumpAndSettle();
          expect(find.text('Mais próximo:'), findsNothing);

          // 8. Rola de volta até o filtro Raios e ativa a camada
          await Scrollable.ensureVisible(
            tester.element(thunderFinder.first),
            alignment: 0.35,
          );
          await tester.pumpAndSettle();
          final thunderHit = thunderFinder.hitTestable();
          expect(thunderHit, findsWidgets, reason: 'Raios visível ao retornar');
          await tester.tap(thunderHit.first);
          await tester.pumpAndSettle();
          expect(find.byIcon(Icons.bolt), findsWidgets);
          expect(
            repo.eventosRequested.any((q) => q.startsWith('/eventos/raios')),
            isTrue,
          );

          // 9. Aciona Atualizar eventos pela área visível
          final refreshEventosFinder = find.byTooltip('Atualizar eventos');
          await Scrollable.ensureVisible(
            tester.element(refreshEventosFinder.first),
            alignment: 0.35,
          );
          await tester.pumpAndSettle();
          final refreshEventosHit = refreshEventosFinder.hitTestable();
          expect(refreshEventosHit, findsWidgets);
          final prevEventosCalls = repo.eventosRequested.length;
          await tester.tap(refreshEventosHit.first);
          await tester.pumpAndSettle();
          expect(repo.eventosRequested.length, greaterThan(prevEventosCalls));

          expect(
            overflows,
            isEmpty,
            reason: 'Sem overflow em ${viewport.name}: $overflows',
          );
        },
      );
    }
  });

  group('LinhasTransmissaoView — Preservação de temas, perfil e contrato', () {
    for (final entry in <({String name, ThemeData Function() buildTheme})>[
      (name: 'Escuro', buildTheme: TaskFlowTheme.dark),
      (name: 'AXIA', buildTheme: TaskFlowTheme.axia),
    ]) {
      testWidgets(
        'Preserva layout legado e comandos no tema ${entry.name}',
        (tester) async {
          tester.view.devicePixelRatio = 1.0;
          tester.view.physicalSize = const Size(1440, 900);
          addTearDown(tester.view.reset);

          final repo = _FakeLinhasRepository();
          await tester.pumpWidget(
            MaterialApp(
              theme: entry.buildTheme(),
              debugShowCheckedModeBanner: false,
              home: repo.buildView(),
            ),
          );
          await tester.pumpAndSettle();

          expect(find.byType(TFCard), findsNothing);
          expect(find.byType(TFButton), findsNothing);
          expect(find.byType(TFIconButton), findsNothing);
          expect(
            find.byWidgetPredicate((w) => w is ElevatedButton),
            findsOneWidget,
          );
          expect(find.byType(IconButton), findsOneWidget);
          expect(find.byType(Card), findsNWidgets(2));

          await tester.tap(find.text('Satélite'));
          await tester.pumpAndSettle();
          await tester.tap(find.text('Mapa de ruas').last);
          await tester.pumpAndSettle();
          expect(find.text('© OpenStreetMap contributors'), findsOneWidget);

          await tester.tap(find.text('🔥 Queimadas'));
          await tester.pumpAndSettle();
          expect(find.byIcon(Icons.local_fire_department), findsWidgets);

          await tester.tap(find.text('⚡ Raios'));
          await tester.pumpAndSettle();
          expect(find.byIcon(Icons.bolt), findsWidgets);
        },
      );
    }

    test('Preserva visibilidade root-only para Linhas de Transmissão', () {
      final rootItems = AppMenuConfig.getVisibleItems(
        isRoot: true,
        showGtd: false,
        showGtdAndSupressao: false,
      );
      final nonRootItems = AppMenuConfig.getVisibleItems(
        isRoot: false,
        showGtd: true,
        showGtdAndSupressao: true,
      );

      final item = rootItems.where((e) => e.index == 21).toList();
      expect(item, hasLength(1));
      expect(item.first.label, 'Linhas de Transmissão');
      expect(item.first.forRootOnly, isTrue);
      expect(nonRootItems.where((e) => e.index == 21), isEmpty);
    });

    testWidgets(
      'Mantém MapController da referência desconectado do FlutterMap e construtor const',
      (tester) async {
        const entry = LinhasTransmissaoView();
        expect(entry, isA<LinhasTransmissaoView>());

        tester.view.devicePixelRatio = 1.0;
        tester.view.physicalSize = const Size(1440, 900);
        addTearDown(tester.view.reset);

        final repo = _FakeLinhasRepository();
        await tester.pumpWidget(
          MaterialApp(
            theme: TaskFlowTheme.light(),
            debugShowCheckedModeBanner: false,
            home: repo.buildView(),
          ),
        );
        await tester.pumpAndSettle();

        final flutterMap = tester.widget<FlutterMap>(find.byType(FlutterMap));
        expect(flutterMap.mapController, isNull);
      },
    );
  });
}
