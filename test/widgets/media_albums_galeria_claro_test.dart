// ignore_for_file: avoid_relative_lib_imports

import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:photo_view/photo_view.dart';

import '../../lib/design_system/taskflow_design_system.dart';
import '../../lib/features/media_albums/data/models/media_image.dart';
import '../../lib/features/media_albums/data/models/room.dart';
import '../../lib/features/media_albums/data/models/segment.dart';
import '../../lib/features/media_albums/data/models/status_album.dart';
import '../../lib/features/media_albums/presentation/pages/detail_page.dart';
import '../../lib/features/media_albums/presentation/widgets/album_group_list.dart';
import '../../lib/features/media_albums/presentation/widgets/filter_bar.dart';
import '../../lib/features/media_albums/presentation/widgets/media_card.dart';
import '../../lib/models/local.dart';

/// Cobertura de regressão visual e funcional da Galeria de Álbuns de Mídia e do
/// [DetailPage] real no tema Claro ([TaskFlowTheme.light]) nas quatro combinações
/// de viewport/escala de texto:
/// - 320x640 / 200%
/// - 390x844 / 160%
/// - 768x900 / 160%
/// - 1440x900 / 100%
/// A consulta e a filtragem reais em Pastas têm cobertura na suíte
/// `test/integracao_local/albuns_filtros_consulta_test.dart`.
void main() {
  setUpAll(() async {
    await initializeDateFormatting('pt_BR');
  });

  const viewports = <_ClaroViewport>[
    _ClaroViewport(
      label: '320x640 / 200%',
      size: Size(320, 640),
      textScale: 2.0,
      expectScrollablePage: true,
      expectCompactToggleInDetail: true,
    ),
    _ClaroViewport(
      label: '390x844 / 160%',
      size: Size(390, 844),
      textScale: 1.6,
      expectScrollablePage: true,
      expectCompactToggleInDetail: true,
    ),
    _ClaroViewport(
      label: '768x900 / 160%',
      size: Size(768, 900),
      textScale: 1.6,
      expectScrollablePage: false,
      expectCompactToggleInDetail: true,
    ),
    _ClaroViewport(
      label: '1440x900 / 100%',
      size: Size(1440, 900),
      textScale: 1.0,
      expectScrollablePage: false,
      expectCompactToggleInDetail: false,
    ),
  ];

  group('Media Albums — Galeria e DetailPage real no tema Claro', () {
    for (final viewport in viewports) {
      testWidgets(
        'comprova fluxos completos e ausência de overflow em ${viewport.label}',
        (WidgetTester tester) async {
          final errors = _captureFlutterErrors();
          try {
            _configureViewport(tester, viewport.size);

            final localImages = await _createLocalImages(tester);
            addTearDown(localImages.dispose);

            final service = _FakeMediaAlbumsService(
              failNextGalleryLoad: true,
            );
            final pageScrollController = ScrollController();
            addTearDown(pageScrollController.dispose);

            await tester.pumpWidget(
              _buildClaroTestApp(
                textScale: viewport.textScale,
                home: _ClaroGalleryHarness(
                  service: service,
                  localImages: localImages,
                  pageScrollController: pageScrollController,
                ),
              ),
            );
            await tester.pumpAndSettle();

            // 1. Erro inicial na galeria e recuperação após "Tentar Novamente".
            await _ensureReachableByGesture(
              tester,
              find.text('Tentar Novamente'),
              viewport: viewport,
              pageScrollController: pageScrollController,
            );
            expect(find.text('Erro ao carregar galeria'), findsOneWidget);
            expect(find.text('Tentar Novamente'), findsOneWidget);
            await tester.tap(find.text('Tentar Novamente'));
            await tester.pumpAndSettle();

            expect(service.loadGalleryCalls, 2);
            expect(find.text('Erro ao carregar galeria'), findsNothing);
            await _ensureReachableByGesture(
              tester,
              find.byKey(const Key('gallery_grid_geral')),
              viewport: viewport,
              pageScrollController: pageScrollController,
            );
            expect(
              find.byKey(const Key('gallery_grid_geral')),
              findsOneWidget,
            );
            expect(find.byType(MediaCard), findsNWidgets(2));

            // 2. Alternância para "Por Álbuns".
            if (viewport.expectScrollablePage &&
                pageScrollController.hasClients &&
                pageScrollController.offset > 0) {
              await _dragGalleryPageToStart(tester, pageScrollController);
            }

            final porAlbunsFinder = find.byTooltip('Por Álbuns');
            await _ensureReachableByGesture(
              tester,
              porAlbunsFinder,
              viewport: viewport,
              pageScrollController: pageScrollController,
            );
            expect(porAlbunsFinder, findsOneWidget);
            await tester.tap(porAlbunsFinder);
            await tester.pumpAndSettle();

            // 3. Expansão do álbum e carregamento sob demanda da sala.
            final albumFinder = find.text('Subestação Norte');
            await _ensureReachableByGesture(
              tester,
              albumFinder,
              viewport: viewport,
              pageScrollController: pageScrollController,
            );
            expect(find.byType(AlbumGroupList), findsOneWidget);
            expect(find.byKey(const Key('gallery_grid_geral')), findsNothing);
            await tester.tap(albumFinder);
            await tester.pumpAndSettle();

            final roomFinder = find.text('Sala de Controle 01');
            await _ensureReachableByGesture(
              tester,
              roomFinder,
              viewport: viewport,
              pageScrollController: pageScrollController,
            );
            await tester.tap(roomFinder);
            await tester.pump();
            await tester.pump(const Duration(milliseconds: 250));

            expect(
              service.requestedRoomDummyIds,
              contains(_FakeMediaAlbumsService.roomDummyId),
            );
            expect(find.text('Carregando fotos da sala...'), findsOneWidget);

            service.completePendingRoomLoad();
            await tester.pumpAndSettle();

            expect(find.text('Carregando fotos da sala...'), findsNothing);
            expect(find.byType(ErrorWidget), findsNothing);

            final primaryRoomCard = _findMediaCardById(
              _FakeMediaAlbumsService.primaryImageId,
            );
            expect(primaryRoomCard, findsOneWidget);

            await _revealInAlbumList(
              tester,
              primaryRoomCard,
              viewport: viewport,
              pageScrollController: pageScrollController,
            );

            final pageOffsetAtRoomCards = pageScrollController.hasClients
                ? pageScrollController.offset
                : 0.0;

            final cardTitleFinder = find.descendant(
              of: primaryRoomCard,
              matching: find.text('Inspeção Quadro Principal'),
            );
            final cardDateFinder = find.descendant(
              of: primaryRoomCard,
              matching: find.text('15/03/2026'),
            );
            final cardAuthorFinder = find.descendant(
              of: primaryRoomCard,
              matching: find.text('Por: Ana Operadora'),
            );
            final cardAvatarFinder = find.descendant(
              of: primaryRoomCard,
              matching: find.text('A'),
            );
            final cardLocationFinder = find.descendant(
              of: primaryRoomCard,
              matching: find.text('Subestação Norte • Sala de Controle 01'),
            );
            final cardTagInspecaoFinder = find.descendant(
              of: primaryRoomCard,
              matching: find.text('#inspecao'),
            );
            final cardTagClaroFinder = find.descendant(
              of: primaryRoomCard,
              matching: find.text('#claro'),
            );

            expect(cardTitleFinder, findsOneWidget);
            expect(cardDateFinder, findsOneWidget);
            expect(cardAuthorFinder, findsOneWidget);
            expect(cardAvatarFinder, findsOneWidget);
            expect(cardLocationFinder, findsOneWidget);
            expect(cardTagInspecaoFinder, findsOneWidget);
            expect(cardTagClaroFinder, findsOneWidget);

            await _revealTextInsideMediaCard(
              tester,
              cardFinder: primaryRoomCard,
              textFinder: cardAuthorFinder,
            );
            _expectDescendantWithinCardViewport(
              tester,
              cardFinder: primaryRoomCard,
              targetFinder: cardAuthorFinder,
            );
            if (viewport.expectScrollablePage &&
                pageScrollController.hasClients) {
              expect(
                pageScrollController.offset,
                closeTo(pageOffsetAtRoomCards, 1.0),
                reason:
                    'Rolar o MediaCard até o autor não deve levar a página ao topo.',
              );
            }

            await _revealTextInsideMediaCard(
              tester,
              cardFinder: primaryRoomCard,
              textFinder: cardTitleFinder,
            );
            _expectDescendantWithinCardViewport(
              tester,
              cardFinder: primaryRoomCard,
              targetFinder: cardTitleFinder,
            );
            if (viewport.expectScrollablePage &&
                pageScrollController.hasClients) {
              expect(
                pageScrollController.offset,
                closeTo(pageOffsetAtRoomCards, 1.0),
                reason:
                    'Retornar ao topo do MediaCard não deve deslocar a página ao topo.',
              );
            }

            // Em 320x640/200%, abrir álbum/sala/card desloca a página para baixo.
            final scrolledBeforeDetail = viewport.expectScrollablePage &&
                pageScrollController.hasClients &&
                pageScrollController.offset > 0;

            // 4. Abertura do DetailPage real com imagem local injetada.
            await tester.tap(cardTitleFinder);
            await tester.pumpAndSettle();

            expect(find.byType(DetailPage), findsOneWidget);
            expect(service.loadDetailCalls, 1);
            expect(find.byType(PhotoView), findsOneWidget);

            if (viewport.expectCompactToggleInDetail) {
              expect(find.byType(SegmentedButton<bool>), findsNothing);
            } else {
              expect(find.byType(SegmentedButton<bool>), findsOneWidget);
            }

            // 5. Alternância Original / Com anotações no DetailPage real.
            expect(
              _currentPhotoViewSourceUrl(tester),
              _FakeMediaAlbumsService.annotatedImageUrl,
            );

            await tester.tap(find.text('Original'));
            await tester.pumpAndSettle();
            expect(
              _currentPhotoViewSourceUrl(tester),
              _FakeMediaAlbumsService.originalImageUrl,
            );

            await tester.tap(find.text('Com anotações'));
            await tester.pumpAndSettle();
            expect(
              _currentPhotoViewSourceUrl(tester),
              _FakeMediaAlbumsService.annotatedImageUrl,
            );

            // 6. Entrada e saída da Tela Cheia no DetailPage real.
            final fullscreenButton = find.byTooltip('Tela Cheia');
            expect(fullscreenButton, findsOneWidget);
            await tester.tap(fullscreenButton);
            await tester.pumpAndSettle();

            expect(find.byIcon(Icons.fullscreen_exit_rounded), findsOneWidget);
            expect(find.byTooltip('Voltar'), findsNothing);
            expect(
              _currentPhotoViewSourceUrl(tester),
              _FakeMediaAlbumsService.annotatedImageUrl,
            );

            await tester.tap(find.byIcon(Icons.fullscreen_exit_rounded));
            await tester.pumpAndSettle();

            expect(find.byTooltip('Voltar'), findsOneWidget);
            expect(find.byTooltip('Tela Cheia'), findsOneWidget);

            // 7. Cancelamento da exclusão no modal Claro do DetailPage real.
            await tester.tap(find.byTooltip('Excluir Imagem'));
            await tester.pumpAndSettle();

            expect(service.analysisUsageCheckCalls, 1);
            expect(
              find.text(
                'Tem certeza que deseja excluir esta imagem permanentemente? '
                'Esta ação não pode ser desfeita.',
              ),
              findsOneWidget,
            );

            final cancelButton = find.text('Cancelar');
            expect(cancelButton, findsOneWidget);
            await tester.ensureVisible(cancelButton);
            await tester.pumpAndSettle();
            await tester.tap(cancelButton);
            await tester.pumpAndSettle();

            expect(service.deleteImageCalls, 0);
            expect(find.byType(DetailPage), findsOneWidget);
            expect(find.text('Cancelar'), findsNothing);

            // 8. Retorno para a galeria com recarga equivalente à GalleryPage.
            await tester.tap(find.byTooltip('Voltar'));
            await tester.pumpAndSettle();

            expect(find.byType(DetailPage), findsNothing);
            expect(find.byType(AlbumGroupList), findsOneWidget);
            expect(service.loadGalleryCalls, 3);

            // 9. Em 320x640/200%, arrastar a página para o início devolve o
            // seletor "Grid Geral" à área tocável e permite voltar ao grid.
            if (viewport.expectScrollablePage) {
              if (viewport.size.width == 320) {
                expect(
                  scrolledBeforeDetail ||
                      (pageScrollController.hasClients &&
                          pageScrollController.offset > 0),
                  isTrue,
                  reason:
                      'Em 320x640/200%, a navegação até os cards de sala rola a página.',
                );
              }
              await _dragGalleryPageToStart(tester, pageScrollController);
              expect(pageScrollController.offset, 0.0);
            }

            final gridGeralFinder = find.byTooltip('Grid Geral');
            await _ensureReachableByGesture(
              tester,
              gridGeralFinder,
              viewport: viewport,
              pageScrollController: pageScrollController,
            );
            expect(gridGeralFinder, findsOneWidget);
            final gridRect = tester.getRect(gridGeralFinder);
            expect(gridRect.top, greaterThanOrEqualTo(0));
            expect(gridRect.bottom, lessThanOrEqualTo(viewport.size.height));

            await tester.tap(gridGeralFinder);
            await tester.pumpAndSettle();

            await _ensureReachableByGesture(
              tester,
              find.byKey(const Key('gallery_grid_geral')),
              viewport: viewport,
              pageScrollController: pageScrollController,
            );
            expect(
              find.byKey(const Key('gallery_grid_geral')),
              findsOneWidget,
            );
            expect(find.byType(AlbumGroupList), findsNothing);
            expect(service.loadGalleryCalls, 4);

            // 10. Ausência de overflow ou exceções no tema Claro.
            _expectNoOverflowOrErrors(errors, viewport.label);
          } finally {
            errors.restore();
          }
        },
      );
    }

    for (final viewport
        in viewports.where((v) => !v.expectScrollablePage)) {
      testWidgets(
        'DetailPage real recupera após Tentar Novamente no tema Claro (${viewport.label})',
        (WidgetTester tester) async {
          final errors = _captureFlutterErrors();
          try {
            _configureViewport(tester, viewport.size);
            final localImages = await _createLocalImages(tester);
            addTearDown(localImages.dispose);

            final service = _FakeMediaAlbumsService(
              failNextDetailLoad: true,
            );

            await tester.pumpWidget(
              _buildClaroTestApp(
                textScale: viewport.textScale,
                home: DetailPage(
                  key: ValueKey<String>('detail_retry_${viewport.label}'),
                  imageId: _FakeMediaAlbumsService.primaryImageId,
                  loadImageOverride: service.loadImageById,
                  checkAnalysisUsageOverride: service.checkAnalysisUsage,
                  deleteImageOverride: service.deleteImage,
                  imageProviderBuilder: localImages.resolve,
                  onShare: () {},
                  onAnnotate: () {},
                  onEdit: () {},
                  onDownload: () {},
                ),
              ),
            );
            await tester.pumpAndSettle();

            expect(find.text('Imagem não encontrada'), findsOneWidget);
            expect(find.text('Tentar Novamente'), findsOneWidget);
            expect(service.loadDetailCalls, 1);

            await tester.tap(find.text('Tentar Novamente'));
            await tester.pumpAndSettle();

            expect(service.loadDetailCalls, 2);
            expect(find.text('Imagem não encontrada'), findsNothing);
            expect(find.byType(PhotoView), findsOneWidget);
            expect(
              _currentPhotoViewSourceUrl(tester),
              _FakeMediaAlbumsService.annotatedImageUrl,
            );

            _expectNoOverflowOrErrors(
              errors,
              'DetailPage retry ${viewport.label}',
            );
          } finally {
            errors.restore();
          }
        },
      );
    }

    testWidgets(
      'mantém o campo de busca e o botão Limpar acessíveis no modo Por Álbuns',
      (WidgetTester tester) async {
        final errors = _captureFlutterErrors();
        try {
          const viewport = _ClaroViewport(
            label: '320x640 / 200%',
            size: Size(320, 640),
            textScale: 2.0,
            expectScrollablePage: true,
            expectCompactToggleInDetail: true,
          );
          _configureViewport(tester, viewport.size);

          final localImages = await _createLocalImages(tester);
          addTearDown(localImages.dispose);

          final service = _FakeMediaAlbumsService();
          final pageScrollController = ScrollController();
          addTearDown(pageScrollController.dispose);

          await tester.pumpWidget(
            _buildClaroTestApp(
              textScale: viewport.textScale,
              home: _ClaroGalleryHarness(
                service: service,
                localImages: localImages,
                pageScrollController: pageScrollController,
              ),
            ),
          );
          await tester.pumpAndSettle();

          final porAlbunsFinder = find.byTooltip('Por Álbuns');
          await _ensureReachableByGesture(
            tester,
            porAlbunsFinder,
            viewport: viewport,
            pageScrollController: pageScrollController,
          );
          await tester.tap(porAlbunsFinder);
          await tester.pumpAndSettle();

          final searchField = find.byType(TextField);
          await _ensureReachableByGesture(
            tester,
            searchField,
            viewport: viewport,
            pageScrollController: pageScrollController,
          );
          expect(searchField, findsOneWidget);
          await tester.enterText(searchField, 'Quadro');
          await tester.pumpAndSettle();

          expect(find.text('Limpar Filtros'), findsOneWidget);
          await _ensureReachableByGesture(
            tester,
            find.byType(AlbumGroupList),
            viewport: viewport,
            pageScrollController: pageScrollController,
          );
          expect(find.byType(AlbumGroupList), findsOneWidget);

          _expectNoOverflowOrErrors(
            errors,
            'Busca Por Álbuns ${viewport.label}',
          );
        } finally {
          errors.restore();
        }
      },
    );

    testWidgets(
      'dois cards não compartilham posição entre si nem com a expansão, inclusive após recolher/reabrir e com mesmo image.id em salas distintas',
      (WidgetTester tester) async {
        final errors = _captureFlutterErrors();
        try {
          _configureViewport(tester, const Size(320, 640));
          final albumScrollController = ScrollController();
          addTearDown(albumScrollController.dispose);

          final room1Primary = _FakeMediaImage(
            id: _FakeMediaAlbumsService.primaryImageId,
            title:
                'Inspeção Quadro Principal — Verificação Completa de Barramento e Disjuntores',
            filePath: 'fake/subestacao_norte/quadro_principal.png',
            fileUrl: _FakeMediaAlbumsService.originalImageUrl,
            annotatedFileUrl: _FakeMediaAlbumsService.annotatedImageUrl,
            tags: const <String>[
              'inspecao',
              'claro',
              'alta_tensao',
              'barramento',
            ],
            createdAt: DateTime(2026, 3, 15, 10, 30),
            updatedAt: DateTime(2026, 3, 15, 11, 45),
            localName: 'Subestação Norte',
            roomName: 'Sala de Controle 01',
            creatorName: 'Ana Operadora Especialista em Subestações',
            hierarchyPath:
                'Subestação Norte • Sala de Controle 01 • Setor Principal A',
          );
          final room1Secondary = _FakeMediaImage(
            id: _FakeMediaAlbumsService.secondaryImageId,
            title:
                'Verificação Painel Auxiliar — Inspeção Térmica Detalhada de Relés',
            filePath: 'fake/subestacao_norte/painel_auxiliar.png',
            fileUrl: 'local://img-claro-002/original.png',
            tags: const <String>['painel', 'rotina', 'termografia', 'reles'],
            createdAt: DateTime(2026, 3, 15, 12, 0),
            updatedAt: DateTime(2026, 3, 15, 12, 15),
            localName: 'Subestação Norte',
            roomName: 'Sala de Controle 01',
            creatorName: 'Carlos Inspetor de Manutenção Preventiva',
            hierarchyPath:
                'Subestação Norte • Sala de Controle 01 • Setor Auxiliar B',
          );
          final room2SameId = _FakeMediaImage(
            id: _FakeMediaAlbumsService.primaryImageId,
            title:
                'Inspeção Quadro Principal Espelhado em Outra Sala de Controle',
            filePath: 'fake/subestacao_norte/quadro_sala_02.png',
            fileUrl: _FakeMediaAlbumsService.originalImageUrl,
            annotatedFileUrl: _FakeMediaAlbumsService.annotatedImageUrl,
            tags: const <String>[
              'inspecao',
              'sala_02',
              'redundancia',
              'claro',
            ],
            createdAt: DateTime(2026, 3, 16, 9, 0),
            updatedAt: DateTime(2026, 3, 16, 9, 15),
            localName: 'Subestação Norte',
            roomName: 'Sala de Controle 02',
            creatorName: 'Diana Engenheira Eletricista Sênior',
            hierarchyPath:
                'Subestação Norte • Sala de Controle 02 • Setor Redundante C',
          );

          await tester.pumpWidget(
            _buildClaroTestApp(
              textScale: 2.0,
              home: Scaffold(
                body: SafeArea(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    child: AlbumGroupList(
                      groupedImages: <String, List<MediaImage>>{
                        'Subestação Norte': <MediaImage>[
                          room1Primary,
                          room1Secondary,
                          room2SameId,
                        ],
                      },
                      onImageTap: (_) {},
                      scrollController: albumScrollController,
                    ),
                  ),
                ),
              ),
            ),
          );
          await tester.pumpAndSettle();

          await tester.tap(find.text('Subestação Norte'));
          await tester.pumpAndSettle();
          final primeiroCabecalho = find.text('Sala de Controle 01');
          await _scrollAlbumListTo(
            tester,
            albumScrollController: albumScrollController,
            target: primeiroCabecalho,
          );
          expect(primeiroCabecalho.hitTestable(), findsOneWidget);
          await tester.tap(primeiroCabecalho.hitTestable());
          await tester.pumpAndSettle();

          expect(find.byType(ErrorWidget), findsNothing);

          final card1Finder = _findMediaCardById(
            _FakeMediaAlbumsService.primaryImageId,
          );
          final card2Finder = _findMediaCardById(
            _FakeMediaAlbumsService.secondaryImageId,
          );
          expect(card1Finder, findsOneWidget);
          expect(card2Finder, findsOneWidget);

          final card1View = tester.widget<SingleChildScrollView>(
            find.descendant(
              of: card1Finder,
              matching: find.byType(SingleChildScrollView),
            ),
          );
          final card2View = tester.widget<SingleChildScrollView>(
            find.descendant(
              of: card2Finder,
              matching: find.byType(SingleChildScrollView),
            ),
          );
          expect(card1View.key, isA<PageStorageKey<String>>());
          expect(card2View.key, isA<PageStorageKey<String>>());
          expect(card1View.key, isNot(equals(card2View.key)));

          await _scrollAlbumListTo(
            tester,
            albumScrollController: albumScrollController,
            target: card1Finder,
          );

          final card1Scrollable = find.descendant(
            of: card1Finder,
            matching: find.byType(Scrollable),
          );
          final card2Scrollable = find.descendant(
            of: card2Finder,
            matching: find.byType(Scrollable),
          );
          final card1Pos =
              tester.state<ScrollableState>(card1Scrollable.first).position;
          final card2Pos =
              tester.state<ScrollableState>(card2Scrollable.first).position;

          expect(card1Pos.pixels, 0.0);
          expect(card1Pos.maxScrollExtent, greaterThan(40.0));
          expect(card2Pos.pixels, 0.0);
          expect(card2Pos.maxScrollExtent, greaterThan(40.0));

          // Rola apenas o primeiro card.
          await tester.drag(card1Scrollable.first, const Offset(0, -180));
          await tester.pumpAndSettle();

          final card1ScrolledOffset = card1Pos.pixels;
          expect(card1ScrolledOffset, greaterThan(20.0));
          expect(
            card2Pos.pixels,
            0.0,
            reason: 'Dois cards na mesma sala não devem compartilhar posição.',
          );

          // Recolhe e reabre a Sala 01: expansão (bool) e offsets dos cards
          // devem permanecer isolados no PageStorage.
          final room1Header = find.text('Sala de Controle 01');
          await _scrollAlbumListTo(
            tester,
            albumScrollController: albumScrollController,
            target: room1Header,
          );
          await tester.tap(room1Header);
          await tester.pumpAndSettle();
          expect(find.byType(MediaCard), findsNothing);
          expect(find.byType(ErrorWidget), findsNothing);

          await tester.tap(room1Header);
          await tester.pumpAndSettle();
          expect(find.byType(ErrorWidget), findsNothing);
          expect(card1Finder, findsOneWidget);
          expect(card2Finder, findsOneWidget);

          final card1ReopenedPos = tester
              .state<ScrollableState>(
                find.descendant(
                  of: card1Finder,
                  matching: find.byType(Scrollable),
                ).first,
              )
              .position;
          final card2ReopenedPos = tester
              .state<ScrollableState>(
                find.descendant(
                  of: card2Finder,
                  matching: find.byType(Scrollable),
                ).first,
              )
              .position;
          expect(
            card1ReopenedPos.pixels,
            closeTo(card1ScrolledOffset, 1.0),
            reason:
                'Card 1 deve restaurar a própria posição após recolher/reabrir.',
          );
          expect(
            card2ReopenedPos.pixels,
            0.0,
            reason:
                'Card 2 não deve herdar a posição do Card 1 após reabrir a sala.',
          );

          // Recolhe Sala 01 e abre Sala 02 com o mesmo image.id: identidade
          // deve ser única pelo caminho do álbum (grupo + sala + image.id).
          await _scrollAlbumListTo(
            tester,
            albumScrollController: albumScrollController,
            target: room1Header,
          );
          await tester.tap(room1Header);
          await tester.pumpAndSettle();

          final room2Header = find.text('Sala de Controle 02');
          await _scrollAlbumListTo(
            tester,
            albumScrollController: albumScrollController,
            target: room2Header,
          );
          await tester.tap(room2Header);
          await tester.pumpAndSettle();
          expect(find.byType(ErrorWidget), findsNothing);

          final room2CardFinder = _findMediaCardById(
            _FakeMediaAlbumsService.primaryImageId,
          );
          expect(room2CardFinder, findsOneWidget);

          final room2CardView = tester.widget<SingleChildScrollView>(
            find.descendant(
              of: room2CardFinder,
              matching: find.byType(SingleChildScrollView),
            ),
          );
          expect(room2CardView.key, isA<PageStorageKey<String>>());
          expect(
            room2CardView.key,
            isNot(equals(card1View.key)),
            reason:
                'Mesmo image.id em salas distintas deve ter PageStorageKey único no caminho do álbum.',
          );

          final room2CardScrollable = find.descendant(
            of: room2CardFinder,
            matching: find.byType(Scrollable),
          );
          final room2CardPos =
              tester.state<ScrollableState>(room2CardScrollable.first).position;
          expect(
            room2CardPos.pixels,
            0.0,
            reason:
                'Card com mesmo image.id em outra sala não deve herdar posição da Sala 01.',
          );

          await _scrollAlbumListTo(
            tester,
            albumScrollController: albumScrollController,
            target: room2CardFinder,
          );
          await tester.drag(room2CardScrollable.first, const Offset(0, -60));
          await tester.pumpAndSettle();
          final room2ScrolledOffset = room2CardPos.pixels;
          expect(room2ScrolledOffset, greaterThan(10.0));

          // Fecha Sala 02 e reabre Sala 01 para provar que a rolagem da Sala 02
          // não alterou a posição salva da Sala 01.
          await _scrollAlbumListTo(
            tester,
            albumScrollController: albumScrollController,
            target: room2Header,
          );
          await tester.tap(room2Header);
          await tester.pumpAndSettle();

          await _scrollAlbumListTo(
            tester,
            albumScrollController: albumScrollController,
            target: room1Header,
          );
          await tester.tap(room1Header);
          await tester.pumpAndSettle();
          expect(find.byType(ErrorWidget), findsNothing);

          final card1FinalPos = tester
              .state<ScrollableState>(
                find.descendant(
                  of: card1Finder,
                  matching: find.byType(Scrollable),
                ).first,
              )
              .position;
          expect(card1FinalPos.pixels, closeTo(card1ScrolledOffset, 1.0));

          _expectNoOverflowOrErrors(
            errors,
            'Isolamento de PageStorage entre cards e expansão',
          );
        } finally {
          errors.restore();
        }
      },
    );

    testWidgets(
      'superfície Material local da sala elimina exceção de ink/ListTile e mantém contraste no Claro desktop',
      (WidgetTester tester) async {
        final errors = _captureFlutterErrors();
        try {
          _configureViewport(tester, const Size(1440, 900));
          final service = _FakeMediaAlbumsService();

          await tester.pumpWidget(
            _buildClaroTestApp(
              textScale: 1.0,
              home: Scaffold(
                body: Padding(
                  padding: const EdgeInsets.all(16),
                  child: AlbumGroupList(
                    groupedImages: <String, List<MediaImage>>{
                      'Subestação Norte': service.roomImages,
                    },
                    onImageTap: (_) {},
                  ),
                ),
              ),
            ),
          );
          await tester.pumpAndSettle();

          await tester.tap(find.text('Subestação Norte'));
          await tester.pumpAndSettle();

          final roomTileFinder = find.byKey(
            const PageStorageKey<String>(
              'room_Subestação Norte_Sala de Controle 01',
            ),
          );
          expect(roomTileFinder, findsOneWidget);

          final roomListTileFinder = find.descendant(
            of: roomTileFinder,
            matching: find.byType(ListTile),
          );
          expect(roomListTileFinder, findsOneWidget);

          final roomListTileElement = tester.element(roomListTileFinder);
          bool foundMaterial = false;
          bool foundOpaqueDecorationBeforeMaterial = false;
          roomListTileElement.visitAncestorElements((ancestor) {
            final widget = ancestor.widget;
            if (widget is Material) {
              foundMaterial = true;
              return false;
            }
            if (widget is DecoratedBox) {
              final decoration = widget.decoration;
              Color? color;
              if (decoration is BoxDecoration) {
                color = decoration.color;
              } else if (decoration is ShapeDecoration) {
                color = decoration.color;
              }
              if (color != null && color.a > 0) {
                foundOpaqueDecorationBeforeMaterial = true;
              }
            }
            return true;
          });

          expect(foundMaterial, isTrue);
          expect(
            foundOpaqueDecorationBeforeMaterial,
            isFalse,
            reason:
                'Não deve haver DecoratedBox colorido entre o ListTile da sala e seu Material local.',
          );

          final tileTheme = Theme.of(roomListTileElement);
          expect(tileTheme.hoverColor.a, greaterThan(0));
          expect(tileTheme.focusColor.a, greaterThan(0));
          expect(tileTheme.splashColor.a, greaterThan(0));
          expect(tileTheme.highlightColor.a, greaterThan(0));

          final mouse = await tester.createGesture(
            kind: ui.PointerDeviceKind.mouse,
          );
          addTearDown(mouse.removePointer);
          await mouse.addPointer(location: Offset.zero);
          await tester.pump();
          await mouse.moveTo(tester.getCenter(roomListTileFinder));
          await tester.pumpAndSettle();

          await tester.tap(roomListTileFinder);
          await tester.pumpAndSettle();

          expect(
            _findMediaCardById(_FakeMediaAlbumsService.primaryImageId),
            findsOneWidget,
          );
          expect(find.byType(ErrorWidget), findsNothing);
          _expectNoOverflowOrErrors(errors, 'Desktop Material/ink sala Claro');
        } finally {
          errors.restore();
        }
      },
    );

    testWidgets(
      'rolagem em 320x640 / 200% alcança textos longos nos cards e na galeria sem levar a página ao topo por acidente',
      (WidgetTester tester) async {
        final errors = _captureFlutterErrors();
        try {
          const viewport = _ClaroViewport(
            label: '320x640 / 200%',
            size: Size(320, 640),
            textScale: 2.0,
            expectScrollablePage: true,
            expectCompactToggleInDetail: true,
          );
          _configureViewport(tester, viewport.size);

          final localImages = await _createLocalImages(tester);
          addTearDown(localImages.dispose);

          const longTitle =
              'Inspeção Quadro Principal — Verificação Completa';
          const longAuthor = 'Ana Operadora Especialista em Subestações';
          const longLocation =
              'Subestação Norte • Sala de Controle 01 • Painel Secundário de Proteção';

          final service = _FakeMediaAlbumsService(
            customRoomImages: <MediaImage>[
              _FakeMediaImage(
                id: _FakeMediaAlbumsService.primaryImageId,
                title: longTitle,
                description:
                    'Registro fictício extenso para validação de rolagem em 320x640 / 200%.',
                filePath: 'fake/subestacao_norte/quadro_principal.png',
                fileUrl: _FakeMediaAlbumsService.originalImageUrl,
                annotatedFileUrl: _FakeMediaAlbumsService.annotatedImageUrl,
                tags: const <String>[
                  'inspecao',
                  'claro',
                  'alta_tensao',
                  'protecao',
                ],
                createdAt: DateTime(2026, 3, 15, 10, 30),
                updatedAt: DateTime(2026, 3, 15, 11, 45),
                regionalName: 'Regional Norte',
                divisaoName: 'Divisão Manutenção',
                segmentName: 'Elétrica',
                localName: 'Subestação Norte',
                roomName: 'Sala de Controle 01',
                creatorName: longAuthor,
                annotatorName: 'Bruno Técnico',
                hierarchyPath: longLocation,
              ),
              _FakeMediaImage(
                id: _FakeMediaAlbumsService.secondaryImageId,
                title: 'Verificação Painel Auxiliar de Proteção Complementar',
                description: 'Segunda evidência fictícia com texto longo.',
                filePath: 'fake/subestacao_norte/painel_auxiliar.png',
                fileUrl: 'local://img-claro-002/original.png',
                tags: const <String>['painel', 'rotina'],
                createdAt: DateTime(2026, 3, 15, 12, 0),
                updatedAt: DateTime(2026, 3, 15, 12, 15),
                localName: 'Subestação Norte',
                roomName: 'Sala de Controle 01',
                creatorName: 'Carlos Inspetor de Manutenção',
                hierarchyPath: longLocation,
              ),
            ],
          );

          final pageScrollController = ScrollController();
          addTearDown(pageScrollController.dispose);

          await tester.pumpWidget(
            _buildClaroTestApp(
              textScale: viewport.textScale,
              home: _ClaroGalleryHarness(
                service: service,
                localImages: localImages,
                pageScrollController: pageScrollController,
              ),
            ),
          );
          await tester.pumpAndSettle();

          final porAlbunsFinder = find.byTooltip('Por Álbuns');
          await _ensureReachableByGesture(
            tester,
            porAlbunsFinder,
            viewport: viewport,
            pageScrollController: pageScrollController,
          );
          await tester.tap(porAlbunsFinder);
          await tester.pumpAndSettle();

          final albumFinder = find.text('Subestação Norte');
          await _ensureReachableByGesture(
            tester,
            albumFinder,
            viewport: viewport,
            pageScrollController: pageScrollController,
          );
          await tester.tap(albumFinder);
          await tester.pumpAndSettle();

          final roomFinder = find.text('Sala de Controle 01');
          await _ensureReachableByGesture(
            tester,
            roomFinder,
            viewport: viewport,
            pageScrollController: pageScrollController,
          );
          await tester.tap(roomFinder);
          await tester.pump();
          await tester.pump(const Duration(milliseconds: 250));
          service.completePendingRoomLoad();
          await tester.pumpAndSettle();

          expect(find.byType(ErrorWidget), findsNothing);

          final primaryRoomCard = _findMediaCardById(
            _FakeMediaAlbumsService.primaryImageId,
          );
          final secondaryRoomCard = _findMediaCardById(
            _FakeMediaAlbumsService.secondaryImageId,
          );
          expect(primaryRoomCard, findsOneWidget);
          expect(secondaryRoomCard, findsOneWidget);

          await _revealInAlbumList(
            tester,
            primaryRoomCard,
            viewport: viewport,
            pageScrollController: pageScrollController,
          );
          final pageOffsetAtAlbums = pageScrollController.offset;
          expect(pageOffsetAtAlbums, greaterThan(0.0));

          final longAuthorFinder = find.descendant(
            of: primaryRoomCard,
            matching: find.text('Por: $longAuthor'),
          );
          final longTitleFinder = find.descendant(
            of: primaryRoomCard,
            matching: find.text(longTitle),
          );
          expect(longAuthorFinder, findsOneWidget);
          expect(longTitleFinder, findsOneWidget);

          // Alcança o autor no rodapé do card com texto longo sem mexer na página.
          await _revealTextInsideMediaCard(
            tester,
            cardFinder: primaryRoomCard,
            textFinder: longAuthorFinder,
          );
          _expectDescendantWithinCardViewport(
            tester,
            cardFinder: primaryRoomCard,
            targetFinder: longAuthorFinder,
          );
          expect(pageScrollController.offset, closeTo(pageOffsetAtAlbums, 1.0));

          // Volta ao topo do card e aplica gesto extra para cima (clamping em 0.0)
          // confirmando que o gesto dentro do card não joga a página ao topo.
          await _revealTextInsideMediaCard(
            tester,
            cardFinder: primaryRoomCard,
            textFinder: longTitleFinder,
          );
          final primaryCardScrollable = find.descendant(
            of: primaryRoomCard,
            matching: find.byType(Scrollable),
          );
          await tester.drag(primaryCardScrollable.first, const Offset(0, 140));
          await tester.pumpAndSettle();
          expect(
            pageScrollController.offset,
            closeTo(pageOffsetAtAlbums, 1.0),
            reason:
                'Clamping no topo do MediaCard não deve levar a página ao topo por acidente.',
          );

          // Rola dentro do AlbumGroupList até o segundo card e volta ao primeiro
          // mantendo a página na mesma posição.
          await _revealInAlbumList(
            tester,
            secondaryRoomCard,
            viewport: viewport,
            pageScrollController: pageScrollController,
          );
          expect(pageScrollController.offset, closeTo(pageOffsetAtAlbums, 1.0));

          await _revealInAlbumList(
            tester,
            primaryRoomCard,
            viewport: viewport,
            pageScrollController: pageScrollController,
          );
          expect(pageScrollController.offset, closeTo(pageOffsetAtAlbums, 1.0));

          await tester.tap(longTitleFinder);
          await tester.pumpAndSettle();
          expect(find.byType(DetailPage), findsOneWidget);

          _expectNoOverflowOrErrors(
            errors,
            'Rolagem de textos longos em 320x640 / 200%',
          );
        } finally {
          errors.restore();
        }
      },
    );
  });
}

