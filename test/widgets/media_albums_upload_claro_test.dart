import 'dart:async';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image_picker/image_picker.dart';
import 'package:task2026/design_system/taskflow_design_system.dart';
import 'package:task2026/features/media_albums/application/controllers/upload_controller.dart';
import 'package:task2026/features/media_albums/data/models/media_image.dart';
import 'package:task2026/features/media_albums/data/models/room.dart';
import 'package:task2026/features/media_albums/data/models/segment.dart';
import 'package:task2026/features/media_albums/data/models/status_album.dart';
import 'package:task2026/features/media_albums/presentation/pages/upload_page.dart';
import 'package:task2026/features/media_albums/presentation/widgets/status_badge.dart';
import 'package:task2026/models/divisao.dart';
import 'package:task2026/models/local.dart';
import 'package:task2026/models/regional.dart';

final Uint8List _kFixturePngBytes = Uint8List.fromList(const <int>[
  0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A,
  0x00, 0x00, 0x00, 0x0D, 0x49, 0x48, 0x44, 0x52,
  0x00, 0x00, 0x00, 0x01, 0x00, 0x00, 0x00, 0x01,
  0x08, 0x06, 0x00, 0x00, 0x00, 0x1F, 0x15, 0xC4, 0x89,
  0x00, 0x00, 0x00, 0x0A, 0x49, 0x44, 0x41, 0x54,
  0x78, 0x9C, 0x63, 0x00, 0x01, 0x00, 0x00, 0x05, 0x00, 0x01,
  0x0D, 0x0A, 0x2D, 0xB4,
  0x00, 0x00, 0x00, 0x00, 0x49, 0x45, 0x4E, 0x44,
  0xAE, 0x42, 0x60, 0x82,
]);

const String _kLongLocalName =
    'Subestação Principal Norte — Pátio 230kV e Barramento Auxiliar';
const String _kLongRoomName =
    'Sala de Relés, Proteção Digital e Telecontrole — Ala Norte';
const String _kLongStatusName =
    'Aguardando Validação Técnica Especializada de Engenharia';

XFile _makeFixtureImage(String name) {
  return XFile.fromData(
    _kFixturePngBytes,
    name: name,
    mimeType: 'image/png',
  );
}

UploadReferencesData _buildLocalReferences() {
  final timestamp = DateTime(2026, 3, 15, 9, 30);
  return UploadReferencesData(
    regionais: [
      Regional(
        id: 'reg-1',
        regional: 'Reg. Sul',
        divisao: 'Div. Ops',
        empresa: 'TaskFlow',
      ),
      Regional(
        id: 'reg-2',
        regional: 'Reg. Norte',
        divisao: 'Div. Manut',
        empresa: 'TaskFlow',
      ),
    ],
    divisoes: [
      Divisao(
        id: 'div-1',
        divisao: 'Div. Ops',
        regionalId: 'reg-1',
        regional: 'Reg. Sul',
        segmentoIds: ['seg-1', 'seg-2'],
      ),
      Divisao(
        id: 'div-2',
        divisao: 'Div. Manut',
        regionalId: 'reg-1',
        regional: 'Reg. Sul',
        segmentoIds: ['seg-2'],
      ),
      Divisao(
        id: 'div-3',
        divisao: 'Div. Norte',
        regionalId: 'reg-2',
        regional: 'Reg. Norte',
        segmentoIds: ['seg-1'],
      ),
    ],
    segments: [
      Segment(
        id: 'seg-1',
        name: 'Transmissão',
        createdAt: timestamp,
        updatedAt: timestamp,
      ),
      Segment(
        id: 'seg-2',
        name: 'Subestações',
        createdAt: timestamp,
        updatedAt: timestamp,
      ),
    ],
    locais: [
      Local(
        id: 'loc-1',
        local: _kLongLocalName,
        descricao: 'Unidade estratégica 230kV',
        localInstalacaoSap: 'BR-SE-230KV-01',
      ),
      Local(
        id: 'loc-2',
        local: 'Usina Hidrelétrica Leste',
        descricao: 'Setor de geração principal',
        localInstalacaoSap: 'BR-UHE-02',
      ),
    ],
    rooms: [
      Room(
        id: 'room-1',
        equipmentId: 'eq-1',
        name: _kLongRoomName,
        localizacao: 'BR-SE-230KV-01',
      ),
      Room(
        id: 'room-2',
        equipmentId: 'eq-1',
        name: 'Sala de Baterias Auxiliares',
        localizacao: 'BR-SE-230KV-01',
      ),
    ],
  );
}

List<Room> _roomsForLocal(Local local) {
  if (local.id == 'loc-1') {
    return [
      Room(
        id: 'room-1',
        equipmentId: 'eq-1',
        name: _kLongRoomName,
        localizacao: local.localInstalacaoSap,
      ),
      Room(
        id: 'room-2',
        equipmentId: 'eq-1',
        name: 'Sala de Baterias Auxiliares',
        localizacao: local.localInstalacaoSap,
      ),
    ];
  }
  return [
    Room(
      id: 'room-3',
      equipmentId: 'eq-2',
      name: 'Casa de Força — Nível Inferior',
      localizacao: local.localInstalacaoSap,
    ),
  ];
}

List<StatusAlbum> _buildLongStatusAlbums() {
  return [
    StatusAlbum(
      id: 'st-ok',
      nome: 'Aprovado',
      corFundo: '#DCFCE7',
      corTexto: '#15803D',
      ordem: 1,
    ),
    StatusAlbum(
      id: 'st-long',
      nome: _kLongStatusName,
      corFundo: '#FEF3C7',
      corTexto: '#B45309',
      ordem: 2,
    ),
    StatusAlbum(
      id: 'st-alert',
      nome: 'Atenção Crítica',
      corFundo: '#FEE2E2',
      corTexto: '#B91C1C',
      ordem: 3,
    ),
  ];
}

