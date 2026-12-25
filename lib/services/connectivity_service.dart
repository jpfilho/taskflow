import 'dart:async';
import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter/foundation.dart';

class ConnectivityService {
  static final ConnectivityService _instance = ConnectivityService._internal();
  factory ConnectivityService() => _instance;
  ConnectivityService._internal();

  final Connectivity _connectivity = Connectivity();
  StreamController<bool>? _connectionController;
  Stream<bool>? _connectionStream;
  bool _isConnected = true; // Assume conectado por padrão

  Stream<bool> get connectionStream {
    _connectionController ??= StreamController<bool>.broadcast();
    _connectionStream ??= _connectionController!.stream;
    return _connectionStream!;
  }

  bool get isConnected => _isConnected;

  Future<void> initialize() async {
    // Verificar estado inicial
    await checkConnectivity();

    // Escutar mudanças de conectividade
    _connectivity.onConnectivityChanged.listen((List<ConnectivityResult> results) {
      _updateConnectionStatusFromResults(results);
    });
  }

  Future<void> checkConnectivity() async {
    final results = await _connectivity.checkConnectivity();
    _updateConnectionStatusFromResults(results);
  }

  void _updateConnectionStatusFromResults(List<ConnectivityResult> results) {
    // Em Flutter Web, window.navigator.onLine pode retornar false em redes
    // corporativas/intranet/VPN no macOS mesmo com o servidor acessível.
    // Mantemos conectado no Web e deixamos cada chamada HTTP/Supabase tratar
    // falhas reais de rede com timeout.
    if (kIsWeb) {
      _setConnectionStatus(true);
      return;
    }
    final conectado = results.any((r) => r != ConnectivityResult.none);
    _setConnectionStatus(conectado);
  }

  /// Atualiza o estado para conectado quando uma chamada real ao backend
  /// confirma rede ativa (ex.: falso negativo de navigator.onLine no Web).
  void marcarConectado() {
    _setConnectionStatus(true);
  }

  void _setConnectionStatus(bool conectado) {
    final wasConnected = _isConnected;
    _isConnected = conectado;

    if (wasConnected != _isConnected) {
      _connectionController?.add(_isConnected);
      print('📡 Status de conexão: ${_isConnected ? "Conectado" : "Desconectado"}');
    }
  }

  void dispose() {
    _connectionController?.close();
    _connectionController = null;
    _connectionStream = null;
  }
}