class _ClaroViewport {
  const _ClaroViewport({
    required this.label,
    required this.size,
    required this.textScale,
    required this.expectScrollablePage,
    required this.expectCompactToggleInDetail,
  });

  final String label;
  final Size size;
  final double textScale;
  final bool expectScrollablePage;
  final bool expectCompactToggleInDetail;
}

class _CapturedFlutterError {
  const _CapturedFlutterError({
    required this.message,
    required this.location,
    required this.summary,
    required this.isOverflow,
  });

  final String message;
  final String location;
  final String summary;
  final bool isOverflow;

  @override
  String toString() => summary;
}

class _ErrorCollector {
  _ErrorCollector(this._original);

  final FlutterExceptionHandler? _original;
  final List<_CapturedFlutterError> items = <_CapturedFlutterError>[];
  bool _restored = false;

  void record(FlutterErrorDetails details) {
    final message = details.exceptionAsString();
    final location = _extractLocation(details);
    final summary = location.isEmpty ? message : '$message\n$location';
    final lower = summary.toLowerCase();
    final isOverflow =
        lower.contains('overflowed') || lower.contains('renderflex');

    items.add(
      _CapturedFlutterError(
        message: message,
        location: location,
        summary: summary,
        isOverflow: isOverflow,
      ),
    );
  }

