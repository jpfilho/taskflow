import 'dart:async';
import 'package:flutter/foundation.dart';
import '../../data/repositories/supabase_media_repository.dart';
import '../../data/repositories/status_album_repository.dart';
import '../../data/models/media_image.dart';
import '../../data/models/segment.dart';
import '../../data/models/room.dart';
import '../../data/models/status_album.dart';
import '../../../../models/local.dart';
import '../../../../services/auth_service_simples.dart';
import '../../../../services/connectivity_service.dart';

class GalleryController extends ChangeNotifier {
  GalleryController({SupabaseMediaRepository? repository})
    : _repository = repository ?? SupabaseMediaRepository();

  final SupabaseMediaRepository _repository;
  late final StatusAlbumRepository _statusRepository = StatusAlbumRepository();
  final ConnectivityService _connectivity = ConnectivityService();

  // Estado da galeria
  List<MediaImage> _images = [];
  bool _isLoading = false;
  final _salasEmCarga = <String>{};
  int _geracaoConsulta = 0;
  bool _disposed = false;
  bool _hasMore = true;
  int _currentPage = 0;
  final int _pageSize = 50;
  int? _totalImages;
  String? _error;

  // Filtros
  String _searchQuery = '';
  Timer? _searchDebounce;

  String? _selectedSegmentId;
  String? _selectedLocalId;
  String? _selectedRoomId;
  MediaImageStatus? _selectedStatus;
  String? _selectedStatusAlbumId;
  /// 0 = grid, 1 = lista hierárquica, 2 = álbuns por local
  int _viewModeIndex = 0;

  List<Segment> _segments = [];
  List<Local> _locais = [];
  List<Room> _allAvailableRooms = [];
  Map<String, List<Room>> _roomsByLocal = {};
  List<StatusAlbum> _statusAlbums = [];
  List<Map<String, String?>> _availableFolders = [];
  bool _loadingReferences = false;

  List<MediaImage> get images => _images;
  bool get isLoading => _isLoading;
  bool get isLoadingRoom => _salasEmCarga.isNotEmpty;
  bool get hasMore => _hasMore;
  int? get totalImages => _totalImages;
  String? get error => _error;
  String get searchQuery => _searchQuery;
  String? get selectedSegmentId => _selectedSegmentId;
  String? get selectedLocalId => _selectedLocalId;
  String? get selectedRoomId => _selectedRoomId;
  MediaImageStatus? get selectedStatus => _selectedStatus;
  String? get selectedStatusAlbumId => _selectedStatusAlbumId;
  bool get groupByHierarchy => _viewModeIndex == 1;
  bool get groupByAlbumsByLocal => _viewModeIndex == 2;
  int get viewModeIndex => _viewModeIndex;
  List<Segment> get segments => _segments;

  /// Locais que possuem imagens cadastradas para o usuário.
  /// Quando há segmento selecionado, apenas locais desse segmento.
  List<Local> get locais {
    if (_selectedSegmentId == null) return _locais;
    final seg = _segments.where((s) => s.id == _selectedSegmentId).toList();
    final segmentoId = seg.isNotEmpty && seg.first.segmentoId != null
        ? seg.first.segmentoId!
        : _selectedSegmentId;
    return _locais.where((l) => l.segmentoId == segmentoId || l.segmentoId == _selectedSegmentId).toList();
  }

  /// Salas que possuem imagens cadastradas para o local selecionado (ou todas se nenhum local selecionado).
  List<Room> get rooms {
    if (_selectedLocalId != null) {
      return _roomsByLocal[_selectedLocalId] ?? [];
    }
    return _allAvailableRooms;
  }

  List<StatusAlbum> get statusAlbums => _statusAlbums;
  bool get loadingReferences => _loadingReferences;

  bool get _usaCatalogoDePastas =>
      _viewModeIndex != 0 &&
      _searchQuery.trim().isEmpty &&
      _selectedSegmentId == null &&
      _selectedLocalId == null &&
      _selectedRoomId == null &&
      _selectedStatus == null &&
      _selectedStatusAlbumId == null;

  bool _consultaAtual(int geracao) =>
      !_disposed && geracao == _geracaoConsulta;

  void _reiniciarConsulta() {
    _geracaoConsulta++;
    _currentPage = 0;
    _images = [];
    _availableFolders = [];
    _salasEmCarga.clear();
    _totalImages = null;
    _hasMore = true;
    _isLoading = true;
    _error = null;
  }

