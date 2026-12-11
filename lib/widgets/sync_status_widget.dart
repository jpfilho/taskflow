import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'dart:async';
import '../design_system/taskflow_design_system.dart';
import '../services/sync_service.dart';
import '../services/connectivity_service.dart';
import '../services/local_database_service.dart';

class SyncStatusWidget extends StatefulWidget {
  const SyncStatusWidget({super.key});

  @override
  State<SyncStatusWidget> createState() => _SyncStatusWidgetState();
}

class _SyncStatusWidgetState extends State<SyncStatusWidget> {
  final SyncService _syncService = SyncService();
  final ConnectivityService _connectivity = ConnectivityService();
  final LocalDatabaseService _localDb = LocalDatabaseService();
  
  bool _isConnected = true;
  bool _isSyncing = false;
  int _pendingCount = -1; // -1 indica que ainda não foi verificado ou banco não disponível
  StreamSubscription<bool>? _syncSub;
  
  @override
  void initState() {
    super.initState();
    if (kIsWeb) return; // Sincronização só faz sentido em mobile/tablet; na web não exibir nem escutar
    _isConnected = _connectivity.isConnected;
    _loadPendingCount();
    
    // Escutar mudanças de conectividade (post-frame evita "Cannot hit test" com Tooltip/Overlay)
    _connectivity.connectionStream.listen((connected) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) {
          setState(() {
            _isConnected = connected;
          });
          _loadPendingCount();
        }
      });
    });
    
    // Escutar mudanças de sincronização (post-frame evita hit-test em widget não layoutado)
    _syncSub = _syncService.syncingStream.listen((syncing) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) {
          setState(() => _isSyncing = syncing);
          if (!syncing) {
            _loadPendingCount();
          }
        }
      });
    });
    // Periodicamente, garantir refresh
    _startPeriodicCheck();
  }
  
  void _startPeriodicCheck() {
    Future.delayed(const Duration(seconds: 5), () {
      if (mounted) {
        _loadPendingCount();
        _startPeriodicCheck();
      }
    });
  }

  @override
  void dispose() {
    _syncSub?.cancel();
    super.dispose();
  }
  
  Future<void> _loadPendingCount() async {
    try {
      // Verificar se o banco local está disponível
      try {
        // Na web: corrigir segmentos marcados como pending cuja tarefa já está synced (bug antigo de cache)
        if (kIsWeb) {
          await _localDb.markSegmentsSyncedWhereTaskSynced();
        }
        final db = await _localDb.database;
        final pendingQueue = await db.query(
          'sync_queue',
          where: 'synced = ? AND (status = ? OR status = ? OR status = ?)',
          whereArgs: [0, 'pending', 'retrying', 'failed'],
        );
        
        final pendingTasks = await db.query(
          'tasks_local',
          where: 'sync_status = ?',
          whereArgs: ['pending'],
        );
        
        final pendingSegments = await db.query(
          'gantt_segments_local',
          where: 'sync_status = ?',
          whereArgs: ['pending'],
        );
        
        if (mounted) {
          setState(() {
            _pendingCount = pendingQueue.length + pendingTasks.length + pendingSegments.length;
            _isSyncing = _syncService.isSyncing;
          });
        }
      } catch (dbError) {
        // Se o banco não estiver disponível (plugin não registrado), apenas verificar conectividade
        if (mounted) {
          setState(() {
            _pendingCount = -1; // -1 indica que o banco não está disponível
            _isSyncing = false;
          });
        }
      }
    } catch (e) {
      // Ignorar erros silenciosamente para não poluir o console
      if (mounted) {
        setState(() {
          _pendingCount = -1; // -1 indica que o banco não está disponível
          _isSyncing = false;
        });
      }
    }
  }
  
  TFSemanticColors _resolveColors(BuildContext context) {
    final ext = Theme.of(context).extension<TaskFlowThemeExtension>();
    if (ext != null) return ext.colors;
    return Theme.of(context).brightness == Brightness.dark
        ? TFSemanticColors.dark()
        : TFSemanticColors.light();
  }

  Future<void> _syncNow() async {
    final colors = _resolveColors(context);
    if (!_isConnected) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: const Text('Sem conexão com a internet'),
          backgroundColor: colors.warning,
        ),
      );
      return;
    }
    
    setState(() => _isSyncing = true);
    
    try {
      await _syncService.syncAll();
      await _loadPendingCount();
      
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: const Text('Sincronização concluída'),
            backgroundColor: colors.success,
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Erro na sincronização: $e'),
            backgroundColor: colors.danger,
          ),
        );
      }
    } finally {
      if (mounted) {
        setState(() => _isSyncing = false);
      }
    }
  }
  
  @override
  Widget build(BuildContext context) {
    // Na web não mostrar status de sincronização (só mobile/tablet usam sync offline)
    if (kIsWeb) return const SizedBox.shrink();
    // Só mostrar se houver conexão ou pendências ou estiver sincronizando
    // E se o banco local estiver disponível (verificado pela ausência de erros)
    if ((!_isConnected || _pendingCount > 0 || _isSyncing) && _pendingCount >= 0) {
      final colors = _resolveColors(context);
      final Color bgColor = _isSyncing
          ? colors.infoBackground
          : _pendingCount > 0
              ? colors.warningBackground
              : colors.surfaceSecondary;
      final Color fgColor = _isSyncing
          ? colors.infoForeground
          : _pendingCount > 0
              ? colors.warningForeground
              : colors.textSecondary;
      final Color borderColor = _isSyncing
          ? colors.info.withValues(alpha: 0.35)
          : _pendingCount > 0
              ? colors.warning.withValues(alpha: 0.35)
              : colors.borderDefault;

      return Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        decoration: BoxDecoration(
          color: bgColor,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: borderColor),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (_isSyncing)
              SizedBox(
                width: 16,
                height: 16,
                child: CircularProgressIndicator(
                  strokeWidth: 2,
                  color: fgColor,
                ),
              )
            else if (!_isConnected)
              Icon(
                Icons.cloud_off,
                size: 16,
                color: colors.warning,
              )
            else if (_pendingCount > 0)
              Icon(
                Icons.sync_problem,
                size: 16,
                color: colors.warning,
              ),
            if (_isSyncing || _pendingCount > 0 || !_isConnected) ...[
              const SizedBox(width: 8),
              Text(
                _isSyncing
                    ? 'Sincronizando...'
                    : !_isConnected
                        ? 'Offline'
                        : '$_pendingCount pendente${_pendingCount > 1 ? 's' : ''}',
                style: TextStyle(
                  fontSize: 12,
                  color: fgColor,
                  fontWeight: FontWeight.w500,
                ),
              ),
              const SizedBox(width: 8),
              if (!_isSyncing && _isConnected && _pendingCount > 0)
                InkWell(
                  onTap: _syncNow,
                  borderRadius: BorderRadius.circular(12),
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                    decoration: BoxDecoration(
                      color: colors.primary,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Text(
                      'Sincronizar',
                      style: TextStyle(
                        color: colors.primaryForeground,
                        fontSize: 11,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                ),
            ],
          ],
        ),
      );
    }
    
    return const SizedBox.shrink();
  }
}