  static String _extractLocation(FlutterErrorDetails details) {
    final buffer = StringBuffer();
    final library = details.library;
    if (library != null && library.isNotEmpty) {
      buffer.writeln('library: $library');
    }
    final contextDescription = details.context?.toDescription();
    if (contextDescription != null && contextDescription.isNotEmpty) {
      buffer.writeln('context: $contextDescription');
    }
    final collector = details.informationCollector;
    if (collector != null) {
      try {
        for (final node in collector()) {
          final text = node.toStringDeep().trim();
          if (text.isNotEmpty) {
            buffer.writeln(text);
          }
        }
      } catch (e) {
        buffer.writeln('diagnostics unavailable: $e');
      }
    }
    return buffer.toString().trim();
  }

  void restore() {
    if (_restored) {
      return;
    }
    _restored = true;
    FlutterError.onError = _original;
  }
}

_ErrorCollector _captureFlutterErrors() {
  final collector = _ErrorCollector(FlutterError.onError);
  FlutterError.onError = collector.record;
  return collector;
}

void _expectNoOverflowOrErrors(_ErrorCollector errors, String contextLabel) {
  final overflowErrors = errors.items
      .where((entry) => entry.isOverflow)
      .map((entry) => entry.summary)
      .toList();
  final allErrors = errors.items.map((entry) => entry.summary).toList();

  expect(
    overflowErrors,
    isEmpty,
    reason: 'Overflow detectado no Claro ($contextLabel):\n'
        '${overflowErrors.join('\n---\n')}',
  );
  expect(
    allErrors,
    isEmpty,
    reason: 'Erro de widget/layout detectado no Claro ($contextLabel):\n'
        '${allErrors.join('\n---\n')}',
  );
}