  /// Carrega dados de referência (segments, locais, rooms) que DE FATO possuem fotos
  /// cadastradas em media_images, respeitando as restrições de perfil (Regional, Divisão, Segmentos).
  Future<void> loadReferences() async {
    if (_loadingReferences || _disposed) return;

    _loadingReferences = true;
    notifyListeners();

    try {
      final authService = AuthServiceSimples();
      final usuario = authService.currentUser;
      final userRegionalIds = (usuario?.isRoot ?? false) || (usuario?.regionalIds.isEmpty ?? true) ? null : usuario?.regionalIds;
      final userDivisaoIds = (usuario?.isRoot ?? false) || (usuario?.divisaoIds.isEmpty ?? true) ? null : usuario?.divisaoIds;
      final userSegmentoIds = (usuario?.isRoot ?? false) || (usuario?.segmentoIds.isEmpty ?? true) ? null : usuario?.segmentoIds;

      final filterData = await _repository.getAvailableFilterOptions(
        userRegionalIds: userRegionalIds,
        userDivisaoIds: userDivisaoIds,
        userSegmentoIds: userSegmentoIds,
      );
      if (_disposed) return;

      _segments = filterData['segments'] as List<Segment>;
      _locais = filterData['locais'] as List<Local>;
      _roomsByLocal = filterData['roomsByLocal'] as Map<String, List<Room>>;
      _allAvailableRooms = filterData['rooms'] as List<Room>;

      // Se há segmento selecionado que não existe mais nas fotos disponíveis, limpa
      if (_selectedSegmentId != null && !_segments.any((s) => s.id == _selectedSegmentId)) {
        _selectedSegmentId = null;
        _selectedLocalId = null;
        _selectedRoomId = null;
      }

      // Se há local selecionado que não existe mais nos locais do segmento/perfil, limpa
      if (_selectedLocalId != null && !locais.any((l) => l.id == _selectedLocalId)) {
        _selectedLocalId = null;
        _selectedRoomId = null;
      }

      // Se há sala selecionada que não existe mais nas salas disponíveis, limpa
      if (_selectedRoomId != null && !rooms.any((r) => r.id == _selectedRoomId)) {
        _selectedRoomId = null;
      }

      // Status de álbuns da tabela
      try {
        final statusAlbums = await _statusRepository.getStatusAlbumsAtivos();
        if (_disposed) return;
        _statusAlbums = statusAlbums;
        debugPrint('✅ Status de álbuns carregados: ${_statusAlbums.length}');
      } catch (e) {
        debugPrint('⚠️ Erro ao carregar status de álbuns: $e');
        _statusAlbums = [];
      }
    } catch (e) {
      _error = 'Erro ao carregar referências: $e';
    } finally {
      _loadingReferences = false;
      if (!_disposed) notifyListeners();
    }
  }

