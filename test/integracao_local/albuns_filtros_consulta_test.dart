import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:task2026/design_system/taskflow_design_system.dart';
import 'package:task2026/features/media_albums/application/controllers/gallery_controller.dart';
import 'package:task2026/features/media_albums/data/models/media_image.dart';
import 'package:task2026/features/media_albums/data/repositories/supabase_media_repository.dart';
import 'package:task2026/features/media_albums/presentation/widgets/album_group_list.dart';

import 'captura_r3.dart';

typedef _Consulta = ({
  int page,
  String? termo,
  String? local,
  String? sala,
  String? statusAlbum,
});

class _RepositorioFicticio implements SupabaseMediaRepository {
  final consultas = <_Consulta>[];
  final fotos = <MediaImage>[
    _foto('rele', 'Proteção do relé', 'Subestação Alfa', 'Sala de Proteção'),
    _foto('bateria', 'Ensaio de bateria', 'Subestação Beta', 'Sala de Comando'),
  ];
  Future<Map<String, dynamic>> Function(_Consulta)? resposta;
  Future<List<Map<String, String?>>> Function()? pastas;
  int consultasDePastas = 0;

  static MediaImage _foto(String id, String nome, String local, String sala) {
    return MediaImage(
      id: id,
      title: nome,
      localName: local,
      roomName: sala,
      filePath: '',
      createdBy: 'Pessoa fictícia',
      createdAt: DateTime(2026, 12),
      updatedAt: DateTime(2026, 12),
    );
  }

  Map<String, dynamic> comFotos(List<MediaImage> fotos, {int? total}) => {
    'images': fotos,
    'total': total ?? fotos.length,
  };

  @override
  Future<List<Map<String, String?>>> getAvailableAlbumFolders({
    List<String>? userSegmentoIds,
    List<String>? userRegionalIds,
    List<String>? userDivisaoIds,
  }) async {
    consultasDePastas++;
    return pastas?.call() ??
        Future.value([
          {
            'local_id': 'alfa',
            'local_name': 'Subestação Alfa',
            'room_id': 'protecao',
            'room_name': 'Sala de Proteção',
            'count': '1',
          },
          {
            'local_id': 'beta',
            'local_name': 'Subestação Beta',
            'room_id': 'comando',
            'room_name': 'Sala de Comando',
            'count': '1',
          },
        ]);
  }

  @override
  Future<Map<String, dynamic>> getMediaImages({
    int page = 0,
    int pageSize = 20,
    String? searchQuery,
    String? segmentId,
    String? localId,
    String? equipmentId,
    List<String>? equipmentIds,
    String? roomId,
    MediaImageStatus? status,
    String? statusAlbumId,
    String? orderBy,
    bool descending = true,
    List<String>? userRegionalIds,
    List<String>? userDivisaoIds,
    List<String>? userSegmentoIds,
  }) async {
    final consulta = (
      page: page,
      termo: searchQuery,
      local: localId,
      sala: roomId,
      statusAlbum: statusAlbumId,
    );
    consultas.add(consulta);
    if (resposta != null) return resposta!(consulta);
    final termo = searchQuery?.toLowerCase() ?? '';
    return comFotos(
      fotos.where((foto) => foto.title.toLowerCase().contains(termo)).toList(),
    );
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() async {
    SharedPreferences.setMockInitialValues({});
    await Supabase.initialize(
      url: 'http://127.0.0.1:9',
      anonKey: 'albuns-fixture-local',
      authOptions: const FlutterAuthClientOptions(
        autoRefreshToken: false,
        detectSessionInUri: false,
        localStorage: EmptyLocalStorage(),
      ),
      httpClient: MockClient(
        (_) async => throw StateError('Rede bloqueada no teste'),
      ),
    );
  });