void _configureViewport(WidgetTester tester, Size size) {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1.0;
  addTearDown(() {
    tester.view.resetPhysicalSize();
    tester.view.resetDevicePixelRatio();
  });
}

Widget _buildClaroTestApp({
  required double textScale,
  required Widget home,
}) {
  return MaterialApp(
    debugShowCheckedModeBanner: false,
    theme: TaskFlowTheme.light(),
    builder: (context, child) {
      final mediaQuery = MediaQuery.of(context);
      return MediaQuery(
        data: mediaQuery.copyWith(
          textScaler: TextScaler.linear(textScale),
        ),
        child: child ?? const SizedBox.shrink(),
      );
    },
    home: home,
  );
}

String _currentPhotoViewSourceUrl(WidgetTester tester) {
  final photoView = tester.widget<PhotoView>(find.byType(PhotoView));
  final provider = photoView.imageProvider;
  expect(provider, isA<_LocalTestImageProvider>());
  return (provider! as _LocalTestImageProvider).sourceUrl;
}

Future<void> _ensureReachableByGesture(
  WidgetTester tester,
  Finder target, {
  required _ClaroViewport viewport,
  required ScrollController pageScrollController,
}) async {
  if (!viewport.expectScrollablePage) {
    await tester.ensureVisible(target);
    await tester.pumpAndSettle();
    return;
  }

  for (var attempt = 0; attempt < 10; attempt++) {
    if (target.evaluate().isNotEmpty) {
      final rect = tester.getRect(target.first);
      final isTallContainer = rect.height >= viewport.size.height - 32;
      if (isTallContainer) {
        if (rect.top < viewport.size.height - 24 && rect.bottom > 24) {
          return;
        }
      } else if (rect.top >= 12 && rect.bottom <= viewport.size.height - 12) {
        return;
      }
      if (rect.top < 12) {
        await tester.dragFrom(
          const Offset(4, 140),
          const Offset(0, 260),
        );
        await tester.pumpAndSettle();
        continue;
      }
    }

    if (!pageScrollController.hasClients) {
      break;
    }
    final before = pageScrollController.offset;
    await tester.dragFrom(
      Offset(4, viewport.size.height - 80),
      const Offset(0, -260),
    );
    await tester.pumpAndSettle();
    if ((pageScrollController.offset - before).abs() < 0.5) {
      break;
    }
  }

  if (target.evaluate().isNotEmpty) {
    await tester.ensureVisible(target.first);
    await tester.pumpAndSettle();
  }
}