  /// Consulta as fotos paginadas ou o catálogo de pastas sem filtros.
  Future<void> loadImages({bool refresh = false}) async {
    if (_disposed || (_isLoading && !refresh)) return;

    if (refresh) {
      _searchDebounce?.cancel();
      _searchDebounce = null;
      _reiniciarConsulta();
    }

    final geracao = _geracaoConsulta;
    final usarCatalogo = _usaCatalogoDePastas;
    final search = _searchQuery.trim();
    final page = _currentPage;
    final segmentId = _selectedSegmentId;
    final localId = _selectedLocalId;
    final roomId = _selectedRoomId;
    final status = _selectedStatus;
    final statusAlbumId = _selectedStatusAlbumId;

    _isLoading = true;
    _error = null;
    notifyListeners();

    try {
      if (!_connectivity.isConnected) {
        _error = _images.isEmpty
            ? 'Offline: conecte-se para carregar álbuns'
            : 'Offline: exibindo álbuns já carregados';
        return;
      }

      final perfil = AuthServiceSimples().currentUser;
      final regionais = perfil?.isRoot == false ? perfil?.regionalIds : null;
      final divisoes = perfil?.isRoot == false ? perfil?.divisaoIds : null;
      final segmentos = perfil?.isRoot == false ? perfil?.segmentoIds : null;

      if (usarCatalogo) {
        final pastas = await _repository.getAvailableAlbumFolders(
          userSegmentoIds: segmentos,
          userRegionalIds: regionais,
          userDivisaoIds: divisoes,
        );
        if (!_consultaAtual(geracao)) return;

        _availableFolders = pastas;
        _totalImages = pastas
            .where((pasta) => (pasta['local_name'] ?? '').trim().isNotEmpty)
            .fold<int>(
              0,
              (total, pasta) => total + (int.tryParse(pasta['count'] ?? '') ?? 0),
            );
        _hasMore = false;
        return;
      }

      List<String>? equipmentIds;
      if (localId != null) {
        final local = locais.where((item) => item.id == localId).firstOrNull;
        final sap = local?.localInstalacaoSap;
        if (sap != null && sap.trim().isNotEmpty) {
          equipmentIds = await _repository.getEquipmentIdsForLocalInstalacaoSap(sap);
          if (!_consultaAtual(geracao)) return;
        }
      }

      final resultado = await _repository.getMediaImages(
        page: page,
        pageSize: _pageSize,
        searchQuery: search.isEmpty ? null : search,
        segmentId: segmentId,
        localId: localId,
        equipmentIds: equipmentIds,
        roomId: roomId,
        status: status,
        statusAlbumId: statusAlbumId,
        userRegionalIds: regionais,
        userDivisaoIds: divisoes,
        userSegmentoIds: segmentos,
      );
      if (!_consultaAtual(geracao)) return;

      _adicionarImagens(resultado['images'] as List<MediaImage>);
      final total = resultado['total'] as int;
      _totalImages = total;
      _hasMore = _images.length < total;
      _currentPage = page + 1;
    } catch (e) {
      if (_consultaAtual(geracao)) _error = 'Erro ao carregar álbuns: $e';
    } finally {
      if (_consultaAtual(geracao)) {
        _isLoading = false;
        notifyListeners();
      }
    }
  }

  void _adicionarImagens(List<MediaImage> novas) {
    final ids = _images.map((image) => image.id).toSet();
    _images.addAll(novas.where((image) => ids.add(image.id)));
  }

  /// Carrega as fotos da sala expandida no catálogo sem filtros.
  Future<void> loadImagesForRoom(String dummyId) async {
    if (_disposed || !_usaCatalogoDePastas || _isLoading) return;

    final parts = dummyId.split('|');
    String? localId;
    String? roomId;
    if (parts.length >= 6 && parts[1] == 'room') {
      localId = parts[4];
      roomId = parts[5];
    } else if (parts.length >= 4 && parts[1] == 'root') {
      localId = parts[3];
    }
    if (localId == null || localId.isEmpty || !_salasEmCarga.add(dummyId)) return;

    final geracao = _geracaoConsulta;
    notifyListeners();

    try {
      final perfil = AuthServiceSimples().currentUser;
      final resultado = await _repository.getMediaImages(
        page: 0,
        pageSize: 100,
        localId: localId,
        roomId: roomId?.isNotEmpty == true ? roomId : null,
        userRegionalIds: perfil?.isRoot == false ? perfil?.regionalIds : null,
        userDivisaoIds: perfil?.isRoot == false ? perfil?.divisaoIds : null,
        userSegmentoIds: perfil?.isRoot == false ? perfil?.segmentoIds : null,
      );
      if (_consultaAtual(geracao)) {
        _adicionarImagens(resultado['images'] as List<MediaImage>);
      }
    } catch (e) {
      if (_consultaAtual(geracao)) debugPrint('Erro ao carregar fotos da sala: $e');
    } finally {
      if (_consultaAtual(geracao)) {
        _salasEmCarga.remove(dummyId);
        notifyListeners();
      }
    }
  }

  /// Carrega mais imagens (página seguinte)
  Future<void> loadMore() async {
    if (!_hasMore || _isLoading) return;
    await loadImages();
  }

  /// Atualiza a busca (com debounce para não reordenar texto e não disparar muitas requisições)
  void setSearchQuery(String query) {
    if (_searchQuery == query) return;
    _searchQuery = query;
    _searchDebounce?.cancel();
    _reiniciarConsulta();
    _searchDebounce = Timer(const Duration(milliseconds: 350), () {
      _searchDebounce = null;
      loadImages(refresh: true);
    });
    notifyListeners();
  }