List<StatusAlbum> _buildParityStatusAlbums() {
  return [
    StatusAlbum(
      id: 'st-ok',
      nome: 'OK',
      corFundo: '#DCFCE7',
      corTexto: '#15803D',
      ordem: 1,
    ),
    StatusAlbum(
      id: 'st-alert',
      nome: 'Alerta',
      corFundo: '#FEE2E2',
      corTexto: '#B91C1C',
      ordem: 2,
    ),
  ];
}

class _FakeUploadController extends ChangeNotifier implements UploadController {
  List<XFile> _selectedFiles = [];
  List<UploadProgress> _uploadProgress = [];
  bool _isUploading = false;
  String? _error;

  String? _selectedRegionalId;
  String? _selectedDivisaoId;
  String? _selectedSegmentId;
  String? _selectedLocalId;
  String? _selectedEquipmentId;
  String? _selectedRoomId;
  String _title = '';
  String _description = '';
  List<String> _tags = [];
  MediaImageStatus _status = MediaImageStatus.review;
  String? _statusAlbumId;
  List<StatusAlbum> _statusAlbums = [];
  bool _loadingStatusAlbums = false;

  int galleryPickCalls = 0;
  int cameraPickCalls = 0;
  int uploadAllCalls = 0;
  int _pickCounter = 0;

  List<XFile> Function(int callIndex)? galleryPickerSimulation;
  XFile? Function(int callIndex)? cameraPickerSimulation;
  String? pickErrorToThrow;
  bool uploadReturnValue;
  String? uploadErrorMessage;
  Completer<bool>? uploadCompleter;
  List<StatusAlbum> statusAlbumsFixture;

  _FakeUploadController({
    List<StatusAlbum>? statusAlbumsFixture,
    this.uploadReturnValue = true,
    this.uploadErrorMessage,
    this.uploadCompleter,
    String? initialStatusAlbumId,
    String? initialLocalId,
    String? initialRoomId,
  }) : statusAlbumsFixture = statusAlbumsFixture ?? _buildLongStatusAlbums() {
    _statusAlbumId = initialStatusAlbumId;
    _selectedLocalId = initialLocalId;
    _selectedRoomId = initialRoomId;
  }

  void seedFiles(List<XFile> files) {
    _selectedFiles = List<XFile>.from(files);
    _uploadProgress = _selectedFiles
        .map((f) => UploadProgress(fileName: f.name, progress: 0.0))
        .toList();
    notifyListeners();
  }

  void setUploadingState(
    bool uploading, {
    List<UploadProgress>? progress,
  }) {
    _isUploading = uploading;
    if (progress != null) {
      _uploadProgress = List<UploadProgress>.from(progress);
    }
    notifyListeners();
  }

  @override
  void clearError() {
    _error = null;
    notifyListeners();
  }

  @override
  List<XFile> get selectedFiles => _selectedFiles;

  @override
  List<UploadProgress> get uploadProgress => _uploadProgress;

  @override
  bool get isUploading => _isUploading;

  @override
  String? get error => _error;

  @override
  String? get selectedRegionalId => _selectedRegionalId;

  @override
  String? get selectedDivisaoId => _selectedDivisaoId;

  @override
  String? get selectedSegmentId => _selectedSegmentId;

  @override
  String? get selectedLocalId => _selectedLocalId;

  @override
  String? get selectedEquipmentId => _selectedEquipmentId;

  @override
  String? get selectedRoomId => _selectedRoomId;

  @override
  String get title => _title;

  @override
  String get description => _description;

  @override
  List<String> get tags => _tags;

  @override
  MediaImageStatus get status => _status;

  @override
  String? get statusAlbumId => _statusAlbumId;

  @override
  List<StatusAlbum> get statusAlbums => _statusAlbums;

  @override
  bool get loadingStatusAlbums => _loadingStatusAlbums;

  @override
  Future<void> pickImages({bool fromCamera = false}) async {
    if (pickErrorToThrow != null) {
      _error = pickErrorToThrow;
      notifyListeners();
      throw Exception(pickErrorToThrow);
    }

    _pickCounter++;
    final picked = <XFile>[];
    if (fromCamera) {
      cameraPickCalls++;
      final file = cameraPickerSimulation?.call(cameraPickCalls) ??
          _makeFixtureImage('camera_inspecao_$_pickCounter.png');
      if (file != null) {
        picked.add(file);
      }
    } else {
      galleryPickCalls++;
      final files = galleryPickerSimulation?.call(galleryPickCalls) ??
          [
            _makeFixtureImage('galeria_painel_${_pickCounter}a.png'),
            _makeFixtureImage('galeria_painel_${_pickCounter}b.png'),
          ];
      picked.addAll(files);
    }

    if (picked.isNotEmpty) {
      _selectedFiles = [..._selectedFiles, ...picked];
      _uploadProgress = _selectedFiles
          .map((f) => UploadProgress(fileName: f.name, progress: 0.0))
          .toList();
      _error = null;
      notifyListeners();
    }
  }

  @override
  void removeFile(int index) {
    if (index >= 0 && index < _selectedFiles.length) {
      _selectedFiles.removeAt(index);
      _uploadProgress.removeAt(index);
      notifyListeners();
    }
  }

  @override
  void clearFiles() {
    _selectedFiles.clear();
    _uploadProgress.clear();
    notifyListeners();
  }

  @override
  void setRegionalId(String? regionalId) {
    if (_selectedRegionalId != regionalId) {
      _selectedRegionalId = regionalId;
      _selectedDivisaoId = null;
      _selectedSegmentId = null;
      _selectedLocalId = null;
      _selectedEquipmentId = null;
      _selectedRoomId = null;
      notifyListeners();
    }
  }