Future<void> _dragGalleryPageToStart(
  WidgetTester tester,
  ScrollController pageScrollController,
) async {
  for (var attempt = 0; attempt < 12; attempt++) {
    if (!pageScrollController.hasClients || pageScrollController.offset <= 0) {
      break;
    }
    await tester.dragFrom(
      const Offset(4, 120),
      const Offset(0, 360),
    );
    await tester.pumpAndSettle();
  }
}

Finder _findMediaCardById(String imageId) {
  return find.byWidgetPredicate(
    (widget) => widget is MediaCard && widget.image.id == imageId,
    description: 'MediaCard(image.id == $imageId)',
  );
}

Finder _findAlbumListScrollable() {
  final listViewFinder = find.descendant(
    of: find.byType(AlbumGroupList),
    matching: find.byType(ListView),
  );
  return find
      .descendant(
        of: listViewFinder,
        matching: find.byType(Scrollable),
      )
      .first;
}

Future<void> _revealInAlbumList(
  WidgetTester tester,
  Finder target, {
  required _ClaroViewport viewport,
  required ScrollController pageScrollController,
}) async {
  final albumListFinder = find.byType(AlbumGroupList);
  expect(albumListFinder, findsOneWidget);

  if (viewport.expectScrollablePage && pageScrollController.hasClients) {
    for (var i = 0; i < 10; i++) {
      final rect = tester.getRect(albumListFinder);
      if (rect.top <= 48.0) {
        break;
      }
      final before = pageScrollController.offset;
      await tester.dragFrom(
        Offset(4, viewport.size.height - 80),
        const Offset(0, -260),
      );
      await tester.pumpAndSettle();
      if ((pageScrollController.offset - before).abs() < 0.5) {
        break;
      }
    }
  }

  final albumScrollableFinder = _findAlbumListScrollable();
  final albumPosition =
      tester.state<ScrollableState>(albumScrollableFinder).position;
  final albumRect = tester.getRect(albumListFinder);
  final visibleTop = math.max(albumRect.top, 0.0);
  final visibleBottom = math.min(albumRect.bottom, viewport.size.height);
  final dragX = albumRect.left + 4.0;
  final dragDownStartY = math.max(visibleTop + 40.0, visibleBottom - 60.0);
  final dragUpStartY = math.min(visibleBottom - 40.0, visibleTop + 60.0);

  for (var attempt = 0; attempt < 12; attempt++) {
    if (target.evaluate().isNotEmpty) {
      final rect = tester.getRect(target.first);
      final isTallerThanVisible =
          rect.height >= (visibleBottom - visibleTop) - 24.0;
      if (isTallerThanVisible) {
        if (rect.top < visibleBottom - 48.0 &&
            rect.bottom > visibleTop + 48.0) {
          return;
        }
      } else if (rect.top >= visibleTop + 8.0 &&
          rect.bottom <= visibleBottom - 8.0) {
        return;
      }

      if (rect.top < visibleTop + 8.0) {
        final before = albumPosition.pixels;
        await tester.dragFrom(
          Offset(dragX, dragUpStartY),
          const Offset(0, 180),
        );
        await tester.pumpAndSettle();
        if ((albumPosition.pixels - before).abs() < 0.5) {
          break;
        }
        continue;
      }
    }

    final before = albumPosition.pixels;
    await tester.dragFrom(
      Offset(dragX, dragDownStartY),
      const Offset(0, -180),
    );
    await tester.pumpAndSettle();
    if ((albumPosition.pixels - before).abs() < 0.5) {
      break;
    }
  }
}