  /// Atualiza o segmento selecionado
  Future<void> setSegmentId(String? segmentId) async {
    if (_selectedSegmentId != segmentId) {
      _selectedSegmentId = segmentId;
      if (_selectedLocalId != null && !locais.any((l) => l.id == _selectedLocalId)) {
        _selectedLocalId = null;
        _selectedRoomId = null;
      }
      notifyListeners();
      loadImages(refresh: true);
    }
  }

  /// Atualiza o local selecionado
  Future<void> setLocalId(String? localId) async {
    if (_selectedLocalId != localId) {
      _selectedLocalId = localId;
      if (_selectedRoomId != null && !rooms.any((r) => r.id == _selectedRoomId)) {
        _selectedRoomId = null;
      }
      notifyListeners();
      loadImages(refresh: true);
    }
  }

  /// Atualiza a sala selecionada
  void setRoomId(String? roomId) {
    if (_selectedRoomId != roomId) {
      _selectedRoomId = roomId;
      loadImages(refresh: true);
    }
  }

  /// Atualiza o status selecionado (compatibilidade)
  void setStatus(MediaImageStatus? status) {
    if (_selectedStatus != status) {
      _selectedStatus = status;
      _selectedStatusAlbumId = null; // Limpar status_album_id quando usar enum
      loadImages(refresh: true);
    }
  }

  /// Atualiza o status selecionado por ID (novo)
  void setStatusAlbumId(String? statusAlbumId) {
    if (_selectedStatusAlbumId != statusAlbumId) {
      _selectedStatusAlbumId = statusAlbumId;
      _selectedStatus = null; // Limpar enum quando usar status_album_id
      loadImages(refresh: true);
    }
  }

  /// Alterna agrupamento por hierarquia (compatibilidade).
  void toggleGroupByHierarchy() => setViewMode(_viewModeIndex == 1 ? 0 : 1);

  /// Define o modo sem reutilizar respostas iniciadas na consulta anterior.
  void setViewMode(int index) {
    final newIndex = index.clamp(0, 2);
    if (_viewModeIndex == newIndex) return;
    final usavaCatalogo = _usaCatalogoDePastas;
    _viewModeIndex = newIndex;
    if (usavaCatalogo != _usaCatalogoDePastas) {
      loadImages(refresh: true);
    } else {
      notifyListeners();
    }
  }

  /// Deleta uma imagem
  Future<bool> deleteImage(String imageId) async {
    try {
      // Buscar a imagem para obter o filePath
      final image = _images.firstWhere((img) => img.id == imageId);
      
      // Deletar do storage
      try {
        await _repository.deleteFile(image.filePath);
        if (image.thumbPath != null) {
          await _repository.deleteFile(image.thumbPath!);
        }
      } catch (e) {
        // Continuar mesmo se falhar deletar do storage
        debugPrint('Aviso: Erro ao deletar arquivo do storage: $e');
      }

      // Deletar do banco
      await _repository.deleteMediaImage(imageId);

      // Remover da lista local
      _images.removeWhere((img) => img.id == imageId);
      notifyListeners();

      return true;
    } catch (e) {
      _error = 'Erro ao deletar imagem: $e';
      notifyListeners();
      return false;
    }
  }

  /// Atualiza uma imagem
  Future<bool> updateImage(MediaImage image) async {
    try {
      final updated = await _repository.updateMediaImage(image);
      
      // Atualizar na lista local
      final index = _images.indexWhere((img) => img.id == image.id);
      if (index >= 0) {
        _images[index] = updated;
        notifyListeners();
      }

      return true;
    } catch (e) {
      _error = 'Erro ao atualizar imagem: $e';
      notifyListeners();
      return false;
    }
  }

  /// Limpa todos os filtros
  void clearFilters() {
    _searchDebounce?.cancel();
    _searchDebounce = null;
    _searchQuery = '';
    _selectedSegmentId = null;
    _selectedLocalId = null;
    _selectedRoomId = null;
    _selectedStatus = null;
    _selectedStatusAlbumId = null;
    loadImages(refresh: true);
  }

  /// Agrupa imagens por hierarquia (Regional > Divisão > Segmento > Local > Sala)
  Map<String, List<MediaImage>> getGroupedImages() {
    final grouped = <String, List<MediaImage>>{};

    for (final image in _images) {
      final key = image.hierarchyPath.isEmpty 
          ? 'Sem classificação' 
          : image.hierarchyPath;
      
      if (!grouped.containsKey(key)) {
        grouped[key] = [];
      }
      grouped[key]!.add(image);
    }

    return grouped;
  }