  @override
  void setDivisaoId(String? divisaoId) {
    if (_selectedDivisaoId != divisaoId) {
      _selectedDivisaoId = divisaoId;
      _selectedSegmentId = null;
      _selectedLocalId = null;
      _selectedEquipmentId = null;
      _selectedRoomId = null;
      notifyListeners();
    }
  }

  @override
  void setSegmentId(String? segmentId) {
    final prev = _selectedSegmentId;
    _selectedSegmentId = segmentId;
    if (prev != segmentId) {
      _selectedLocalId = null;
      _selectedEquipmentId = null;
      _selectedRoomId = null;
    }
    notifyListeners();
  }

  @override
  void setLocalId(String? localId) {
    final prev = _selectedLocalId;
    _selectedLocalId = localId;
    if (prev != localId) {
      _selectedEquipmentId = null;
      _selectedRoomId = null;
    }
    notifyListeners();
  }

  @override
  void setEquipmentId(String? equipmentId) {
    _selectedEquipmentId = equipmentId;
    notifyListeners();
  }

  @override
  void setRoomId(String? roomId) {
    _selectedRoomId = roomId;
    notifyListeners();
  }

  @override
  void setTitle(String title) {
    _title = title;
    notifyListeners();
  }

  @override
  void setDescription(String description) {
    _description = description;
    notifyListeners();
  }

  @override
  void addTag(String tag) {
    final trimmed = tag.trim();
    if (trimmed.isNotEmpty && !_tags.contains(trimmed)) {
      _tags.add(trimmed);
      notifyListeners();
    }
  }

  @override
  void removeTag(String tag) {
    _tags.remove(tag);
    notifyListeners();
  }

  @override
  void setStatus(MediaImageStatus status) {
    _status = status;
    _statusAlbumId = null;
    notifyListeners();
  }

  @override
  void setStatusAlbumId(String? statusAlbumId) {
    _statusAlbumId = statusAlbumId;
    if (statusAlbumId != null && _statusAlbums.isNotEmpty) {
      final statusAlbum = _statusAlbums.firstWhere(
        (s) => s.id == statusAlbumId,
        orElse: () => _statusAlbums.first,
      );
      final lower = statusAlbum.nome.toLowerCase();
      if (lower.contains('ok') || lower.contains('aprov')) {
        _status = MediaImageStatus.ok;
      } else if (lower.contains('atenção') ||
          lower.contains('atencao') ||
          lower.contains('alerta')) {
        _status = MediaImageStatus.attention;
      } else {
        _status = MediaImageStatus.review;
      }
    }
    notifyListeners();
  }

  @override
  Future<void> loadStatusAlbums() async {
    _loadingStatusAlbums = true;
    notifyListeners();
    _statusAlbums = List<StatusAlbum>.from(statusAlbumsFixture);
    if (_statusAlbumId == null && _statusAlbums.isNotEmpty) {
      _statusAlbumId = _statusAlbums.first.id;
      setStatusAlbumId(_statusAlbumId);
    } else if (_statusAlbumId != null) {
      setStatusAlbumId(_statusAlbumId);
    }
    _loadingStatusAlbums = false;
    notifyListeners();
  }

  @override
  Future<bool> uploadAll() async {
    uploadAllCalls++;
    if (_selectedFiles.isEmpty) {
      _error = 'Nenhuma imagem selecionada';
      notifyListeners();
      return false;
    }
    if (_title.trim().isEmpty) {
      _error = 'O título é obrigatório';
      notifyListeners();
      return false;
    }

    _isUploading = true;
    _error = null;
    _uploadProgress = _selectedFiles
        .map((f) => UploadProgress(fileName: f.name, progress: 0.5))
        .toList();
    notifyListeners();

    final bool result;
    if (uploadCompleter != null) {
      result = await uploadCompleter!.future;
    } else {
      result = uploadReturnValue;
    }

    _isUploading = false;
    if (!result) {
      _error = uploadErrorMessage ?? 'Erro simulado no envio de imagens.';
      notifyListeners();
      return false;
    }

    _uploadProgress = _selectedFiles
        .map(
          (f) => UploadProgress(
            fileName: f.name,
            progress: 1.0,
            isComplete: true,
          ),
        )
        .toList();
    notifyListeners();
    return true;
  }

  @override
  void reset() {
    _selectedFiles.clear();
    _uploadProgress.clear();
    _selectedRegionalId = null;
    _selectedDivisaoId = null;
    _selectedSegmentId = null;
    _selectedLocalId = null;
    _selectedEquipmentId = null;
    _selectedRoomId = null;
    _title = '';
    _description = '';
    _tags = [];
    _status = MediaImageStatus.review;
    _statusAlbumId = _statusAlbums.isNotEmpty ? _statusAlbums.first.id : null;
    _isUploading = false;
    _error = null;
    notifyListeners();
  }
}

void _configureViewport(WidgetTester tester, Size size) {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1.0;
  addTearDown(() {
    tester.view.resetPhysicalSize();
    tester.view.resetDevicePixelRatio();
  });
}