Future<void> _scrollAlbumListTo(
  WidgetTester tester, {
  required ScrollController albumScrollController,
  required Finder target,
}) async {
  final albumListFinder = find.byType(AlbumGroupList);
  final albumRect = tester.getRect(albumListFinder);
  final dragX = albumRect.left + 4.0;
  final dragDownStartY = math.max(albumRect.top + 40.0, albumRect.bottom - 60.0);
  final dragUpStartY = math.min(albumRect.bottom - 40.0, albumRect.top + 60.0);

  for (var attempt = 0; attempt < 12; attempt++) {
    if (target.evaluate().isNotEmpty) {
      final rect = tester.getRect(target.first);
      if (rect.top >= albumRect.top + 8.0 &&
          rect.bottom <= albumRect.bottom - 8.0) {
        return;
      }
      if (rect.top < albumRect.top + 8.0) {
        if (!albumScrollController.hasClients ||
            albumScrollController.offset <= 0.0) {
          break;
        }
        final before = albumScrollController.offset;
        await tester.dragFrom(
          Offset(dragX, dragUpStartY),
          const Offset(0, 200),
        );
        await tester.pumpAndSettle();
        if ((albumScrollController.offset - before).abs() < 0.5) {
          break;
        }
        continue;
      }
    }

    if (!albumScrollController.hasClients) {
      break;
    }
    final before = albumScrollController.offset;
    await tester.dragFrom(
      Offset(dragX, dragDownStartY),
      const Offset(0, -200),
    );
    await tester.pumpAndSettle();
    if ((albumScrollController.offset - before).abs() < 0.5) {
      break;
    }
  }
}

Future<void> _revealTextInsideMediaCard(
  WidgetTester tester, {
  required Finder cardFinder,
  required Finder textFinder,
}) async {
  expect(textFinder, findsOneWidget);
  final cardScrollable = find.descendant(
    of: cardFinder,
    matching: find.byType(Scrollable),
  );
  if (cardScrollable.evaluate().isEmpty) {
    return;
  }

  final scrollRect = tester.getRect(cardScrollable.first);
  final position =
      tester.state<ScrollableState>(cardScrollable.first).position;

  for (var attempt = 0; attempt < 10; attempt++) {
    final textRect = tester.getRect(textFinder);
    final isTallerThanViewport = textRect.height >= scrollRect.height - 2.0;
    if (isTallerThanViewport) {
      if (textRect.top >= scrollRect.top - 1.0 &&
          textRect.top < scrollRect.bottom - 24.0) {
        return;
      }
    } else if (textRect.top >= scrollRect.top - 1.0 &&
        textRect.bottom <= scrollRect.bottom + 1.0) {
      return;
    }
    final before = position.pixels;
    final deltaY = textRect.top < scrollRect.top ? 120.0 : -120.0;
    await tester.drag(cardScrollable.first, Offset(0, deltaY));
    await tester.pumpAndSettle();
    if ((position.pixels - before).abs() < 0.5) {
      break;
    }
  }
}

void _expectDescendantWithinCardViewport(
  WidgetTester tester, {
  required Finder cardFinder,
  required Finder targetFinder,
}) {
  final cardScrollable = find.descendant(
    of: cardFinder,
    matching: find.byType(Scrollable),
  );
  final containerRect = cardScrollable.evaluate().isNotEmpty
      ? tester.getRect(cardScrollable.first)
      : tester.getRect(cardFinder);
  final targetRect = tester.getRect(targetFinder);
  expect(targetRect.top, greaterThanOrEqualTo(containerRect.top - 1.0));
  expect(targetRect.bottom, lessThanOrEqualTo(containerRect.bottom + 1.0));
}

class _LocalImageBundle {
  _LocalImageBundle({
    required this.original,
    required this.annotated,
  });

  final ui.Image original;
  final ui.Image annotated;

  ImageProvider<Object> resolve(String url) {
    final uiImage = url == _FakeMediaAlbumsService.annotatedImageUrl
        ? annotated
        : original;
    return _LocalTestImageProvider(
      sourceUrl: url,
      image: uiImage,
    );
  }

  void dispose() {
    original.dispose();
    annotated.dispose();
  }
}

Future<_LocalImageBundle> _createLocalImages(WidgetTester tester) async {
  final bundle = await tester.runAsync<_LocalImageBundle>(() async {
    final original = await _buildSolidLocalImage(const Color(0xFF2563EB));
    final annotated = await _buildSolidLocalImage(const Color(0xFFD97706));
    return _LocalImageBundle(original: original, annotated: annotated);
  });
  return bundle!;
}

Future<ui.Image> _buildSolidLocalImage(Color color) async {
  final recorder = ui.PictureRecorder();
  final canvas = Canvas(recorder);
  canvas.drawRect(
    const Rect.fromLTWH(0, 0, 24, 24),
    Paint()..color = color,
  );
  final picture = recorder.endRecording();
  final image = await picture.toImage(24, 24);
  picture.dispose();
  return image;
}

class _LocalTestImageProvider extends ImageProvider<_LocalTestImageProvider> {
  const _LocalTestImageProvider({
    required this.sourceUrl,
    required this.image,
  });

  final String sourceUrl;
  final ui.Image image;

  @override
  Future<_LocalTestImageProvider> obtainKey(ImageConfiguration configuration) {
    return SynchronousFuture<_LocalTestImageProvider>(this);
  }

  @override
  ImageStreamCompleter loadImage(
    _LocalTestImageProvider key,
    ImageDecoderCallback decode,
  ) {
    return OneFrameImageStreamCompleter(
      SynchronousFuture<ImageInfo>(
        ImageInfo(image: image.clone(), scale: 1.0),
      ),
    );
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is _LocalTestImageProvider && other.sourceUrl == sourceUrl;

  @override
  int get hashCode => sourceUrl.hashCode;
}

class _FakeMediaAlbumsService {
  _FakeMediaAlbumsService({
    this.failNextGalleryLoad = false,
    this.failNextDetailLoad = false,
    List<MediaImage>? customRoomImages,
  }) : _customRoomImages = customRoomImages;

  final List<MediaImage>? _customRoomImages;

  static const String primaryImageId = 'img-claro-001';
  static const String secondaryImageId = 'img-claro-002';
  static const String roomDummyId = 'dummy|loc-norte|2|room-ctrl-01';
  static const String originalImageUrl = 'local://img-claro-001/original.png';
  static const String annotatedImageUrl = 'local://img-claro-001/anotada.png';

  bool failNextGalleryLoad;
  bool failNextDetailLoad;