  for (final tamanho in [const Size(1440, 900), const Size(390, 844)]) {
    testWidgets(
      'Pastas mostra apenas a busca e restaura o catálogo em ${tamanho.width.toInt()} px',
      (tester) async {
        tester.view.physicalSize = tamanho;
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.reset);
        await prepararCapturaR3(tester);
        final repositorio = _RepositorioFicticio();
        final controller = GalleryController(repository: repositorio);
        addTearDown(controller.dispose);
        controller.setViewMode(1);
        final tema = TaskFlowTheme.light();
        await tester.pumpWidget(
          MaterialApp(
            debugShowCheckedModeBanner: false,
            theme: const bool.fromEnvironment('TASKFLOW_CAPTURAS_R3')
                ? tema.copyWith(
                    textTheme: tema.textTheme.apply(fontFamily: 'Roboto'),
                  )
                : tema,
            home: Scaffold(
              body: Column(
                children: [
                  Padding(
                    padding: const EdgeInsets.all(12),
                    child: TextField(
                      onChanged: controller.setSearchQuery,
                      decoration: const InputDecoration(
                        labelText: 'Buscar fotos',
                      ),
                    ),
                  ),
                  Expanded(
                    child: ListenableBuilder(
                      listenable: controller,
                      builder: (context, child) => controller.isLoading
                          ? const TFLoading(
                              message: 'Carregando álbuns e imagens...',
                            )
                          : AlbumGroupList(
                              groupedImages: controller
                                  .getGroupedImagesByLocal(),
                              onImageTap: (_) {},
                            ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(find.text('Subestação Beta'), findsOneWidget);
        expect(repositorio.consultas, isEmpty);

        await tester.enterText(find.byType(TextField), 'relé');
        await tester.pump();
        expect(controller.totalImages, isNull);
        expect(find.text('Subestação Beta'), findsNothing);
        await tester.pump(const Duration(milliseconds: 351));
        await tester.pumpAndSettle();
        expect(repositorio.consultas.single.termo, 'relé');
        expect(controller.totalImages, 1);
        expect(find.text('Subestação Alfa'), findsOneWidget);
        expect(find.text('Subestação Beta'), findsNothing);
        await tester.tap(find.text('Subestação Alfa'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Sala de Proteção'));
        await tester.pumpAndSettle();
        expect(find.text('Proteção do relé'), findsOneWidget);
        await capturarR3(tester, 'albuns-busca-em-pastas', pasta: 'r12');

        await tester.enterText(find.byType(TextField), 'sem registro');
        await tester.pump(const Duration(milliseconds: 351));
        await tester.pumpAndSettle();
        expect(find.text('Nenhum álbum encontrado'), findsOneWidget);
        expect(controller.totalImages, 0);

        await tester.enterText(find.byType(TextField), '');
        await tester.pump(const Duration(milliseconds: 351));
        await tester.pumpAndSettle();
        expect(find.text('Subestação Beta'), findsOneWidget);
        expect(repositorio.consultasDePastas, 2);
        expect(tester.takeException(), isNull);
      },
    );
  }

  testWidgets(
    'troca rápida de busca, status e modo conserva apenas a resposta atual',
    (tester) async {
      final repositorio = _RepositorioFicticio();
      final controller = GalleryController(repository: repositorio);
      addTearDown(controller.dispose);
      final antiga = Completer<Map<String, dynamic>>();
      final atual = Completer<Map<String, dynamic>>();
      repositorio.resposta = (consulta) =>
          consulta.termo == 'relé' ? antiga.future : atual.future;

      controller.setViewMode(1);
      await tester.pump();
      controller.setSearchQuery('relé');
      await tester.pump(const Duration(milliseconds: 351));
      controller.setSearchQuery('bateria');
      controller.setStatusAlbumId('vigente');
      controller.setViewMode(0);
      await tester.pump();
      expect(controller.isLoading, isTrue);
      expect(controller.totalImages, isNull);
      expect(repositorio.consultas, hasLength(2));
      expect(repositorio.consultas.last.termo, 'bateria');
      expect(repositorio.consultas.last.statusAlbum, 'vigente');
      antiga.completeError(StateError('erro obsoleto'));
      await tester.pump();
      expect(controller.isLoading, isTrue);
      expect(controller.error, isNull);

      atual.complete(repositorio.comFotos([repositorio.fotos[1]]));
      await tester.pump();
      expect(controller.images.map((foto) => foto.id), ['bateria']);
      expect(controller.isLoading, isFalse);
      expect(controller.totalImages, 1);
    },
  );

  testWidgets('Pastas com filtro conserva paginação ao alternar para Galeria', (
    tester,
  ) async {
    final repositorio = _RepositorioFicticio();
    final controller = GalleryController(repository: repositorio);
    addTearDown(controller.dispose);
    repositorio.resposta = (consulta) async => repositorio.comFotos([
      repositorio.fotos[consulta.page],
    ], total: repositorio.fotos.length);

    controller.setViewMode(1);
    await tester.pump();
    controller.setStatusAlbumId('vigente');
    await tester.pump();
    expect(controller.hasMore, isTrue);
    expect(controller.getGroupedImagesByLocal().keys, ['Subestação Alfa']);
    expect(repositorio.consultasDePastas, 1);

    controller.setViewMode(0);
    await tester.pump();
    expect(repositorio.consultas, hasLength(1));
    await controller.loadMore();
    expect(repositorio.consultas.map((consulta) => consulta.page), [0, 1]);
    expect(repositorio.consultas.map((consulta) => consulta.statusAlbum), [
      'vigente',
      'vigente',
    ]);
    expect(controller.getGroupedImagesByLocal().keys, [
      'Subestação Alfa',
      'Subestação Beta',
    ]);
    expect(controller.hasMore, isFalse);
  });

  testWidgets(
    'despreza uma resposta de sala depois que Galeria se torna ativa',
    (tester) async {
      final repositorio = _RepositorioFicticio();
      final controller = GalleryController(repository: repositorio);
      addTearDown(controller.dispose);
      final sala = Completer<Map<String, dynamic>>();
      repositorio.resposta = (consulta) async => consulta.sala != null
          ? sala.future
          : repositorio.comFotos([repositorio.fotos[1]]);

      controller.setViewMode(1);
      await tester.pump();
      final token = controller
          .getGroupedImagesByLocal()['Subestação Alfa']!
          .single
          .id;
      final consulta = controller.loadImagesForRoom(token);
      expect(controller.isLoadingRoom, isTrue);
      controller.setViewMode(0);
      await tester.pump();
      expect(controller.images.map((foto) => foto.id), ['bateria']);

      sala.complete(repositorio.comFotos([repositorio.fotos[0]]));
      await consulta;
      expect(controller.images.map((foto) => foto.id), ['bateria']);
      expect(controller.isLoadingRoom, isFalse);
    },
  );
}