Future<void> _pumpUploadPage(
  WidgetTester tester, {
  required ThemeData theme,
  required Size size,
  required double textScale,
  required _FakeUploadController controller,
  Future<UploadReferencesData> Function()? loadReferencesOverride,
  Future<List<Room>> Function(Local local)? loadRoomsForLocalOverride,
  Future<List<String>> Function(String localInstalacaoSap)?
      loadEquipmentIdsOverride,
  Future<Room> Function(Local local, String roomName)? addRoomOverride,
  bool useRealImageBytesPreview = false,
  bool settle = true,
  void Function(bool? result)? onRoutePopped,
}) async {
  _configureViewport(tester, size);

  Widget buildPage() {
    return UploadPage(
      controller: controller,
      loadReferencesOverride:
          loadReferencesOverride ?? () async => _buildLocalReferences(),
      loadRoomsForLocalOverride:
          loadRoomsForLocalOverride ?? (local) async => _roomsForLocal(local),
      loadEquipmentIdsOverride:
          loadEquipmentIdsOverride ?? (_) async => ['eq-1'],
      addRoomOverride: addRoomOverride ??
          (local, name) async => Room(
                id: 'room-new-${name.hashCode}',
                equipmentId: 'eq-1',
                name: name,
                localizacao: local.localInstalacaoSap ?? local.local,
              ),
      imagePreviewBuilder: useRealImageBytesPreview
          ? null
          : (context, file) => Container(
                key: ValueKey<String>('preview-${file.name}'),
                color: context.tfColors.surfaceSecondary,
                alignment: Alignment.center,
                child: Text(
                  file.name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
      successPopDelay: Duration.zero,
    );
  }

  final Widget home = onRoutePopped != null
      ? _RouteLauncher(
          pageBuilder: buildPage,
          onPopped: onRoutePopped,
        )
      : buildPage();

  await tester.pumpWidget(
    MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: theme,
      builder: (context, child) {
        final mq = MediaQuery.of(context);
        return MediaQuery(
          data: mq.copyWith(textScaler: TextScaler.linear(textScale)),
          child: child!,
        );
      },
      home: home,
    ),
  );

  if (onRoutePopped != null) {
    await tester.tap(find.text('Abrir Upload'));
  }

  if (settle) {
    await tester.pumpAndSettle();
  } else {
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));
  }
}

class _RouteLauncher extends StatelessWidget {
  final Widget Function() pageBuilder;
  final void Function(bool? result) onPopped;

  const _RouteLauncher({
    required this.pageBuilder,
    required this.onPopped,
  });

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Center(
        child: ElevatedButton(
          onPressed: () async {
            final result = await Navigator.of(context).push<bool>(
              MaterialPageRoute(builder: (_) => pageBuilder()),
            );
            onPopped(result);
          },
          child: const Text('Abrir Upload'),
        ),
      ),
    );
  }
}

Finder _textFieldByHint(String hint) {
  return find.byWidgetPredicate(
    (widget) =>
        widget is TextField && widget.decoration?.hintText == hint,
    description: 'TextField with hint "$hint"',
  );
}

Future<void> _scrollAndTap(WidgetTester tester, Finder finder) async {
  await tester.ensureVisible(finder);
  await tester.pumpAndSettle();
  await tester.tap(finder);
  await tester.pumpAndSettle();
}