  int loadGalleryCalls = 0;
  int loadDetailCalls = 0;
  int analysisUsageCheckCalls = 0;
  int deleteImageCalls = 0;
  final List<String> requestedRoomDummyIds = <String>[];

  Completer<List<MediaImage>>? _pendingRoomCompleter;

  final List<Segment> segments = <Segment>[
    _FakeSegment(id: 'seg-eletrica', name: 'Elétrica'),
  ];

  final List<Local> locais = <Local>[
    _FakeLocal(id: 'loc-norte', local: 'Subestação Norte'),
  ];

  final List<Room> rooms = <Room>[
    _FakeRoom(id: 'room-ctrl-01', name: 'Sala de Controle 01'),
  ];

  final List<StatusAlbum> statusAlbums = <StatusAlbum>[
    _FakeStatusAlbum(id: 'st-pendente', nome: 'Pendente'),
  ];

  List<MediaImage> get roomImages =>
      _customRoomImages ??
      <MediaImage>[
        _FakeMediaImage(
          id: primaryImageId,
          title: 'Inspeção Quadro Principal',
          description:
              'Registro fictício para validação de layout e gestos no tema Claro.',
          filePath: 'fake/subestacao_norte/quadro_principal.png',
          fileUrl: originalImageUrl,
          annotatedFileUrl: annotatedImageUrl,
          tags: const <String>['inspecao', 'claro'],
          createdAt: DateTime(2026, 3, 15, 10, 30),
          updatedAt: DateTime(2026, 3, 15, 11, 45),
          regionalName: 'Regional Norte',
          divisaoName: 'Divisão Manutenção',
          segmentName: 'Elétrica',
          localName: 'Subestação Norte',
          roomName: 'Sala de Controle 01',
          creatorName: 'Ana Operadora',
          annotatorName: 'Bruno Técnico',
          hierarchyPath: 'Subestação Norte • Sala de Controle 01',
        ),
        _FakeMediaImage(
          id: secondaryImageId,
          title: 'Verificação Painel Auxiliar',
          description: 'Segunda evidência fictícia na mesma sala.',
          filePath: 'fake/subestacao_norte/painel_auxiliar.png',
          fileUrl: 'local://img-claro-002/original.png',
          annotatedFileUrl: null,
          tags: const <String>['painel', 'rotina'],
          createdAt: DateTime(2026, 3, 15, 12, 0),
          updatedAt: DateTime(2026, 3, 15, 12, 15),
          regionalName: 'Regional Norte',
          divisaoName: 'Divisão Manutenção',
          segmentName: 'Elétrica',
          localName: 'Subestação Norte',
          roomName: 'Sala de Controle 01',
          creatorName: 'Carlos Inspetor',
          annotatorName: null,
          hierarchyPath: 'Subestação Norte • Sala de Controle 01',
        ),
      ];

  MediaImage get roomPlaceholder => _FakeMediaImage(
        id: roomDummyId,
        title: 'Placeholder Sala',
        filePath: '',
        tags: const <String>[],
        createdAt: DateTime(2026, 3, 15, 10, 0),
        updatedAt: DateTime(2026, 3, 15, 10, 0),
        localName: 'Subestação Norte',
        roomName: 'Sala de Controle 01',
        hierarchyPath: 'Subestação Norte • Sala de Controle 01',
      );

  Future<List<MediaImage>> loadGallery() async {
    loadGalleryCalls++;
    if (failNextGalleryLoad) {
      failNextGalleryLoad = false;
      throw Exception('Falha temporária simulada ao carregar galeria.');
    }
    return roomImages;
  }

  Future<List<MediaImage>> loadRoomImages(String dummyId) {
    requestedRoomDummyIds.add(dummyId);
    _pendingRoomCompleter = Completer<List<MediaImage>>();
    return _pendingRoomCompleter!.future;
  }

  void completePendingRoomLoad() {
    final completer = _pendingRoomCompleter;
    if (completer != null && !completer.isCompleted) {
      completer.complete(roomImages);
    }
  }

  Future<MediaImage?> loadImageById(String imageId) async {
    loadDetailCalls++;
    if (failNextDetailLoad) {
      failNextDetailLoad = false;
      throw Exception('Falha temporária simulada ao carregar foto.');
    }
    return roomImages.firstWhere(
      (img) => img.id == imageId,
      orElse: () => roomImages.first,
    );
  }

  Future<List<Map<String, dynamic>>> checkAnalysisUsage(String imageId) async {
    analysisUsageCheckCalls++;
    return const <Map<String, dynamic>>[];
  }

  Future<void> deleteImage(MediaImage image) async {
    deleteImageCalls++;
  }
}

/// Harness de galeria que espelha a estrutura responsiva da
/// [MediaAlbumsGalleryPage] com os widgets reais ([TFPageHeader], [FilterBar],
/// [AlbumGroupList], [MediaCard], [TFEmptyState], [TFLoading]) e navega para o
/// [DetailPage] real usando serviços fictícios e imagens locais injetadas.
class _ClaroGalleryHarness extends StatefulWidget {
  const _ClaroGalleryHarness({
    required this.service,
    required this.localImages,
    required this.pageScrollController,
  });

  final _FakeMediaAlbumsService service;
  final _LocalImageBundle localImages;
  final ScrollController pageScrollController;

  @override
  State<_ClaroGalleryHarness> createState() => _ClaroGalleryHarnessState();
}

class _ClaroGalleryHarnessState extends State<_ClaroGalleryHarness> {
  final ScrollController _collectionScrollController = ScrollController();
  final TextEditingController _searchController = TextEditingController();

  List<MediaImage> _images = <MediaImage>[];
  Map<String, List<MediaImage>> _groupedImages = <String, List<MediaImage>>{};
  bool _isLoading = false;
  bool _isLoadingRoom = false;
  String? _error;

  String _searchQuery = '';
  String? _selectedSegmentId;
  String? _selectedLocalId;
  String? _selectedRoomId;
  MediaImageStatus? _selectedStatus;
  String? _selectedStatusAlbumId;
  int _viewModeIndex = 0;

  @override
  void initState() {
    super.initState();
    _loadGallery();
  }

  @override
  void dispose() {
    _searchController.dispose();
    _collectionScrollController.dispose();
    super.dispose();
  }

  Future<void> _loadGallery() async {
    setState(() {
      _isLoading = true;
      _error = null;
    });

    try {
      final loaded = await widget.service.loadGallery();
      if (!mounted) return;
      setState(() {
        _images = loaded;
        _groupedImages = <String, List<MediaImage>>{
          'Subestação Norte': <MediaImage>[widget.service.roomPlaceholder],
        };
        _isLoading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e.toString();
        _isLoading = false;
      });
    }
  }