  /// Agrupa imagens por local (álbum = um local).
  Map<String, List<MediaImage>> getGroupedImagesByLocal() {
    final grouped = <String, List<MediaImage>>{};

    // 1) Primeiramente popular o array local com as pastas e subpastas estruturais garantidas do Repository
    
    // 1â) Pré-calcular: quais locais têm pelo menos um room_id (sala real, mesmo que nome seja nulo)
    // Isso evita criar dummy root 'Sem sala' quando o local JÁ tem salas reais associadas
    final locaisComRoomId = <String>{};
    for (final folder in _availableFolders) {
      final lId = folder['local_id']?.trim() ?? '';
      final rId = folder['room_id']?.trim() ?? '';
      if (lId.isNotEmpty && rId.isNotEmpty) {
        locaisComRoomId.add(lId);
      }
    }
    
    for (final folder in _availableFolders) {
      final local = folder['local_name']?.trim();
        final room = folder['room_name']?.trim();
        final countStr = folder['count']?.toString() ?? '0';
        
        // Tratar locais vazios ou nulos da mesma forma que os objetos MediaImage
        final robustLocal = (local != null && local.isNotEmpty) ? local : 'Sem local';
        final robustRoom = (room != null && room.isNotEmpty) ? room : 'Sem sala';

        if (!grouped.containsKey(robustLocal)) {
           grouped[robustLocal] = [];
        }
        
        // Pasta Raízes do Local (sem vínculo com salas)
        if (room == null || room.isEmpty) {
           final localId = folder['local_id']?.trim() ?? '';
           final hasRoomId = (folder['room_id']?.trim() ?? '').isNotEmpty;
           
           // Se tem room_id mas sem nome: é uma sala não resolvida — ela já aparece via dummy|room
           // Não criar root dummy para não duplicar com a entrada de sala
           if (hasRoomId) continue;
           
           // Não criar root dummy se o local já tem salas reais (evita Sem sala fantasma)
           if (locaisComRoomId.contains(localId)) continue;
           
           final alreadyHasRootDummy = grouped[robustLocal]!.any((img) => img.id.startsWith('dummy_root_') || img.id.startsWith('dummy|root|'));
           if (!alreadyHasRootDummy && countStr != '0') {
              grouped[robustLocal]!.add(
                 MediaImage(
                    id: 'dummy|root|$countStr|$localId',
                    filePath: '',
                    createdBy: '',
                    createdAt: DateTime.now(),
                    updatedAt: DateTime.now(),
                    title: 'Placeholder',
                    tags: [],
                    roomName: null, 
                 )
              );
           }
        } else {
           // Pastas correspondentes às Salas
           final alreadyHasRoom = grouped[robustLocal]!.any((img) => (img.roomName?.trim() ?? 'Sem sala') == robustRoom);
           if (!alreadyHasRoom) {
              final localId = folder['local_id'] ?? '';
              final roomId = folder['room_id'] ?? '';
              grouped[robustLocal]!.add(
                 MediaImage(
                    id: 'dummy|room|$countStr|$robustRoom|$localId|$roomId',
                    filePath: '',
                    createdBy: '',
                    createdAt: DateTime.now(),
                    updatedAt: DateTime.now(),
                    title: 'Placeholder',
                    tags: [],
                    roomName: room,
                 )
              );
           }
        }
    }

    // 2) Popular imagens (já carregadas da paginacao respectiva do momento) nessas chaves
    for (final image in _images) {
      final localName = image.localName?.trim();
      final key = (localName != null && localName.isNotEmpty)
          ? localName
          : 'Sem local';
      
      if (!grouped.containsKey(key)) {
        grouped[key] = [];
      }
      grouped[key]!.add(image);
    }

    // Ordenar grupos por nome do local
    final sorted = <String, List<MediaImage>>{};
    final keys = grouped.keys.toList()..sort((a, b) => a.compareTo(b));
    for (final k in keys) {
      sorted[k] = grouped[k]!;
    }
    return sorted;
  }

  @override
  void dispose() {
    _disposed = true;
    _searchDebounce?.cancel();
    _searchDebounce = null;
    super.dispose();
  }
}