void main() {
  group('Modernização Claro nas quatro dimensões e leitura preservada', () {
    testWidgets(
      '320x640/200% corrige linha Galeria/Câmera, metadados, bloco de status e preserva ordem',
      (tester) async {
        final controller = _FakeUploadController(
          statusAlbumsFixture: _buildLongStatusAlbums(),
          initialStatusAlbumId: 'st-long',
          initialLocalId: 'loc-1',
          initialRoomId: 'room-1',
        )..seedFiles([_makeFixtureImage('painel_320.png')]);

        await _pumpUploadPage(
          tester,
          theme: TaskFlowTheme.light(),
          size: const Size(320, 640),
          textScale: 2.0,
          controller: controller,
        );

        expect(tester.takeException(), isNull);

        // Galeria e Câmera empilhados sem overflow
        final galeriaRect = tester.getRect(find.text('Galeria'));
        final cameraRect = tester.getRect(find.text('Câmera'));
        expect(cameraRect.top, greaterThan(galeriaRect.bottom));
        expect(galeriaRect.right, lessThanOrEqualTo(320));
        expect(cameraRect.right, lessThanOrEqualTo(320));

        // Ordem vertical preservada: captura -> previews -> título -> hierarquia -> local -> sala -> status -> tags -> ações -> info
        final pickerTop =
            tester.getTopLeft(find.text('Upload de Imagens Técnicas')).dy;
        final previewTop =
            tester.getTopLeft(find.text('1 imagem selecionada')).dy;
        final titleTop = tester.getTopLeft(find.text('Título *')).dy;
        final hierarchyTop =
            tester.getTopLeft(find.text('HIERARQUIA DE ATIVOS')).dy;
        final localTop = tester.getTopLeft(find.text(_kLongLocalName)).dy;
        final salaTop = tester.getTopLeft(find.text(_kLongRoomName)).dy;
        final statusTop = tester.getTopLeft(find.text(_kLongStatusName)).dy;
        final tagsTop = tester.getTopLeft(find.text('Tags')).dy;
        final cancelTop = tester.getTopLeft(find.text('Cancelar')).dy;
        final saveTop = tester.getTopLeft(find.text('Salvar Imagens')).dy;
        final infoTop = tester
            .getTopLeft(
              find.textContaining('Certifique-se de que a iluminação'),
            )
            .dy;

        expect(pickerTop, lessThan(previewTop));
        expect(previewTop, lessThan(titleTop));
        expect(titleTop, lessThan(hierarchyTop));
        expect(hierarchyTop, lessThan(localTop));
        expect(localTop, lessThan(salaTop));
        expect(salaTop, lessThan(statusTop));
        expect(statusTop, lessThan(tagsTop));
        expect(tagsTop, lessThan(cancelTop));
        expect(cancelTop, lessThan(saveTop));
        expect(saveTop, lessThan(infoTop));

        // Local, Sala e Status longo preservam leitura integral (sem ellipsis)
        final localText = tester.widget<Text>(find.text(_kLongLocalName));
        final roomText = tester.widget<Text>(find.text(_kLongRoomName));
        final statusText = tester.widget<Text>(find.text(_kLongStatusName));
        expect(localText.overflow, isNull);
        expect(roomText.overflow, isNull);
        expect(statusText.overflow, isNull);
        expect(statusText.softWrap, isTrue);

        // "+ Nova sala" visível e acessível sem estourar largura
        final addRoomRect = tester.getRect(find.text('+ Nova sala'));
        expect(addRoomRect.right, lessThanOrEqualTo(320));

        // Ações simuladas funcionam em 320x640/200%
        await _scrollAndTap(tester, find.text('Câmera'));
        expect(controller.cameraPickCalls, 1);
        expect(controller.selectedFiles.length, 2);
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      '390x844/160% preserva leitura de status longo, local e sala sem overflow',
      (tester) async {
        final controller = _FakeUploadController(
          statusAlbumsFixture: _buildLongStatusAlbums(),
          initialStatusAlbumId: 'st-long',
          initialLocalId: 'loc-1',
          initialRoomId: 'room-1',
        );

        await _pumpUploadPage(
          tester,
          theme: TaskFlowTheme.light(),
          size: const Size(390, 844),
          textScale: 1.6,
          controller: controller,
        );

        expect(tester.takeException(), isNull);

        final localText = tester.widget<Text>(find.text(_kLongLocalName));
        final roomText = tester.widget<Text>(find.text(_kLongRoomName));
        final statusText = tester.widget<Text>(find.text(_kLongStatusName));
        expect(localText.softWrap, isTrue);
        expect(localText.overflow, isNull);
        expect(roomText.softWrap, isTrue);
        expect(roomText.overflow, isNull);
        expect(statusText.softWrap, isTrue);
        expect(statusText.overflow, isNull);

        await _scrollAndTap(tester, find.text('Galeria'));
        expect(controller.galleryPickCalls, 1);
        expect(controller.selectedFiles.length, 2);
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      '768x900/160% usa coluna única no Claro preservando leitura de status longo, local e sala',
      (tester) async {
        final controller = _FakeUploadController(
          statusAlbumsFixture: _buildLongStatusAlbums(),
          initialStatusAlbumId: 'st-long',
          initialLocalId: 'loc-1',
          initialRoomId: 'room-1',
        );

        await _pumpUploadPage(
          tester,
          theme: TaskFlowTheme.light(),
          size: const Size(768, 900),
          textScale: 1.6,
          controller: controller,
        );

        expect(tester.takeException(), isNull);

        // Coluna única em 768/160%: formulário abaixo do bloco de upload
        final pickerBottom =
            tester.getBottomLeft(find.text('Upload de Imagens Técnicas')).dy;
        final titleTop = tester.getTopLeft(find.text('Título *')).dy;
        expect(titleTop, greaterThan(pickerBottom));

        // Status longo, local e sala sem truncamento
        expect(tester.widget<Text>(find.text(_kLongLocalName)).overflow, isNull);
        expect(tester.widget<Text>(find.text(_kLongRoomName)).overflow, isNull);
        expect(
          tester.widget<Text>(find.text(_kLongStatusName)).overflow,
          isNull,
        );

        // Interação com teclado no título
        final titleField = _textFieldByHint('Identificação da imagem técnica');
        await tester.ensureVisible(titleField);
        await tester.enterText(titleField, 'Termografia barramento 230kV');
        await tester.pumpAndSettle();
        expect(find.text('Termografia barramento 230kV'), findsOneWidget);
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      '1440x900/100% mantém desktop em 2 colunas com leitura integral de status longo, local e sala',
      (tester) async {
        final controller = _FakeUploadController(
          statusAlbumsFixture: _buildLongStatusAlbums(),
          initialStatusAlbumId: 'st-long',
          initialLocalId: 'loc-1',
          initialRoomId: 'room-1',
        );

        await _pumpUploadPage(
          tester,
          theme: TaskFlowTheme.light(),
          size: const Size(1440, 900),
          textScale: 1.0,
          controller: controller,
        );

        expect(tester.takeException(), isNull);

        // Layout em 2 colunas: upload à esquerda, formulário à direita
        final pickerLeft =
            tester.getTopLeft(find.text('Upload de Imagens Técnicas')).dx;
        final titleLeft = tester.getTopLeft(find.text('Título *')).dx;
        expect(titleLeft, greaterThan(pickerLeft + 200));

        // Galeria e Câmera lado a lado
        final galeriaRect = tester.getRect(find.text('Galeria'));
        final cameraRect = tester.getRect(find.text('Câmera'));
        expect((galeriaRect.top - cameraRect.top).abs(), lessThan(8));
        expect(cameraRect.left, greaterThan(galeriaRect.right));

        // Cancelar e Salvar Imagens lado a lado
        final cancelRect = tester.getRect(find.text('Cancelar'));
        final saveRect = tester.getRect(find.text('Salvar Imagens'));
        expect((cancelRect.top - saveRect.top).abs(), lessThan(8));
        expect(saveRect.left, greaterThan(cancelRect.right));

        // Leitura integral de status longo, local e sala
        expect(tester.widget<Text>(find.text(_kLongLocalName)).overflow, isNull);
        expect(tester.widget<Text>(find.text(_kLongRoomName)).overflow, isNull);
        expect(
          tester.widget<Text>(find.text(_kLongStatusName)).overflow,
          isNull,
        );
      },
    );
  });

  group('Fluxos interativos simulados sem acesso a dispositivos reais', () {
    testWidgets(
      'seleção simulada via Galeria/Câmera, preview em memória e remoção de imagens',
      (tester) async {
        final controller = _FakeUploadController(
          statusAlbumsFixture: _buildLongStatusAlbums(),
        );

        await _pumpUploadPage(
          tester,
          theme: TaskFlowTheme.light(),
          size: const Size(1440, 900),
          textScale: 1.0,
          controller: controller,
          useRealImageBytesPreview: true,
        );

        // Estado vazio inicial: sem grid de previews
        expect(find.byType(GridView), findsNothing);

        // Seleção simulada da Galeria (2 arquivos)
        await tester.tap(find.text('Galeria'));
        await tester.pumpAndSettle();
        expect(controller.galleryPickCalls, 1);
        expect(controller.selectedFiles.length, 2);
        expect(find.text('2 imagens selecionadas'), findsOneWidget);
        expect(find.byType(GridView), findsOneWidget);

        // Captura simulada pela Câmera (+1 arquivo)
        await tester.tap(find.text('Câmera'));
        await tester.pumpAndSettle();
        expect(controller.cameraPickCalls, 1);
        expect(controller.selectedFiles.length, 3);
        expect(find.text('3 imagens selecionadas'), findsOneWidget);

        // Remoção individual de imagem
        await tester.tap(find.byTooltip('Remover imagem 1'));
        await tester.pumpAndSettle();
        expect(controller.selectedFiles.length, 2);
        expect(find.text('2 imagens selecionadas'), findsOneWidget);

        // Remover restantes volta ao estado vazio
        await tester.tap(find.byTooltip('Remover imagem 1'));
        await tester.pumpAndSettle();
        await tester.tap(find.byTooltip('Remover imagem 1'));
        await tester.pumpAndSettle();
        expect(controller.selectedFiles, isEmpty);
        expect(find.byType(GridView), findsNothing);
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'título com teclado, hierarquia completa, local, sala, nova sala, status longo e tags',
      (tester) async {
        final controller = _FakeUploadController(
          statusAlbumsFixture: _buildLongStatusAlbums(),
        );

        await _pumpUploadPage(
          tester,
          theme: TaskFlowTheme.light(),
          size: const Size(1440, 900),
          textScale: 1.0,
          controller: controller,
        );

        // Título e Descrição com teclado
        await tester.enterText(
          _textFieldByHint('Identificação da imagem técnica'),
          'Inspeção transformador TR-01',
        );
        await tester.enterText(
          _textFieldByHint('Observações, anomalias ou notas de inspeção'),
          'Ponto quente detectado no terminal B.',
        );
        await tester.pumpAndSettle();

        // Hierarquia: Regional -> Divisão -> Segmento
        await _scrollAndTap(
          tester,
          find.descendant(
            of: find.byType(TFDropdown<String?>).at(0),
            matching: find.byType(DropdownButton<String?>),
          ),
        );
        await tester.tap(find.text('Reg. Sul').last);
        await tester.pumpAndSettle();
        expect(controller.selectedRegionalId, 'reg-1');

        await _scrollAndTap(
          tester,
          find.descendant(
            of: find.byType(TFDropdown<String?>).at(1),
            matching: find.byType(DropdownButton<String?>),
          ),
        );
        await tester.tap(find.text('Div. Ops').last);
        await tester.pumpAndSettle();
        expect(controller.selectedDivisaoId, 'div-1');

        await _scrollAndTap(
          tester,
          find.descendant(
            of: find.byType(TFDropdown<String?>).at(2),
            matching: find.byType(DropdownButton<String?>),
          ),
        );
        await tester.tap(find.text('Transmissão').last);
        await tester.pumpAndSettle();
        expect(controller.selectedSegmentId, 'seg-1');

        // Sala desabilitada antes de selecionar Local
        expect(find.text('Selecione um local primeiro'), findsOneWidget);
        expect(find.text('+ Nova sala'), findsNothing);

        // Selecionar Local longo via DropdownSearch
        await _scrollAndTap(tester, find.text('Nenhum local selecionado'));
        await tester.enterText(
          _textFieldByHint('Digite para buscar local...'),
          '230kV',
        );
        await tester.pump(const Duration(seconds: 1));
        await tester.pumpAndSettle();
        await tester.tap(find.text(_kLongLocalName).last);
        await tester.pumpAndSettle();
        expect(controller.selectedLocalId, 'loc-1');
        expect(find.text(_kLongLocalName), findsOneWidget);

        // Sala habilitada: selecionar sala longa
        expect(find.text('+ Nova sala'), findsOneWidget);
        await _scrollAndTap(tester, find.text('Nenhuma sala selecionada'));
        await tester.tap(find.text(_kLongRoomName).last);
        await tester.pumpAndSettle();
        expect(controller.selectedRoomId, 'room-1');
        expect(find.text(_kLongRoomName), findsOneWidget);

        // Criar "+ Nova sala" pelo diálogo
        await _scrollAndTap(tester, find.text('+ Nova sala'));
        await tester.enterText(_textFieldByHint('Nome da sala'), 'Sala Painel GIS');
        await tester.tap(find.text('Adicionar'));
        await tester.pumpAndSettle();
        expect(find.text('Sala Painel GIS'), findsOneWidget);
        expect(
          find.text('Sala adicionada em equipamentos_sap.'),
          findsOneWidget,
        );

        // Trocar Status para status longo
        await _scrollAndTap(tester, find.byType(DropdownButton<String>));
        await tester.tap(find.text(_kLongStatusName).last);
        await tester.pumpAndSettle();
        expect(controller.statusAlbumId, 'st-long');
        expect(find.text(_kLongStatusName), findsOneWidget);

        // Adicionar tag pelo botão + e pelo teclado (onSubmitted), depois remover
        final tagInput = _textFieldByHint('Adicionar tag...');
        await tester.ensureVisible(tagInput);
        await tester.enterText(tagInput, 'termografia');
        await tester.tap(find.byTooltip('Adicionar tag'));
        await tester.pumpAndSettle();
        expect(controller.tags, contains('termografia'));
        expect(find.text('termografia'), findsOneWidget);

        await tester.enterText(tagInput, 'alta-tensao');
        await tester.testTextInput.receiveAction(TextInputAction.done);
        await tester.pumpAndSettle();
        expect(controller.tags, containsAll(['termografia', 'alta-tensao']));

        await tester.tap(find.byTooltip('Remover tag termografia'));
        await tester.pumpAndSettle();
        expect(controller.tags, isNot(contains('termografia')));
        expect(controller.tags, contains('alta-tensao'));
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'cancelamento via Cancelar e Voltar encerra a tela sem disparar upload',
      (tester) async {
        bool didPop = false;
        bool? popResult = true;
        final controller = _FakeUploadController(
          statusAlbumsFixture: _buildLongStatusAlbums(),
        );

        await _pumpUploadPage(
          tester,
          theme: TaskFlowTheme.light(),
          size: const Size(390, 844),
          textScale: 1.6,
          controller: controller,
          onRoutePopped: (result) {
            didPop = true;
            popResult = result;
          },
        );

        await _scrollAndTap(tester, find.text('Cancelar'));
        expect(didPop, isTrue);
        expect(popResult, isNull);
        expect(controller.uploadAllCalls, 0);

        // Reabrir e cancelar pelo botão Voltar do cabeçalho
        didPop = false;
        popResult = true;
        await tester.tap(find.text('Abrir Upload'));
        await tester.pumpAndSettle();
        await tester.tap(find.byTooltip('Voltar'));
        await tester.pumpAndSettle();
        expect(didPop, isTrue);
        expect(popResult, isNull);
        expect(controller.uploadAllCalls, 0);
      },
    );
  });

  group('Estados de carregamento, vazio, sucesso e erro', () {
    testWidgets(
      'carregamento de referências e progresso de upload em 320x640/200%',
      (tester) async {
        final refsCompleter = Completer<UploadReferencesData>();
        final controller = _FakeUploadController(
          statusAlbumsFixture: _buildLongStatusAlbums(),
        );

        await _pumpUploadPage(
          tester,
          theme: TaskFlowTheme.light(),
          size: const Size(320, 640),
          textScale: 2.0,
          controller: controller,
          loadReferencesOverride: () => refsCompleter.future,
          settle: false,
        );

        // Indicador de carregamento ativo ao lado de HIERARQUIA DE ATIVOS
        expect(find.byType(CircularProgressIndicator), findsOneWidget);
        expect(tester.takeException(), isNull);

        refsCompleter.complete(_buildLocalReferences());
        await tester.pumpAndSettle();
        expect(find.byType(CircularProgressIndicator), findsNothing);

        // Estado de progresso de envio (incluindo item com erro)
        controller.setUploadingState(
          true,
          progress: [
            UploadProgress(fileName: 'subestacao_painel_01.png', progress: 0.65),
            UploadProgress(
              fileName: 'subestacao_painel_02.png',
              progress: 0.0,
              error: 'Falha simulada no envio do segundo arquivo.',
            ),
          ],
        );
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 50));

        expect(find.text('Enviando imagens...'), findsOneWidget);
        expect(find.text('subestacao_painel_01.png'), findsOneWidget);
        expect(find.text('65%'), findsOneWidget);
        expect(
          find.text('Falha simulada no envio do segundo arquivo.'),
          findsOneWidget,
        );
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'estados vazios, validação de título, aviso sem imagens e fallback sem status',
      (tester) async {
        final controller = _FakeUploadController(
          statusAlbumsFixture: const [],
        );

        await _pumpUploadPage(
          tester,
          theme: TaskFlowTheme.light(),
          size: const Size(390, 844),
          textScale: 1.6,
          controller: controller,
        );

        // Sem status configurados exibe fallback legível sem quebrar
        expect(find.text('Revisão'), findsOneWidget);
        expect(find.byType(GridView), findsNothing);

        // Salvar sem título exibe validação obrigatória
        await _scrollAndTap(tester, find.text('Salvar Imagens'));
        expect(find.text('O título é obrigatório'), findsOneWidget);
        expect(controller.uploadAllCalls, 0);

        // Salvar com título mas sem imagens exibe SnackBar de aviso
        final titleField = _textFieldByHint('Identificação da imagem técnica');
        await tester.ensureVisible(titleField);
        await tester.enterText(titleField, 'Registro sem foto');
        await tester.pumpAndSettle();
        await _scrollAndTap(tester, find.text('Salvar Imagens'));
        expect(
          find.text('Selecione pelo menos uma imagem para upload.'),
          findsOneWidget,
        );
        expect(controller.uploadAllCalls, 0);
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'sucesso no upload exibe confirmação e retorna pop(true)',
      (tester) async {
        bool didPop = false;
        bool? popResult;
        final controller = _FakeUploadController(
          statusAlbumsFixture: _buildLongStatusAlbums(),
          uploadReturnValue: true,
        );

        await _pumpUploadPage(
          tester,
          theme: TaskFlowTheme.light(),
          size: const Size(1440, 900),
          textScale: 1.0,
          controller: controller,
          onRoutePopped: (result) {
            didPop = true;
            popResult = result;
          },
        );

        await tester.tap(find.text('Galeria'));
        await tester.pumpAndSettle();
        await tester.enterText(
          _textFieldByHint('Identificação da imagem técnica'),
          'Anomalia isolador fase A',
        );
        await tester.tap(find.text('Salvar Imagens'));
        await tester.pumpAndSettle();

        expect(controller.uploadAllCalls, 1);
        expect(controller.title, 'Anomalia isolador fase A');
        expect(find.text('Imagens salvas com sucesso!'), findsOneWidget);
        expect(didPop, isTrue);
        expect(popResult, isTrue);
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'erros de referências, seletor, upload e criação de sala são tratados sem fechar a tela',
      (tester) async {
        // 1. Erro ao carregar referências
        final refsErrorController = _FakeUploadController(
          statusAlbumsFixture: _buildLongStatusAlbums(),
        );
        await _pumpUploadPage(
          tester,
          theme: TaskFlowTheme.light(),
          size: const Size(1440, 900),
          textScale: 1.0,
          controller: refsErrorController,
          loadReferencesOverride: () async =>
              throw Exception('Falha simulada de referências'),
        );
        expect(
          find.textContaining('Erro ao carregar referências:'),
          findsOneWidget,
        );

        // 2. Erro no seletor simulado + erro no upload + erro ao criar sala
        bool didPop = false;
        final controller = _FakeUploadController(
          statusAlbumsFixture: _buildLongStatusAlbums(),
          initialLocalId: 'loc-1',
          uploadReturnValue: false,
          uploadErrorMessage: 'Falha simulada ao gravar no storage.',
        )..pickErrorToThrow = 'Permissão de galeria negada (simulado)';

        await _pumpUploadPage(
          tester,
          theme: TaskFlowTheme.light(),
          size: const Size(1440, 900),
          textScale: 1.0,
          controller: controller,
          addRoomOverride: (_, __) async =>
              throw Exception('Erro simulado de persistência'),
          onRoutePopped: (_) => didPop = true,
        );

        await tester.tap(find.text('Galeria'));
        await tester.pumpAndSettle();
        expect(
          find.text('Permissão de galeria negada (simulado)'),
          findsOneWidget,
        );
        ScaffoldMessenger.of(tester.element(find.byType(UploadPage)))
            .clearSnackBars();
        await tester.pumpAndSettle();

        // Permite selecionar imagem e testa falha de upload
        controller.pickErrorToThrow = null;
        await tester.tap(find.text('Câmera'));
        await tester.pumpAndSettle();
        await tester.enterText(
          _textFieldByHint('Identificação da imagem técnica'),
          'Foto com falha simulada',
        );
        await tester.tap(find.text('Salvar Imagens'));
        await tester.pumpAndSettle();
        expect(
          find.text('Falha simulada ao gravar no storage.'),
          findsOneWidget,
        );
        expect(didPop, isFalse);
        ScaffoldMessenger.of(tester.element(find.byType(UploadPage)))
            .clearSnackBars();
        await tester.pumpAndSettle();

        // Erro ao adicionar sala
        await _scrollAndTap(tester, find.text('+ Nova sala'));
        await tester.enterText(_textFieldByHint('Nome da sala'), 'Sala Erro');
        await tester.tap(find.text('Adicionar'));
        await tester.pumpAndSettle();
        expect(find.textContaining('Erro ao salvar sala:'), findsOneWidget);
        expect(tester.takeException(), isNull);
      },
    );
  });

  group('Paridade Antes x Depois nos temas Claro, Escuro e AXIA', () {
    for (final entry in <(String, ThemeData, Color, bool)>[
      ('Claro', TaskFlowTheme.light(), TFPrimitiveColors.slate50, true),
      ('Escuro', TaskFlowTheme.dark(), TFPrimitiveColors.slate950, false),
      ('AXIA', TaskFlowTheme.axia(), TFPrimitiveColors.axiaOffWhite, false),
    ]) {
      final (themeName, themeData, expectedBg, isClaro) = entry;

      testWidgets(
        'valida tema $themeName com mesmos fixtures, identidade e paridade de fluxos',
        (tester) async {
          bool didPop = false;
          bool? popResult;
          final controller = _FakeUploadController(
            statusAlbumsFixture: _buildParityStatusAlbums(),
            uploadReturnValue: true,
          );

          await _pumpUploadPage(
            tester,
            theme: themeData,
            size: const Size(1440, 900),
            textScale: 1.0,
            controller: controller,
            onRoutePopped: (result) {
              didPop = true;
              popResult = result;
            },
          );

          expect(tester.takeException(), isNull);

          // Fundo respeita o token do tema ativo
          final scaffold = tester.widget<Scaffold>(find.byType(Scaffold).last);
          expect(scaffold.backgroundColor, expectedBg);

          // Evolução limitada ao Claro: Escuro e AXIA preservam StatusBadge anterior;
          // Claro usa bloco de status modernizado com pill unificada (sem StatusBadge duplicado)
          if (isClaro) {
            expect(find.byType(StatusBadge), findsNothing);
          } else {
            expect(find.byType(StatusBadge), findsOneWidget);
          }

          // Mesmos pontos de entrada operacionais funcionam em todos os temas
          await tester.tap(find.text('Galeria'));
          await tester.pumpAndSettle();
          await tester.tap(find.text('Câmera'));
          await tester.pumpAndSettle();
          expect(controller.selectedFiles.length, 3);

          // Remover 1 arquivo
          await tester.tap(find.byIcon(Icons.close_rounded).first);
          await tester.pumpAndSettle();
          expect(controller.selectedFiles.length, 2);

          // Título com teclado e tag
          await tester.enterText(
            _textFieldByHint('Identificação da imagem técnica'),
            'Paridade $themeName',
          );
          final tagField = _textFieldByHint('Adicionar tag...');
          await tester.ensureVisible(tagField);
          await tester.enterText(tagField, 'paridade');
          await tester.tap(find.byTooltip('Adicionar tag'));
          await tester.pumpAndSettle();
          expect(controller.tags, contains('paridade'));

          // Confirmar envio
          await _scrollAndTap(tester, find.text('Salvar Imagens'));
          expect(controller.uploadAllCalls, 1);
          expect(didPop, isTrue);
          expect(popResult, isTrue);
          expect(tester.takeException(), isNull);
        },
      );
    }
  });
}