  Future<void> _loadRoomImages(String dummyId) async {
    setState(() => _isLoadingRoom = true);
    try {
      final loaded = await widget.service.loadRoomImages(dummyId);
      if (!mounted) return;
      setState(() {
        _groupedImages = <String, List<MediaImage>>{
          'Subestação Norte': loaded,
        };
        _isLoadingRoom = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() => _isLoadingRoom = false);
    }
  }

  void _openDetail(MediaImage image) {
    Navigator.of(context)
        .push(
          MaterialPageRoute<bool>(
            builder: (context) => DetailPage(
              imageId: image.id,
              loadImageOverride: widget.service.loadImageById,
              checkAnalysisUsageOverride: widget.service.checkAnalysisUsage,
              deleteImageOverride: widget.service.deleteImage,
              imageProviderBuilder: widget.localImages.resolve,
              onShare: () {},
              onAnnotate: () {},
              onEdit: () {},
              onDownload: () {},
            ),
          ),
        )
        .then((_) {
          if (mounted) {
            _loadGallery();
          }
        });
  }

  void _clearFilters() {
    setState(() {
      _searchQuery = '';
      _searchController.clear();
      _selectedSegmentId = null;
      _selectedLocalId = null;
      _selectedRoomId = null;
      _selectedStatus = null;
      _selectedStatusAlbumId = null;
    });
  }

  int _getCrossAxisCount(double width) {
    if (width >= TFBreakpoints.lg) return 4;
    if (width >= TFBreakpoints.md) return 3;
    if (width >= TFBreakpoints.sm) return 2;
    return 1;
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.tfColors;
    final spacing = context.tfSpacing;
    final textScale = MediaQuery.textScalerOf(context).scale(14.0) / 14.0;

    return Scaffold(
      backgroundColor: colors.background,
      body: SafeArea(
        child: LayoutBuilder(
          builder: (context, constraints) {
            final maxHeight = constraints.hasBoundedHeight
                ? constraints.maxHeight
                : MediaQuery.sizeOf(context).height;
            final isMobile = constraints.maxWidth < TFBreakpoints.sm ||
                TFBreakpoints.isMobile(context);
            final isCompactWidth = constraints.maxWidth < TFBreakpoints.xs;
            final useCompactHeader = isMobile ||
                (constraints.maxWidth < TFBreakpoints.md && textScale > 1.25);
            final useScrollablePage = maxHeight < 560.0 ||
                (isMobile && textScale > 1.15) ||
                (maxHeight < 720.0 && textScale > 1.25);

            final header = _buildHeader(
              context,
              useCompactHeader: useCompactHeader,
            );
            final filterBar = _buildFilterBar(
              showInlineRefresh: !isCompactWidth,
            );

            if (useScrollablePage) {
              final hasCollectionContent =
                  _error == null && !(_isLoading && _images.isEmpty);
              final collectionHeight = math.max(maxHeight - spacing.lg, 360.0);

              return CustomScrollView(
                key: const Key('gallery_page_scroll'),
                controller: widget.pageScrollController,
                primary: false,
                physics: const ClampingScrollPhysics(),
                slivers: [
                  SliverToBoxAdapter(
                    child: Padding(
                      padding: EdgeInsets.fromLTRB(
                        spacing.md,
                        spacing.sm,
                        spacing.md,
                        0,
                      ),
                      child: header,
                    ),
                  ),
                  SliverToBoxAdapter(
                    child: Padding(
                      padding: EdgeInsets.symmetric(
                        horizontal: spacing.md,
                        vertical: spacing.xs,
                      ),
                      child: filterBar,
                    ),
                  ),
                  SliverToBoxAdapter(
                    child: Padding(
                      padding: EdgeInsets.fromLTRB(
                        spacing.md,
                        spacing.xs,
                        spacing.md,
                        spacing.lg,
                      ),
                      child: hasCollectionContent
                          ? SizedBox(
                              height: collectionHeight,
                              child: _buildContent(context),
                            )
                          : PrimaryScrollController.none(
                              child: _buildContent(context),
                            ),
                    ),
                  ),
                ],
              );
            }

            return Column(
              children: [
                Padding(
                  padding: EdgeInsets.fromLTRB(
                    spacing.md,
                    spacing.sm,
                    spacing.md,
                    0,
                  ),
                  child: header,
                ),
                Padding(
                  padding: EdgeInsets.symmetric(
                    horizontal: spacing.md,
                    vertical: spacing.xs,
                  ),
                  child: filterBar,
                ),
                Expanded(
                  child: Padding(
                    padding: EdgeInsets.symmetric(horizontal: spacing.md),
                    child: _buildContent(context),
                  ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }

  Widget _buildHeader(
    BuildContext context, {
    required bool useCompactHeader,
  }) {
    final colors = context.tfColors;
    final spacing = context.tfSpacing;
    final typography = context.tfTypography;
    const subtitle = 'Organização e arquivo visual das operações.';

    final primaryAction = TFButton(
      label: 'Adicionar Fotos',
      leadingIcon: TFIcons.add,
      allowMultiline: true,
      onPressed: () {},
    );
    final statusAction = TFButton(
      label: 'Status',
      variant: TFButtonVariant.secondary,
      leadingIcon: Icons.tune_rounded,
      allowMultiline: true,
      onPressed: () {},
    );
    final refreshAction = TFIconButton(
      icon: TFIcons.refresh,
      tooltip: 'Atualizar Galeria',
      variant: TFIconButtonVariant.subtle,
      onPressed: _loadGallery,
    );

    if (useCompactHeader) {
      return Padding(
        padding: EdgeInsets.only(bottom: spacing.sm),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              'Álbuns de Mídia & Evidências',
              style: typography.pageTitle.copyWith(color: colors.textPrimary),
            ),
            SizedBox(height: spacing.xxs),
            Text(
              subtitle,
              style: typography.bodyMedium.copyWith(
                color: colors.textSecondary,
              ),
            ),
            SizedBox(height: spacing.sm),
            Wrap(
              spacing: spacing.sm,
              runSpacing: spacing.sm,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                primaryAction,
                statusAction,
                refreshAction,
              ],
            ),
          ],
        ),
      );
    }

    return TFPageHeader(
      title: 'Álbuns de Mídia & Evidências',
      subtitle: subtitle,
      primaryAction: primaryAction,
      secondaryActions: [
        statusAction,
        refreshAction,
      ],
    );
  }

  Widget _buildFilterBar({required bool showInlineRefresh}) {
    return FilterBar(
      searchQuery: _searchQuery,
      searchController: _searchController,
      onSearchChanged: (value) => setState(() => _searchQuery = value),
      segments: widget.service.segments,
      locais: widget.service.locais,
      rooms: widget.service.rooms,
      selectedSegmentId: _selectedSegmentId,
      selectedLocalId: _selectedLocalId,
      selectedRoomId: _selectedRoomId,
      selectedStatus: _selectedStatus,
      selectedStatusAlbumId: _selectedStatusAlbumId,
      statusAlbums: widget.service.statusAlbums,
      onSegmentChanged: (v) => setState(() => _selectedSegmentId = v),
      onLocalChanged: (v) => setState(() => _selectedLocalId = v),
      onRoomChanged: (v) => setState(() => _selectedRoomId = v),
      onStatusChanged: (v) => setState(() => _selectedStatus = v),
      onStatusAlbumIdChanged: (v) => setState(() => _selectedStatusAlbumId = v),
      onClearFilters: _clearFilters,
      onRefresh: showInlineRefresh ? _loadGallery : null,
      viewModeIndex: _viewModeIndex,
      onViewModeChanged: (mode) {
        if (_viewModeIndex != mode) {
          setState(() => _viewModeIndex = mode);
          if (mode == 0) {
            _loadGallery();
          }
        }
      },
      currentResults: _images.length,
      totalResults: _images.length,
    );
  }

  Widget _buildContent(BuildContext context) {
    if (_error != null) {
      return Center(
        child: TFEmptyState(
          title: 'Erro ao carregar galeria',
          description: _error!,
          icon: TFIcons.warning,
          action: TFButton(
            label: 'Tentar Novamente',
            leadingIcon: TFIcons.refresh,
            allowMultiline: true,
            onPressed: _loadGallery,
          ),
        ),
      );
    }

    if (_isLoading && _images.isEmpty) {
      return const Center(
        child: TFLoading(message: 'Carregando álbuns e imagens...'),
      );
    }

    if (_viewModeIndex == 0) {
      final spacing = context.tfSpacing;
      return LayoutBuilder(
        key: const Key('gallery_grid_geral'),
        builder: (context, constraints) {
          final crossCount = _getCrossAxisCount(constraints.maxWidth);
          final itemWidth =
              (constraints.maxWidth - (crossCount - 1) * spacing.xs) /
                  crossCount;
          return ListView(
            controller: _collectionScrollController,
            padding: EdgeInsets.symmetric(vertical: spacing.xs),
            children: [
              Wrap(
                spacing: spacing.xs,
                runSpacing: spacing.xs,
                children: _images
                    .map(
                      (img) => SizedBox(
                        width: itemWidth,
                        height: itemWidth * 1.15,
                        child: MediaCard(
                          image: img,
                          onTap: () => _openDetail(img),
                        ),
                      ),
                    )
                    .toList(),
              ),
            ],
          );
        },
      );
    }

    return AlbumGroupList(
      groupedImages: _groupedImages,
      onImageTap: _openDetail,
      scrollController: _collectionScrollController,
      onLoadRoomImages: _loadRoomImages,
      isLoading: _isLoading,
      isLoadingRoom: _isLoadingRoom,
    );
  }
}

class _FakeMediaImage implements MediaImage {
  _FakeMediaImage({
    required this.id,
    required this.title,
    this.description,
    required this.filePath,
    this.fileUrl,
    this.annotatedFileUrl,
    required this.tags,
    required this.createdAt,
    required this.updatedAt,
    this.regionalName,
    this.divisaoName,
    this.segmentName,
    this.localName,
    this.roomName,
    this.creatorName,
    this.annotatorName,
    this.hierarchyPath = '',
  });

  @override
  final String id;

  @override
  final String title;

  @override
  final String? description;

  @override
  final String filePath;

  @override
  final String? fileUrl;

  @override
  final String? annotatedFileUrl;

  /// Mantido nulo para evitar chamadas de rede via CachedNetworkImage no
  /// MediaCard; no DetailPage real, a imagem local é injetada via
  /// `imageProviderBuilder` usando `annotatedFileUrl` e `fileUrl`.
  @override
  String? get displayUrl => null;

  @override
  MediaImageStatus get status => MediaImageStatus.values.first;

  @override
  StatusAlbum? get statusAlbum => null;

  @override
  final List<String> tags;

  @override
  final DateTime createdAt;

  @override
  final DateTime updatedAt;

  @override
  final String? regionalName;

  @override
  final String? divisaoName;

  @override
  final String? segmentName;

  @override
  final String? localName;

  @override
  final String? roomName;

  @override
  final String? creatorName;

  @override
  final String? annotatorName;

  @override
  final String hierarchyPath;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _FakeSegment implements Segment {
  _FakeSegment({required this.id, required this.name});

  @override
  final String id;

  @override
  final String name;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _FakeLocal implements Local {
  _FakeLocal({required this.id, required this.local});

  @override
  final String id;

  @override
  final String local;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _FakeRoom implements Room {
  _FakeRoom({required this.id, required this.name});

  @override
  final String id;

  @override
  final String name;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _FakeStatusAlbum implements StatusAlbum {
  _FakeStatusAlbum({required this.id, required this.nome});

  @override
  final String id;

  @override
  final String nome;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}
