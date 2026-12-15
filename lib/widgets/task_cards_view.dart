import 'dart:async';
import 'dart:math' as math;
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../design_system/taskflow_design_system.dart';
import '../utils/clipboard_helper.dart';
import '../models/task.dart';
import '../models/status.dart';
import '../models/anexo.dart';
import '../services/status_service.dart';
import '../services/anexo_service.dart';
import '../services/chat_service.dart';
import '../services/divisao_service.dart';
import '../services/auth_service_simples.dart';
import '../services/like_service.dart';
import '../services/nota_sap_service.dart';
import '../services/ordem_service.dart';
import '../services/at_service.dart';
import '../services/si_service.dart';
import '../models/nota_sap.dart';
import '../models/ordem.dart';
import '../models/at.dart';
import '../models/si.dart';
import 'chat_view.dart';
import 'notas_sap_vinculadas_dialog.dart';
import '../services/tipo_atividade_service.dart';
import '../models/tipo_atividade.dart';
import '../utils/responsive.dart';
import '../models/mensagem.dart';
import 'package:cached_network_image/cached_network_image.dart';

/// Metadados visuais de status para uso opcional com fixtures sem banco.
class TaskCardsFeedStatusInfo {
  final String label;
  final Color color;

  const TaskCardsFeedStatusInfo({
    required this.label,
    required this.color,
  });
}

/// Comentário simplificado para visualização no Feed (produção ou fixtures).
class TaskCardsFeedComment {
  final String usuarioNome;
  final String conteudo;
  final DateTime createdAt;
  final String? tipo;
  final String? arquivoUrl;

  const TaskCardsFeedComment({
    required this.usuarioNome,
    required this.conteudo,
    required this.createdAt,
    this.tipo,
    this.arquivoUrl,
  });
}

/// Dados fictícios opcionais para exercitar o Feed sem backend real,
/// preservando o carregamento padrão de produção quando não informado.
class TaskCardsFeedFixtureData {
  final Map<String, TaskCardsFeedStatusInfo> statusOverrides;
  final Map<String, String> tipoDescricoes;
  final Map<String, List<String>> imagensPorTarefa;
  final Map<String, List<TaskCardsFeedComment>> comentariosPorTarefa;
  final Map<String, DateTime> ultimaMensagemPorTarefa;
  final Map<String, int> curtidasPorTarefa;
  final Map<String, bool> curtidoPorTarefa;
  final Map<String, int> notasSAPCount;
  final Map<String, int> ordensCount;
  final Map<String, int> atsCount;
  final Map<String, int> sisCount;

  const TaskCardsFeedFixtureData({
    this.statusOverrides = const {},
    this.tipoDescricoes = const {},
    this.imagensPorTarefa = const {},
    this.comentariosPorTarefa = const {},
    this.ultimaMensagemPorTarefa = const {},
    this.curtidasPorTarefa = const {},
    this.curtidoPorTarefa = const {},
    this.notasSAPCount = const {},
    this.ordensCount = const {},
    this.atsCount = const {},
    this.sisCount = const {},
  });
}

class TaskCardsView extends StatefulWidget {
  final List<Task> tasks;
  final Function(Task)? onEdit;
  final Function(Task)? onDelete;
  final Function(Task)? onDuplicate;
  final Function(Task)? onCreateSubtask;
  final TaskCardsFeedFixtureData? feedFixtureData;
  final ChatService? chatService;
  final Widget Function(BuildContext context, String imageUrl, BoxFit fit)?
  imageBuilder;

  const TaskCardsView({
    super.key,
    required this.tasks,
    this.onEdit,
    this.onDelete,
    this.onDuplicate,
    this.onCreateSubtask,
    this.feedFixtureData,
    this.chatService,
    this.imageBuilder,
  });

  @override
  State<TaskCardsView> createState() => _TaskCardsViewState();
}

class _TaskCardsViewState extends State<TaskCardsView> {
  static final ThemeData _lightThemeRef = TaskFlowTheme.light();

  bool _isLightTheme(BuildContext context) {
    final theme = Theme.of(context);
    return theme.brightness == Brightness.light &&
        theme.colorScheme.primary == _lightThemeRef.colorScheme.primary &&
        theme.colorScheme.surface == _lightThemeRef.colorScheme.surface &&
        theme.scaffoldBackgroundColor == _lightThemeRef.scaffoldBackgroundColor;
  }

  double _contrastRatio(Color foreground, Color background) {
    final l1 = foreground.computeLuminance();
    final l2 = background.computeLuminance();
    final lighter = math.max(l1, l2);
    final darker = math.min(l1, l2);
    return (lighter + 0.05) / (darker + 0.05);
  }

  Color _getStatusBadgeForegroundColor(
    Color backgroundColor,
    bool isLightTheme,
  ) {
    if (!isLightTheme) return Colors.white;
    final whiteContrast = _contrastRatio(Colors.white, backgroundColor);
    if (whiteContrast >= 4.5) return Colors.white;
    const darkCandidate = TFPrimitiveColors.slate900;
    final darkContrast = _contrastRatio(darkCandidate, backgroundColor);
    return darkContrast >= whiteContrast ? darkCandidate : Colors.white;
  }
  // Mapa para armazenar o estado de curtida de cada tarefa
  final Map<String, bool> _likedTasks = {};
  // Mapa para armazenar contadores de curtidas
  final Map<String, int> _likeCounts = {};
  final StatusService _statusService = StatusService();
  final AnexoService _anexoService = AnexoService();
  ChatService get _chatService => widget.chatService ?? ChatService();
  final LikeService _likeService = LikeService();
  final NotaSAPService _notaSAPService = NotaSAPService();
  final OrdemService _ordemService = OrdemService();
  final ATService _atService = ATService();
  final SIService _siService = SIService();
  final TipoAtividadeService _tipoService = TipoAtividadeService();
  Map<String, Status> _statusMap = {}; // Mapa de código de status -> Status
  Map<String, int> _notasSAPCount =
      {}; // Mapa de taskId -> quantidade de notas SAP
  Map<String, int> _ordensCount = {}; // Mapa de taskId -> quantidade de ordens
  Map<String, int> _atsCount = {}; // Mapa de taskId -> quantidade de ATs
  Map<String, int> _sisCount = {}; // Mapa de taskId -> quantidade de SIs
  bool _abrindoModalVinculos = false;
  // Mapa para armazenar anexos de cada tarefa (taskId -> List<Anexo>)
  final Map<String, List<Anexo>> _anexosPorTarefa = {};
  // Mapa para armazenar URLs públicas das imagens (taskId -> List<String> de URLs)
  final Map<String, List<String>> _imagensPorTarefa = {};
  // Controllers para os carrosséis de cada tarefa
  final Map<String, PageController> _pageControllers = {};
  // Índice atual de cada carrossel
  final Map<String, int> _currentPageIndex = {};
  // Mapa para armazenar a data da última mensagem de cada tarefa (taskId -> DateTime?)
  final Map<String, DateTime?> _ultimaMensagemPorTarefa = {};
  // Mapa para armazenar mensagens de cada tarefa (taskId -> List<Mensagem>)
  final Map<String, List<Mensagem>> _mensagensPorTarefa = {};
  // Mapa para armazenar grupos de chat por tarefa (taskId -> grupoId)
  final Map<String, String?> _grupoIdPorTarefa = {};
  // Alertas geoespaciais por tarefa (id -> mapa de tipo+janela)
  // Controllers para campos de comentário (taskId -> TextEditingController)
  final Map<String, TextEditingController> _commentControllers = {};
  // Controller e estado para busca rápida no Feed
  final TextEditingController _searchController = TextEditingController();
  String _searchQuery = '';
  int _displayedCount = 15;
  // Lista ordenada de tarefas
  List<Task> _sortedTasks = [];
  // Tipos de atividade
  Map<String, TipoAtividade> _tiposMap = {};
  // SIs por tarefa (detalhes)
  final Map<String, List<SI>> _sisPorTarefa = {};
  // Controla o Loading inicial da tela enquanto checa existencia de mídias/mensagens
  bool _isLoadingBaseData = true;
  bool _feedLoadFailed = false;
  int _loadGeneration = 0;

  bool _isCurrentLoad(int generation) =>
      mounted && generation == _loadGeneration;

  List<String> _siCodesFromTask(Task t) {
    final raw = t.si.trim();
    if (raw.isEmpty) return [];
    final lower = raw.toLowerCase();
    const invalids = {
      'n/a',
      '-n/a-',
      '-n/a',
      'n/a-',
      'na',
      'sem',
      '-',
      's/i',
      's.i',
    };
    if (invalids.contains(lower)) return [];
    return raw
        .split(RegExp(r'[;,]'))
        .map((e) => e.trim())
        .where((e) => e.isNotEmpty && !invalids.contains(e.toLowerCase()))
        .toList();
  }

  // Subscriptions de streams de mensagens (grupoId -> StreamSubscription)
  final Map<String, StreamSubscription<List<Mensagem>>>
  _mensagensSubscriptions = {};
  StreamSubscription<String>? _statusChangeSubscription;

  Color _getStatusBadgeColor(String status, {bool isLightTheme = false}) {
    final fixtureStatus = widget.feedFixtureData?.statusOverrides[status];
    if (fixtureStatus != null) {
      return fixtureStatus.color;
    }

    // Buscar status cadastrado
    final statusObj = _statusMap[status];
    if (statusObj != null) {
      // Usar a cor do status para o badge
      return statusObj.color;
    }

    // Fallback para cores padrão se não encontrar
    switch (status) {
      case 'ANDA':
        return Colors.yellow[600]!;
      case 'CONC':
        return isLightTheme ? TFPrimitiveColors.green700 : Colors.green[600]!;
      case 'PROG':
        return isLightTheme ? TFPrimitiveColors.blue700 : Colors.blue[600]!;
      default:
        return isLightTheme ? TFPrimitiveColors.slate700 : Colors.grey[600]!;
    }
  }

  String _getStatusLabel(String status) {
    final fixtureStatus = widget.feedFixtureData?.statusOverrides[status];
    if (fixtureStatus != null) {
      return fixtureStatus.label;
    }

    // Buscar status cadastrado
    final statusObj = _statusMap[status];
    if (statusObj != null) {
      return statusObj.status; // Retornar o nome do status
    }

    // Fallback para labels padrão se não encontrar
    switch (status) {
      case 'ANDA':
        return 'Em Andamento';
      case 'CONC':
        return 'Concluído';
      case 'PROG':
        return 'Programado';
      default:
        return status;
    }
  }

  String _getTipoDescricao(String tipoCodigo) {
    final fixtureDesc =
        widget.feedFixtureData?.tipoDescricoes[tipoCodigo.toUpperCase()];
    if (fixtureDesc != null && fixtureDesc.isNotEmpty) {
      return fixtureDesc;
    }
    final t = _tiposMap[tipoCodigo.toUpperCase()];
    if (t != null && t.descricao.isNotEmpty) {
      return t.descricao;
    }
    return tipoCodigo;
  }

  List<TaskCardsFeedComment> _comentariosParaCard(String taskId) {
    final fixtureComments = widget.feedFixtureData?.comentariosPorTarefa[taskId];
    if (fixtureComments != null) {
      return fixtureComments;
    }
    final mensagens = _mensagensPorTarefa[taskId] ?? const <Mensagem>[];
    return mensagens
        .map(
          (m) => TaskCardsFeedComment(
            usuarioNome: m.usuarioNome ?? 'Usuário',
            conteudo: m.conteudo,
            createdAt: m.createdAt,
            tipo: m.tipo,
            arquivoUrl: m.arquivoUrl,
          ),
        )
        .toList();
  }

  List<Widget> _buildExtraInfoLines(Task task) {
    final isLightTheme = _isLightTheme(context);
    final textColor = isLightTheme ? context.tfColors.textSecondary : Colors.grey[600];
    final lines = <Widget>[];
    void addLine(String label, String value, {bool showLabel = true}) {
      lines.add(
        Padding(
          padding: const EdgeInsets.only(top: 2),
          child: Text(
            showLabel ? '$label: $value' : value,
            style: TextStyle(
              fontSize: 12,
              color: textColor,
              fontWeight: FontWeight.w500,
            ),
            maxLines: 3,
            overflow: TextOverflow.ellipsis,
          ),
        ),
      );
    }

    if (task.frota.isNotEmpty) {
      addLine('Frota', task.frota);
    }
    final notaCount = _notasSAPCount[task.id] ?? 0;
    if (notaCount > 0) {
      addLine('Nota', notaCount.toString());
    }
    if (task.ordem != null && task.ordem!.isNotEmpty) {
      addLine('Ordem', task.ordem!);
    } else {
      final ordCount = _ordensCount[task.id] ?? 0;
      if (ordCount > 0) addLine('Ordem', ordCount.toString());
    }
    final atCount = _atsCount[task.id] ?? 0;
    if (atCount > 0) {
      addLine('AT', atCount.toString());
    }
    final siCodes = _siCodesFromTask(task);
    if (siCodes.isNotEmpty) {
      for (final code in siCodes) {
        // Se já carregamos detalhes, eles serão mostrados abaixo
        if ((_sisPorTarefa[task.id] ?? []).isEmpty) {
          addLine('SI', code, showLabel: false);
        }
      }
    }
    if (siCodes.isEmpty) {
      final siList = _sisPorTarefa[task.id] ?? [];
      if (siList.isNotEmpty) {
        for (final si in siList) {
          final dataIni = si.dataInicio != null
              ? '${si.dataInicio!.day}/${si.dataInicio!.month}/${si.dataInicio!.year}'
              : null;
          final dataFim = si.dataFim != null
              ? '${si.dataFim!.day}/${si.dataFim!.month}/${si.dataFim!.year}'
              : null;
          final partes = <String>[
            si.solicitacao,
            if ((si.tipo ?? '').isNotEmpty) si.tipo!,
            if ((si.textoBreve ?? '').isNotEmpty) si.textoBreve!,
            if (dataIni != null) 'Início: $dataIni',
            if (dataFim != null) 'Fim: $dataFim',
          ];
          addLine('SI', partes.join(' | '), showLabel: false);
        }
      } else {
        final siCount = _sisCount[task.id] ?? 0;
        if (siCount > 0) addLine('SI', siCount.toString(), showLabel: false);
      }
    }

    return lines;
  }

  @override
  void initState() {
    super.initState();
    if (widget.feedFixtureData != null) {
      _applyFixtureData();
      return;
    }
    _initializeData();
  }

  @override
  void didUpdateWidget(TaskCardsView oldWidget) {
    super.didUpdateWidget(oldWidget);
    // Se as tarefas ou fixtures mudaram, recarregar dados
    if (!_listsEqual(oldWidget.tasks, widget.tasks) ||
        oldWidget.feedFixtureData != widget.feedFixtureData ||
        oldWidget.chatService != widget.chatService) {
      if (widget.feedFixtureData != null) {
        _applyFixtureData();
        return;
      }
      _initializeData();
    }
  }

  void _applyFixtureData() {
    _loadGeneration++;
    _cancelMessageStreams();
    final fixture = widget.feedFixtureData!;
    _anexosPorTarefa.clear();
    _imagensPorTarefa.clear();
    _mensagensPorTarefa.clear();
    _grupoIdPorTarefa.clear();
    _ultimaMensagemPorTarefa.clear();
    _likeCounts.clear();
    _likedTasks.clear();
    _notasSAPCount = Map<String, int>.from(fixture.notasSAPCount);
    _ordensCount = Map<String, int>.from(fixture.ordensCount);
    _atsCount = Map<String, int>.from(fixture.atsCount);
    _sisCount = Map<String, int>.from(fixture.sisCount);

    for (final task in widget.tasks) {
      final imagens = List<String>.from(
        fixture.imagensPorTarefa[task.id] ?? const <String>[],
      );
      _imagensPorTarefa[task.id] = imagens;
      if (imagens.length > 1) {
        _currentPageIndex.putIfAbsent(task.id, () => 0);
        _pageControllers.putIfAbsent(task.id, () => PageController());
      }

      final comentarios = fixture.comentariosPorTarefa[task.id] ?? const [];
      if (fixture.ultimaMensagemPorTarefa.containsKey(task.id)) {
        _ultimaMensagemPorTarefa[task.id] =
            fixture.ultimaMensagemPorTarefa[task.id];
      } else if (comentarios.isNotEmpty) {
        DateTime latest = comentarios.first.createdAt;
        for (final comentario in comentarios.skip(1)) {
          if (comentario.createdAt.isAfter(latest)) {
            latest = comentario.createdAt;
          }
        }
        _ultimaMensagemPorTarefa[task.id] = latest;
      } else {
        _ultimaMensagemPorTarefa[task.id] = null;
      }

      _likeCounts[task.id] = fixture.curtidasPorTarefa[task.id] ?? 0;
      _likedTasks[task.id] = fixture.curtidoPorTarefa[task.id] ?? false;
    }

    _isLoadingBaseData = false;
    _feedLoadFailed = false;
    _applySorting();
  }

  bool _listsEqual(List<Task> list1, List<Task> list2) {
    if (list1.length != list2.length) return false;
    for (int i = 0; i < list1.length; i++) {
      if (list1[i].id != list2[i].id) return false;
    }
    return true;
  }

  void _applySorting() {
    DateTime sortKey(Task t) {
      final v = _ultimaMensagemPorTarefa[t.id];
      if (v != null) return v;
      if (t.dataAtualizacao != null) return t.dataAtualizacao!;
      return t.dataFim;
    }

    // Filtrar apenas tarefas que possuem mídias ou mensagens (para o painel Feed)
    var filteredTasks = widget.tasks.where((t) {
      final hasAnexos = (_anexosPorTarefa[t.id] ?? []).isNotEmpty || (_imagensPorTarefa[t.id] ?? []).isNotEmpty;
      final hasMessages = _ultimaMensagemPorTarefa[t.id] != null || _comentariosParaCard(t.id).isNotEmpty;
      return hasAnexos || hasMessages;
    }).toList();

    // Filtro de busca textual no Feed
    if (_searchQuery.trim().isNotEmpty) {
      final q = _searchQuery.toLowerCase().trim();
      filteredTasks = filteredTasks.where((t) {
        final matchTarefa = t.tarefa.toLowerCase().contains(q);
        final matchCoord = t.coordenador.toLowerCase().contains(q);
        final matchExec = t.executores.any((e) => e.toLowerCase().contains(q)) || t.executor.toLowerCase().contains(q);
        final matchLocal = t.locais.any((l) => l.toLowerCase().contains(q));
        final matchObs = t.observacoes?.toLowerCase().contains(q) ?? false;
        final matchTipo = t.tipo.toLowerCase().contains(q);
        return matchTarefa || matchCoord || matchExec || matchLocal || matchObs || matchTipo;
      }).toList();
    }

    _sortedTasks = List<Task>.from(filteredTasks);
    _sortedTasks.sort((a, b) {
      final dataA = sortKey(a);
      final dataB = sortKey(b);
      return dataB.compareTo(dataA); // Mais recente primeiro
    });
  }

  Future<void> _initializeData() async {
    final generation = ++_loadGeneration;
    final tasks = List<Task>.of(widget.tasks);
    final taskIds = tasks.map((task) => task.id).toList();
    _cancelMessageStreams();
    setState(() {
      _isLoadingBaseData = true;
      _feedLoadFailed = false;
    });

    _loadStatus();
    _loadTipos();
    _statusChangeSubscription ??= _statusService.statusChangeStream.listen((_) {
      _loadStatus();
    });

    try {
      final (grupos, anexos) = await (
        _chatService.obterGruposPorTarefasIds(taskIds, propagarErro: true),
        _anexoService.obterAnexosDasTarefas(taskIds, propagarErro: true),
      ).wait;
      if (!_isCurrentLoad(generation)) return;

      final gruposConsultados = {
        for (final grupo in grupos)
          if (grupo.id != null) grupo.tarefaId: grupo.id!,
      };
      final gruposPorTarefa = {
        for (final id in taskIds)
          if (gruposConsultados.containsKey(id)) id: gruposConsultados[id]!,
      };
      final mensagens = await Future.wait(
        gruposPorTarefa.entries.map((entry) async {
          final itens = await _chatService.listarMensagens(
            entry.value,
            apenasAtivas: true,
          );
          return MapEntry(entry.key, itens);
        }),
        eagerError: true,
      );
      if (!_isCurrentLoad(generation)) return;

      final imagens = {
        for (final entry in anexos.entries)
          entry.key: entry.value
              .where((anexo) => anexo.tipoArquivo == 'imagem')
              .map(_anexoService.getPublicUrl)
              .toList(),
      };
      setState(() {
        _grupoIdPorTarefa
          ..clear()
          ..addAll(gruposPorTarefa);
        _anexosPorTarefa
          ..clear()
          ..addAll(anexos);
        _imagensPorTarefa
          ..clear()
          ..addAll(imagens);
        _mensagensPorTarefa.clear();
        _ultimaMensagemPorTarefa.clear();
        for (final entry in mensagens) {
          _updateMessages(entry.key, entry.value);
        }
        for (final entry in imagens.entries) {
          if (entry.value.length > 1) {
            _currentPageIndex[entry.key] = 0;
            _pageControllers.putIfAbsent(entry.key, PageController.new);
          }
        }
        _applySorting();
        _isLoadingBaseData = false;
      });

      for (final entry in gruposPorTarefa.entries) {
        _setupMensagensStream(entry.value, entry.key);
      }
      _loadSIs(generation, tasks);
      _loadCurtidas(generation, taskIds);
      _loadSAPCounts(generation, taskIds);
    } catch (error) {
      if (!_isCurrentLoad(generation)) return;
      debugPrint('Erro ao carregar Feed Operacional: ${error.runtimeType}');
      setState(() {
        _isLoadingBaseData = false;
        _feedLoadFailed = true;
      });
    }
  }

  Future<void> _loadSAPCounts(int generation, List<String> taskIds) async {
    if (taskIds.isEmpty) return;
    try {

      final notasSAPFuture = _notaSAPService.contarNotasPorTarefas(taskIds);
      final ordensFuture = _ordemService.contarOrdensPorTarefas(taskIds);
      final atsFuture = _atService.contarATsPorTarefas(taskIds);
      final sisFuture = _siService.contarSIsPorTarefas(taskIds);

      final results = await Future.wait([
        notasSAPFuture,
        ordensFuture,
        atsFuture,
        sisFuture,
      ]);

      if (_isCurrentLoad(generation)) {
        setState(() {
          _notasSAPCount = results[0];
          _ordensCount = results[1];
          _atsCount = results[2];
          _sisCount = results[3];
        });
      }
    } catch (e) {
      print('Erro ao carregar contagens SAP: $e');
    }
  }

  Future<void> _loadSIs(int generation, List<Task> tasks) async {
    if (tasks.isEmpty) return;
    try {
      final futures = tasks.map((t) => _siService.getSIsPorTarefa(t.id));
      final results = await Future.wait(futures);
      if (!_isCurrentLoad(generation)) return;
      // Fallback: se não houver vínculo na tasks_sis mas a tarefa tem campo SI preenchido, buscar por solicitação
      for (int i = 0; i < tasks.length; i++) {
        final codes = _siCodesFromTask(tasks[i]);
        if (results[i].isEmpty && codes.isNotEmpty) {
          final fetched = <SI>[];
          for (final code in codes) {
            final si = await _siService.getSIPorSolicitacao(code);
            if (si != null) fetched.add(si);
          }
          if (fetched.isNotEmpty) {
            results[i] = fetched;
          }
        }
      }
      if (!_isCurrentLoad(generation)) return;
      setState(() {
        _sisPorTarefa.clear();
        for (int i = 0; i < tasks.length; i++) {
          _sisPorTarefa[tasks[i].id] = results[i];
        }
      });
    } catch (e) {
      print('Erro ao carregar SIs por tarefa: $e');
    }
  }

  void _cancelMessageStreams() {
    for (final subscription in _mensagensSubscriptions.values) {
      subscription.cancel();
    }
    _mensagensSubscriptions.clear();
  }

  @override
  void dispose() {
    // Limpar controllers
    for (var controller in _pageControllers.values) {
      controller.dispose();
    }
    _pageControllers.clear();
    // Limpar controllers de comentários
    for (var controller in _commentControllers.values) {
      controller.dispose();
    }
    _commentControllers.clear();
    _searchController.dispose();
    _cancelMessageStreams();
    _statusChangeSubscription?.cancel();
    super.dispose();
  }

  Future<void> _loadStatus() async {
    try {
      final statusList = await _statusService.getAllStatus();
      if (!mounted) return;
      setState(() {
        _statusMap = {for (var status in statusList) status.codigo: status};
      });
    } catch (e) {
      print('Erro ao carregar status: $e');
    }
  }

  Future<void> _loadTipos() async {
    try {
      final tipos = await _tipoService.getTiposAtividadeAtivos();
      if (!mounted) return;
      setState(() {
        _tiposMap = {for (var t in tipos) t.codigo.toUpperCase(): t};
      });
    } catch (e) {
      print('Erro ao carregar tipos de atividade: $e');
    }
  }

  void _updateMessages(String taskId, List<Mensagem> mensagens) {
    _mensagensPorTarefa[taskId] = mensagens;
    _ultimaMensagemPorTarefa[taskId] =
        mensagens.isEmpty ? null : mensagens.last.createdAt;
  }

  void _setupMensagensStream(String grupoId, String taskId) {
    final generation = _loadGeneration;
    _mensagensSubscriptions[grupoId]?.cancel();
    _mensagensSubscriptions[grupoId] = _chatService.streamMensagens(grupoId)
        .listen(
          (mensagens) {
            if (!_isCurrentLoad(generation) ||
                _grupoIdPorTarefa[taskId] != grupoId) {
              return;
            }
            setState(() {
              _updateMessages(taskId, mensagens);
              _applySorting();
            });
          },
          onError: (Object error) {
            debugPrint('Erro no tempo real do Feed: ${error.runtimeType}');
          },
        );
  }

  Future<void> _enviarComentario(Task task) async {
    final generation = _loadGeneration;
    final controller = _commentControllers[task.id];
    if (controller == null || controller.text.trim().isEmpty) {
      return;
    }

    final conteudo = controller.text.trim();
    controller.clear();

    try {
      // Obter ou criar grupo
      var grupo = await _chatService.obterGrupoPorTarefaId(task.id);

      if (grupo == null) {
        // Criar grupo se não existir
        if (task.divisaoId == null || task.segmentoId == null) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text(
                'Não é possível comentar: tarefa sem divisão ou segmento',
              ),
              backgroundColor: Colors.orange,
            ),
          );
          return;
        }

        final divisaoService = DivisaoService();
        final divisao = await divisaoService.getDivisaoById(task.divisaoId!);

        if (divisao == null) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Não é possível comentar: divisão não encontrada'),
              backgroundColor: Colors.orange,
            ),
          );
          return;
        }

        if (!divisao.segmentoIds.contains(task.segmentoId)) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Não é possível comentar: segmento não encontrado'),
              backgroundColor: Colors.orange,
            ),
          );
          return;
        }

        final segmentoIndex = divisao.segmentoIds.indexOf(task.segmentoId!);
        final segmentoNome =
            segmentoIndex >= 0 && segmentoIndex < divisao.segmentos.length
            ? divisao.segmentos[segmentoIndex]
            : 'Segmento';

        final comunidade = await _chatService.criarOuObterComunidade(
          task.regionalId ?? '',
          task.regional,
          task.divisaoId!,
          divisao.divisao,
          task.segmentoId!,
          segmentoNome,
        );

        if (comunidade.id == null) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Erro ao criar comunidade'),
              backgroundColor: Colors.red,
            ),
          );
          return;
        }

        grupo = await _chatService.criarOuObterGrupo(
          task.id,
          task.tarefa,
          comunidade.id!,
        );
      }

      final grupoId = grupo.id;
      if (grupoId == null) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Erro ao criar grupo de chat'),
            backgroundColor: Colors.red,
          ),
        );
        return;
      }

      // Obter nome do usuário atual
      final authService = AuthServiceSimples();
      final usuario = authService.currentUser;
      final usuarioNome =
          usuario?.nome ?? usuario?.email.split('@').first ?? 'Usuário';

      // Enviar mensagem
      final mensagem = await _chatService.enviarMensagem(
        grupoId,
        conteudo,
        usuarioNome: usuarioNome,
      );

      if (!_isCurrentLoad(generation)) return;
      // Atualizar lista de mensagens
      setState(() {
        _grupoIdPorTarefa[task.id] = grupoId;
        _mensagensPorTarefa[task.id] = [
          ...(_mensagensPorTarefa[task.id] ?? []),
          mensagem,
        ];
        // Atualizar data da última mensagem para reordenar
        _ultimaMensagemPorTarefa[task.id] = mensagem.createdAt;
      });

      // Garantir que o stream está configurado para esta tarefa
      if (!_mensagensSubscriptions.containsKey(grupoId)) {
        _setupMensagensStream(grupoId, task.id);
      }

      // Reordenar tarefas
      _applySorting();
      setState(() {});
    } catch (e) {
      print('Erro ao enviar comentário: $e');
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Erro ao enviar comentário: $e'),
          backgroundColor: Colors.red,
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return TaskFeedListView(
      isLoading: _isLoadingBaseData,
      onRetry: _feedLoadFailed ? _initializeData : null,
      tasks: _sortedTasks,
      displayedCount: _displayedCount,
      searchController: _searchController,
      searchQuery: _searchQuery,
      onSearchChanged: (value) {
        setState(() {
          _searchQuery = value;
          _displayedCount = 15;
          _applySorting();
        });
      },
      onClearSearch: () {
        _searchController.clear();
        setState(() {
          _searchQuery = '';
          _displayedCount = 15;
          _applySorting();
        });
      },
      onLoadMore: () => setState(() => _displayedCount += 15),
      itemBuilder: (context, task, isMobile) =>
          _buildTaskCard(task, isMobile, isLightTheme: _isLightTheme(context)),
    );
  }

  /// URLs de imagens a exibir no feed: anexos da tarefa + imagens enviadas no chat.
  List<String> _imagensParaCard(Task task) {
    final anexos = _imagensPorTarefa[task.id] ?? [];
    final comentarios = _comentariosParaCard(task.id);
    final urlsChat = comentarios
        .where((m) =>
            (m.tipo == 'imagem' || m.tipo == 'image') &&
            m.arquivoUrl != null &&
            m.arquivoUrl!.trim().isNotEmpty)
        .map((m) => m.arquivoUrl!)
        .toList();
    if (urlsChat.isEmpty) return anexos;
    return [...anexos, ...urlsChat];
  }

  List<PopupMenuEntry<String>> _buildCardWriteMenuItems(Task task) {
    return [
      if (widget.onEdit != null)
        const PopupMenuItem(
          value: 'edit',
          child: Row(
            children: [
              Icon(Icons.edit, size: 18, color: Colors.blue),
              SizedBox(width: 8),
              Flexible(child: Text('Editar', softWrap: true)),
            ],
          ),
        ),
      if (widget.onDuplicate != null)
        const PopupMenuItem(
          value: 'duplicate',
          child: Row(
            children: [
              Icon(Icons.copy, size: 18, color: Colors.orange),
              SizedBox(width: 8),
              Flexible(child: Text('Duplicar', softWrap: true)),
            ],
          ),
        ),
      if (task.isMainTask && widget.onCreateSubtask != null)
        const PopupMenuItem(
          value: 'subtask',
          child: Row(
            children: [
              Icon(Icons.add_task, size: 18, color: Colors.green),
              SizedBox(width: 8),
              Flexible(child: Text('Inserir Subtarefa', softWrap: true)),
            ],
          ),
        ),
      if (widget.onDelete != null)
        const PopupMenuItem(
          value: 'delete',
          child: Row(
            children: [
              Icon(Icons.delete, size: 18, color: Colors.red),
              SizedBox(width: 8),
              Flexible(child: Text('Excluir', softWrap: true)),
            ],
          ),
        ),
    ];
  }

  Widget _buildTaskCard(Task task, bool isMobile, {bool isLightTheme = false}) {
    // Imagens: anexos da tarefa + imagens enviadas no chat
    final imagens = _imagensParaCard(task);
    final colors = isLightTheme ? context.tfColors : null;
    final statusBgColor = _getStatusBadgeColor(
      task.status,
      isLightTheme: isLightTheme,
    );
    final statusFgColor = _getStatusBadgeForegroundColor(
      statusBgColor,
      isLightTheme,
    );
    final statusLabel = _getStatusLabel(task.status);
    final writeMenuItems = isLightTheme ? _buildCardWriteMenuItems(task) : null;

    Widget buildStatusBadge({double? maxWidth}) {
      final badgeText = Text(
        statusLabel,
        style: TextStyle(
          fontSize: 10,
          fontWeight: FontWeight.w600,
          color: statusFgColor,
        ),
        maxLines: isLightTheme ? 2 : 1,
        overflow: TextOverflow.ellipsis,
        softWrap: isLightTheme,
      );
      final badge = Container(
        padding: const EdgeInsets.symmetric(
          horizontal: 8,
          vertical: 4,
        ),
        decoration: BoxDecoration(
          color: statusBgColor,
          borderRadius: BorderRadius.circular(12),
        ),
        child: badgeText,
      );
      if (maxWidth != null) {
        return ConstrainedBox(
          constraints: BoxConstraints(maxWidth: maxWidth),
          child: badge,
        );
      }
      return badge;
    }

    Widget? buildWriteMenu() {
      if (isLightTheme) {
        if (writeMenuItems == null || writeMenuItems.isEmpty) {
          return null;
        }
        return PopupMenuButton<String>(
          tooltip: 'Mais ações',
          icon: Icon(
            Icons.more_vert,
            size: 20,
            color: colors!.textPrimary,
          ),
          padding: EdgeInsets.zero,
          constraints: const BoxConstraints(),
          onSelected: (value) {
            switch (value) {
              case 'edit':
                widget.onEdit?.call(task);
                break;
              case 'delete':
                widget.onDelete?.call(task);
                break;
              case 'duplicate':
                widget.onDuplicate?.call(task);
                break;
              case 'subtask':
                widget.onCreateSubtask?.call(task);
                break;
            }
          },
          itemBuilder: (context) => writeMenuItems,
        );
      }

      return PopupMenuButton<String>(
        icon: const Icon(
          Icons.more_vert,
          size: 20,
          color: Colors.black87,
        ),
        padding: EdgeInsets.zero,
        constraints: const BoxConstraints(),
        onSelected: (value) {
          switch (value) {
            case 'edit':
              widget.onEdit?.call(task);
              break;
            case 'delete':
              widget.onDelete?.call(task);
              break;
            case 'duplicate':
              widget.onDuplicate?.call(task);
              break;
            case 'subtask':
              widget.onCreateSubtask?.call(task);
              break;
          }
        },
        itemBuilder: (context) => [
          const PopupMenuItem(
            value: 'edit',
            child: Row(
              children: [
                Icon(Icons.edit, size: 18, color: Colors.blue),
                SizedBox(width: 8),
                Text('Editar'),
              ],
            ),
          ),
          const PopupMenuItem(
            value: 'duplicate',
            child: Row(
              children: [
                Icon(Icons.copy, size: 18, color: Colors.orange),
                SizedBox(width: 8),
                Text('Duplicar'),
              ],
            ),
          ),
          if (task.isMainTask)
            const PopupMenuItem(
              value: 'subtask',
              child: Row(
                children: [
                  Icon(Icons.add_task, size: 18, color: Colors.green),
                  SizedBox(width: 8),
                  Text('Inserir Subtarefa'),
                ],
              ),
            ),
          const PopupMenuItem(
            value: 'delete',
            child: Row(
              children: [
                Icon(Icons.delete, size: 18, color: Colors.red),
                SizedBox(width: 8),
                Text('Excluir'),
              ],
            ),
          ),
        ],
      );
    }

    final writeMenuWidget = buildWriteMenu();

    return Card(
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(0),
        side: BorderSide(
          color: isLightTheme ? colors!.borderSubtle : Colors.grey[200]!,
          width: 1,
        ),
      ),
      color: isLightTheme ? colors!.surface : Colors.white,
      margin: EdgeInsets.zero,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Header com avatar e status (estilo rede social)
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            child: isLightTheme
                ? LayoutBuilder(
                    builder: (context, constraints) {
                      final scaledTitleSize = MediaQuery.textScalerOf(context).scale(14);
                      final stackBadgeBelow =
                          constraints.maxWidth < 380 || scaledTitleSize >= 19.0;

                      return Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          CircleAvatar(
                            radius: 20,
                            backgroundColor: statusBgColor,
                            child: Icon(
                              Icons.assignment,
                              size: 20,
                              color: statusFgColor,
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Text(
                                  task.tarefa,
                                  style: TextStyle(
                                    fontSize: 14,
                                    fontWeight: FontWeight.w700,
                                    color: colors!.textPrimary,
                                  ),
                                  maxLines: stackBadgeBelow ? 3 : 2,
                                  overflow: TextOverflow.ellipsis,
                                ),
                                if (task.coordenador.isNotEmpty)
                                  Padding(
                                    padding: const EdgeInsets.only(top: 2),
                                    child: Text(
                                      task.coordenador,
                                      style: TextStyle(
                                        fontSize: 12,
                                        color: colors.textSecondary,
                                      ),
                                      maxLines: stackBadgeBelow ? 2 : 1,
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                  ),
                                if (stackBadgeBelow) ...[
                                  const SizedBox(height: 6),
                                  buildStatusBadge(
                                    maxWidth: math.max(
                                      120.0,
                                      constraints.maxWidth - 64,
                                    ),
                                  ),
                                ],
                              ],
                            ),
                          ),
                          if (!stackBadgeBelow) ...[
                            const SizedBox(width: 8),
                            buildStatusBadge(
                              maxWidth: constraints.maxWidth * 0.36,
                            ),
                          ],
                          if (writeMenuWidget != null) ...[
                            const SizedBox(width: 4),
                            writeMenuWidget,
                          ],
                        ],
                      );
                    },
                  )
                : Row(
                    children: [
                      // Avatar
                      CircleAvatar(
                        radius: 20,
                        backgroundColor: statusBgColor,
                        child: Icon(
                          Icons.assignment,
                          size: 20,
                          color: statusFgColor,
                        ),
                      ),
                      const SizedBox(width: 12),
                      // Título (tarefa) e coordenador
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              task.tarefa,
                              style: const TextStyle(
                                fontSize: 14,
                                fontWeight: FontWeight.w700,
                                color: Colors.black87,
                              ),
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                            ),
                            if (task.coordenador.isNotEmpty)
                              Padding(
                                padding: const EdgeInsets.only(top: 2),
                                child: Text(
                                  task.coordenador,
                                  style: TextStyle(
                                    fontSize: 12,
                                    color: Colors.grey[600],
                                  ),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                          ],
                        ),
                      ),
                      // Badge de status
                      buildStatusBadge(),
                      const SizedBox(width: 4),
                      // Menu de ações
                      if (writeMenuWidget != null) writeMenuWidget,
                    ],
                  ),
          ),
          // Imagens dos anexos (carrossel se houver múltiplas, ou apenas uma)
          if (imagens.isNotEmpty) _buildImageCarousel(task, imagens),
          // Ações (curtir, comentar, compartilhar, SAP) - estilo rede social
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            child: Row(
              children: [
                _buildActionButton(
                  task.id,
                  Icons.favorite_border,
                  Icons.favorite,
                  'Curtir',
                  isMobile,
                  _likedTasks[task.id] ?? false,
                  _likeCounts[task.id] ?? 0,
                  () => _handleLike(task.id),
                  isLightTheme: isLightTheme,
                ),
                const SizedBox(width: 16),
                _buildActionButton(
                  task.id,
                  Icons.comment_outlined,
                  Icons.comment,
                  'Comentar',
                  isMobile,
                  false,
                  null,
                  () => _handleComment(task),
                  isLightTheme: isLightTheme,
                ),
                const SizedBox(width: 16),
                _buildActionButton(
                  task.id,
                  Icons.share_outlined,
                  Icons.share,
                  'Compartilhar',
                  isMobile,
                  false,
                  null,
                  () => _handleShare(task),
                  isLightTheme: isLightTheme,
                ),
                // SAP Actions
                if ((_notasSAPCount[task.id] ?? 0) > 0 ||
                    (_ordensCount[task.id] ?? 0) > 0 ||
                    (_atsCount[task.id] ?? 0) > 0 ||
                    (_sisCount[task.id] ?? 0) > 0) ...[
                  const SizedBox(width: 16),
                  _buildSAPActionButton(task, isMobile, isLightTheme: isLightTheme),
                ],
              ],
            ),
          ),
          // Conteúdo do card (título e observações)
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Curtidas (se houver)
                if ((_likeCounts[task.id] ?? 0) > 0)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: Text(
                      '${_formatCount(_likeCounts[task.id] ?? 0)} curtidas',
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                        color: isLightTheme ? colors!.textPrimary : Colors.black87,
                      ),
                    ),
                  ),
                // Linha de executores (sem tarefa)
                Builder(
                  builder: (_) {
                    final execText = task.executores.isNotEmpty
                        ? task.executores.join(', ')
                        : task.executor;
                    if (execText.isEmpty) return const SizedBox.shrink();
                    return Text(
                      execText,
                      style: TextStyle(
                        fontSize: 14,
                        color: isLightTheme ? colors!.textPrimary : Colors.black87,
                        fontWeight: FontWeight.w600,
                      ),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    );
                  },
                ),
                // Observações (como legenda do post)
                if (task.observacoes != null &&
                    task.observacoes!.isNotEmpty) ...[
                  const SizedBox(height: 8),
                  Text(
                    task.observacoes!,
                    style: TextStyle(
                      fontSize: 14,
                      color: isLightTheme ? colors!.textPrimary : Colors.black87,
                      height: 1.4,
                    ),
                  ),
                ],
                const SizedBox(height: 8),
                // Informações adicionais (localização e tipo)
                Wrap(
                  spacing: 12,
                  runSpacing: 6,
                  children: [
                    if (task.locais.isNotEmpty)
                      Row(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: isLightTheme
                            ? CrossAxisAlignment.start
                            : CrossAxisAlignment.center,
                        children: [
                          Padding(
                            padding: isLightTheme
                                ? const EdgeInsets.only(top: 2)
                                : EdgeInsets.zero,
                            child: Icon(
                              Icons.location_on,
                              size: 14,
                              color: isLightTheme
                                  ? colors!.textSecondary
                                  : Colors.grey[600],
                            ),
                          ),
                          const SizedBox(width: 4),
                          if (isLightTheme)
                            Flexible(
                              child: Text(
                                task.locais.join(', '),
                                style: TextStyle(
                                  fontSize: 12,
                                  color: colors!.textSecondary,
                                ),
                                softWrap: true,
                              ),
                            )
                          else
                            Text(
                              task.locais.join(', '),
                              style: TextStyle(
                                fontSize: 12,
                                color: Colors.grey[600],
                              ),
                            ),
                        ],
                      ),
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: isLightTheme
                          ? CrossAxisAlignment.start
                          : CrossAxisAlignment.center,
                      children: [
                        Padding(
                          padding: isLightTheme
                              ? const EdgeInsets.only(top: 2)
                              : EdgeInsets.zero,
                          child: Icon(
                            Icons.category,
                            size: 14,
                            color: isLightTheme
                                ? colors!.textSecondary
                                : Colors.grey[600],
                          ),
                        ),
                        const SizedBox(width: 4),
                        if (isLightTheme)
                          Flexible(
                            child: Text(
                              _getTipoDescricao(task.tipo),
                              style: TextStyle(
                                fontSize: 12,
                                color: colors!.textSecondary,
                              ),
                              softWrap: true,
                            ),
                          )
                        else
                          Text(
                            _getTipoDescricao(task.tipo),
                            style: TextStyle(
                              fontSize: 12,
                              color: Colors.grey[600],
                            ),
                          ),
                      ],
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                // Informações adicionais: Frota, Nota, Ordem, AT, SI (cada uma em linha separada)
                ..._buildExtraInfoLines(task),
                const SizedBox(height: 12),
              ],
            ),
          ),
          // Seção de comentários
          _buildComentariosSection(task, isMobile, isLightTheme: isLightTheme),
        ],
      ),
    );
  }

  Widget _buildComentariosSection(
    Task task,
    bool isMobile, {
    bool isLightTheme = false,
  }) {
    final fake = widget.feedFixtureData?.comentariosPorTarefa[task.id];
    final mensagens = fake == null
        ? _mensagensPorTarefa[task.id] ?? const <Mensagem>[]
        : fake.map((comment) => Mensagem(
              grupoId: task.id,
              usuarioId: '',
              usuarioNome: comment.usuarioNome,
              conteudo: comment.conteudo,
              tipo: comment.tipo,
              arquivoUrl: comment.arquivoUrl,
              createdAt: comment.createdAt,
            )).toList();
    final usuario = AuthServiceSimples().currentUser;
    final nome = usuario?.nome ?? usuario?.email.split('@').first;
    return TaskFeedComments(
      mensagens: mensagens,
      controller: _commentControllers.putIfAbsent(task.id, TextEditingController.new),
      currentUserInitial: TaskFeedComments.resolveInitial(nome),
      formatTime: _formatTime,
      onViewAll: () => _handleComment(task),
      onSubmit: () => _enviarComentario(task),
    );
  }

  String _formatTime(DateTime dateTime) {
    final now = DateTime.now();
    final difference = now.difference(dateTime);

    if (difference.inDays > 7) {
      return '${dateTime.day}/${dateTime.month}/${dateTime.year}';
    } else if (difference.inDays > 0) {
      return '${difference.inDays}d';
    } else if (difference.inHours > 0) {
      return '${difference.inHours}h';
    } else if (difference.inMinutes > 0) {
      return '${difference.inMinutes}min';
    } else {
      return 'Agora';
    }
  }

  Widget _buildActionButton(
    String taskId,
    IconData icon,
    IconData filledIcon,
    String label,
    bool isMobile,
    bool isActive,
    int? count,
    VoidCallback onTap, {
    bool isLightTheme = false,
  }) {
    final isLiked = label == 'Curtir' && isActive;
    final button = InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(8),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 4),
        child: Icon(
          isLiked ? filledIcon : icon,
          size: 24,
          color: isLiked
              ? (isLightTheme ? Colors.red[700] : Colors.red)
              : (isLightTheme ? context.tfColors.textPrimary : Colors.black87),
        ),
      ),
    );

    if (!isLightTheme) {
      return button;
    }

    return Tooltip(
      message: label,
      child: Semantics(
        button: true,
        label: label,
        child: button,
      ),
    );
  }

  Widget _buildSAPActionButton(
    Task task,
    bool isMobile, {
    bool isLightTheme = false,
  }) {
    final totalSAP =
        (_notasSAPCount[task.id] ?? 0) +
        (_ordensCount[task.id] ?? 0) +
        (_atsCount[task.id] ?? 0) +
        (_sisCount[task.id] ?? 0);

    return PopupMenuButton<String>(
      tooltip: isLightTheme ? 'Itens SAP vinculados' : null,
      icon: Stack(
        children: [
          Icon(
            Icons.inventory_2,
            size: 24,
            color: isLightTheme ? context.tfColors.textPrimary : Colors.black87,
          ),
          if (totalSAP > 0)
            Positioned(
              right: 0,
              top: 0,
              child: Container(
                padding: const EdgeInsets.all(2),
                decoration: const BoxDecoration(
                  color: Colors.blue,
                  shape: BoxShape.circle,
                ),
                constraints: const BoxConstraints(minWidth: 14, minHeight: 14),
                child: Text(
                  totalSAP > 9 ? '9+' : '$totalSAP',
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 8,
                    fontWeight: FontWeight.bold,
                  ),
                  textAlign: TextAlign.center,
                ),
              ),
            ),
        ],
      ),
      onSelected: (value) {
        switch (value) {
          case 'notas':
            _mostrarNotasSAP(task);
            break;
          case 'ordens':
            _mostrarOrdens(task);
            break;
          case 'ats':
            _mostrarATs(task);
            break;
          case 'sis':
            _mostrarSIs(task);
            break;
        }
      },
      itemBuilder: (context) => [
        if ((_notasSAPCount[task.id] ?? 0) > 0)
          PopupMenuItem(
            value: 'notas',
            child: Row(
              children: [
                const Icon(Icons.description, color: Colors.blue, size: 20),
                const SizedBox(width: 8),
                if (isLightTheme)
                  const Expanded(child: Text('Notas SAP', softWrap: true))
                else ...[
                  const Text('Notas SAP'),
                  const Spacer(),
                ],
                if (isLightTheme) const SizedBox(width: 8),
                Text(
                  '${_notasSAPCount[task.id]}',
                  style: const TextStyle(
                    fontWeight: FontWeight.bold,
                    color: Colors.blue,
                  ),
                ),
              ],
            ),
          ),
        if ((_ordensCount[task.id] ?? 0) > 0)
          PopupMenuItem(
            value: 'ordens',
            child: Row(
              children: [
                const Icon(Icons.list_alt, color: Colors.orange, size: 20),
                const SizedBox(width: 8),
                if (isLightTheme)
                  const Expanded(child: Text('Ordens', softWrap: true))
                else ...[
                  const Text('Ordens'),
                  const Spacer(),
                ],
                if (isLightTheme) const SizedBox(width: 8),
                Text(
                  '${_ordensCount[task.id]}',
                  style: const TextStyle(
                    fontWeight: FontWeight.bold,
                    color: Colors.orange,
                  ),
                ),
              ],
            ),
          ),
        if ((_atsCount[task.id] ?? 0) > 0)
          PopupMenuItem(
            value: 'ats',
            child: Row(
              children: [
                const Icon(Icons.assignment, color: Colors.purple, size: 20),
                const SizedBox(width: 8),
                if (isLightTheme)
                  const Expanded(child: Text('ATs', softWrap: true))
                else ...[
                  const Text('ATs'),
                  const Spacer(),
                ],
                if (isLightTheme) const SizedBox(width: 8),
                Text(
                  '${_atsCount[task.id]}',
                  style: const TextStyle(
                    fontWeight: FontWeight.bold,
                    color: Colors.purple,
                  ),
                ),
              ],
            ),
          ),
        if ((_sisCount[task.id] ?? 0) > 0)
          PopupMenuItem(
            value: 'sis',
            child: Row(
              children: [
                const Icon(Icons.info, color: Colors.teal, size: 20),
                const SizedBox(width: 8),
                if (isLightTheme)
                  const Expanded(child: Text('SIs', softWrap: true))
                else ...[
                  const Text('SIs'),
                  const Spacer(),
                ],
                if (isLightTheme) const SizedBox(width: 8),
                Text(
                  '${_sisCount[task.id]}',
                  style: const TextStyle(
                    fontWeight: FontWeight.bold,
                    color: Colors.teal,
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  }

  Future<void> _mostrarNotasSAP(Task task) async {
    if (_abrindoModalVinculos) return;
    _abrindoModalVinculos = true;
    final fecharCarregamento = mostrarCarregamentoVinculosSap(
      context,
      titulo: formatarTituloCarregamentoVinculos(
        singular: 'nota SAP vinculada',
        plural: 'notas SAP vinculadas',
        quantidade: _notasSAPCount[task.id] ?? 0,
      ),
      subtitulo: task.tarefa,
    );
    try {
      final notas = await _notaSAPService.getNotasPorTarefa(task.id);
      fecharCarregamento();
      if (!mounted) return;

      if (notas.isEmpty) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Nenhuma nota SAP vinculada')),
        );
        return;
      }

      setState(() => _notasSAPCount[task.id] = notas.length);
      _mostrarDialogNotasSAP(notas, task);
    } catch (_) {
      fecharCarregamento();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'Não foi possível carregar as notas SAP vinculadas. Tente novamente.',
            ),
          ),
        );
      }
    } finally {
      fecharCarregamento();
      _abrindoModalVinculos = false;
    }
  }

  Future<void> _mostrarOrdens(Task task) async {
    if (_abrindoModalVinculos) return;
    _abrindoModalVinculos = true;
    final fecharCarregamento = mostrarCarregamentoVinculosSap(
      context,
      titulo: formatarTituloCarregamentoVinculos(
        singular: 'ordem vinculada',
        plural: 'ordens vinculadas',
        quantidade: _ordensCount[task.id] ?? 0,
      ),
      subtitulo: task.tarefa,
    );
    try {
      final ordens = await _ordemService.getOrdensPorTarefa(
        task.id,
        propagarErro: true,
      );
      fecharCarregamento();
      if (!mounted) return;

      if (ordens.isEmpty) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Nenhuma ordem vinculada')),
        );
        return;
      }

      setState(() => _ordensCount[task.id] = ordens.length);
      _mostrarDialogOrdens(ordens, task);
    } catch (_) {
      fecharCarregamento();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'Não foi possível carregar as ordens vinculadas. Tente novamente.',
            ),
          ),
        );
      }
    } finally {
      fecharCarregamento();
      _abrindoModalVinculos = false;
    }
  }

  Future<void> _mostrarATs(Task task) async {
    if (_abrindoModalVinculos) return;
    _abrindoModalVinculos = true;
    final fecharCarregamento = mostrarCarregamentoVinculosSap(
      context,
      titulo: formatarTituloCarregamentoVinculos(
        singular: 'AT vinculada',
        plural: 'ATs vinculadas',
        quantidade: _atsCount[task.id] ?? 0,
      ),
      subtitulo: task.tarefa,
    );
    try {
      final ats = await _atService.getATsPorTarefa(task.id);
      fecharCarregamento();
      if (!mounted) return;

      if (ats.isEmpty) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(const SnackBar(content: Text('Nenhuma AT vinculada')));
        return;
      }

      setState(() => _atsCount[task.id] = ats.length);
      _mostrarDialogATs(ats, task);
    } catch (_) {
      fecharCarregamento();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'Não foi possível carregar as ATs vinculadas. Tente novamente.',
            ),
          ),
        );
      }
    } finally {
      fecharCarregamento();
      _abrindoModalVinculos = false;
    }
  }

  Future<void> _mostrarSIs(Task task) async {
    if (_abrindoModalVinculos) return;
    _abrindoModalVinculos = true;
    final fecharCarregamento = mostrarCarregamentoVinculosSap(
      context,
      titulo: formatarTituloCarregamentoVinculos(
        singular: 'SI vinculada',
        plural: 'SIs vinculadas',
        quantidade: _sisCount[task.id] ?? 0,
      ),
      subtitulo: task.tarefa,
    );
    try {
      final sis = await _siService.getSIsPorTarefa(task.id);
      fecharCarregamento();
      if (!mounted) return;

      if (sis.isEmpty) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(const SnackBar(content: Text('Nenhuma SI vinculada')));
        return;
      }

      setState(() => _sisCount[task.id] = sis.length);
      _mostrarDialogSIs(sis, task);
    } catch (_) {
      fecharCarregamento();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'Não foi possível carregar as SIs vinculadas. Tente novamente.',
            ),
          ),
        );
      }
    } finally {
      fecharCarregamento();
      _abrindoModalVinculos = false;
    }
  }

  String _formatCount(int count) {
    if (count < 1000) {
      return count.toString();
    } else if (count < 1000000) {
      return '${(count / 1000).toStringAsFixed(1)}K';
    } else {
      return '${(count / 1000000).toStringAsFixed(1)}M';
    }
  }

  Future<void> _loadCurtidas(int generation, List<String> taskIds) async {
    if (taskIds.isEmpty) return;
    try {

      // Carregar contadores de curtidas
      final contagens = await _likeService.contarCurtidasPorTarefas(taskIds);
      if (!_isCurrentLoad(generation)) return;
      setState(() {
        for (var taskId in taskIds) {
          _likeCounts[taskId] = contagens[taskId] ?? 0;
        }
      });

      // Carregar estado de curtidas do usuário atual
      final curtidasUsuario = await _likeService.verificarCurtidasPorTarefas(
        taskIds,
      );
      if (!_isCurrentLoad(generation)) return;
      setState(() {
        for (var taskId in taskIds) {
          _likedTasks[taskId] = curtidasUsuario[taskId] ?? false;
        }
      });
    } catch (e) {
      print('Erro ao carregar curtidas: $e');
    }
  }

  Future<void> _handleLike(String taskId) async {
    // Feedback visual imediato
    HapticFeedback.lightImpact();

    // Otimistic update
    final isLiked = _likedTasks[taskId] ?? false;
    final currentCount = _likeCounts[taskId] ?? 0;

    setState(() {
      _likedTasks[taskId] = !isLiked;
      _likeCounts[taskId] = isLiked ? currentCount - 1 : currentCount + 1;
    });

    try {
      // Alternar curtida no banco
      final novoEstado = await _likeService.alternarCurtida(taskId);

      // Atualizar contador real
      final contagemReal = await _likeService.contarCurtidas(taskId);

      setState(() {
        _likedTasks[taskId] = novoEstado;
        _likeCounts[taskId] = contagemReal;
      });
    } catch (e) {
      // Reverter em caso de erro
      setState(() {
        _likedTasks[taskId] = isLiked;
        _likeCounts[taskId] = currentCount;
      });

      if (mounted) {
        final errorMessage = e.toString();
        final mensagem = errorMessage.contains('não encontrada')
            ? 'Tabela de curtidas não configurada. Execute o script SQL criar_tabela_curtidas.sql no Supabase.'
            : 'Erro ao ${isLiked ? 'descurtir' : 'curtir'}: ${errorMessage.replaceAll('Exception: ', '')}';

        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(mensagem),
            backgroundColor: Colors.red,
            duration: const Duration(seconds: 4),
            action: errorMessage.contains('não encontrada')
                ? SnackBarAction(
                    label: 'Ver SQL',
                    textColor: Colors.white,
                    onPressed: () {
                      // Pode abrir o arquivo SQL se necessário
                    },
                  )
                : null,
          ),
        );
      }
    }
  }

  Future<void> _handleComment(Task task) async {
    HapticFeedback.mediumImpact();

    try {
      // Obter ou criar grupo de chat para a tarefa
      var grupoChat = await _chatService.obterGrupoPorTarefaId(task.id);

      if (grupoChat == null) {
        // Criar grupo se não existir
        // Primeiro, obter ou criar comunidade
        if (task.divisaoId == null || task.segmentoId == null) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text(
                'Não é possível criar chat: tarefa sem divisão ou segmento',
              ),
              backgroundColor: Colors.orange,
            ),
          );
          return;
        }

        final divisaoService = DivisaoService();
        final divisao = await divisaoService.getDivisaoById(task.divisaoId!);

        if (divisao == null) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text(
                'Não é possível criar chat: divisão não encontrada',
              ),
              backgroundColor: Colors.orange,
            ),
          );
          return;
        }

        // Verificar se o segmento está na lista de segmentos da divisão
        if (!divisao.segmentoIds.contains(task.segmentoId)) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text(
                'Não é possível criar chat: segmento não encontrado na divisão',
              ),
              backgroundColor: Colors.orange,
            ),
          );
          return;
        }

        // Obter nome do segmento
        final segmentoIndex = divisao.segmentoIds.indexOf(task.segmentoId!);
        final segmentoNome =
            segmentoIndex >= 0 && segmentoIndex < divisao.segmentos.length
            ? divisao.segmentos[segmentoIndex]
            : 'Segmento';

        final comunidade = await _chatService.criarOuObterComunidade(
          task.regionalId ?? '',
          task.regional,
          task.divisaoId!,
          divisao.divisao,
          task.segmentoId!,
          segmentoNome,
        );

        grupoChat = await _chatService.criarOuObterGrupo(
          task.id,
          task.tarefa,
          comunidade.id!,
        );
      }

      if (mounted) {
        final grupoId = grupoChat.id;
        if (grupoId != null) {
          // Navegar para a tela de chat
          Navigator.push(
            context,
            MaterialPageRoute(
              builder: (context) => ChatView(
                initialGrupoId: grupoId,
                initialComunidadeId: grupoChat!.comunidadeId,
              ),
            ),
          );
        } else {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Erro ao abrir chat da tarefa'),
              backgroundColor: Colors.red,
            ),
          );
        }
      }
    } catch (e) {
      print('Erro ao abrir chat: $e');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Erro ao abrir chat: $e'),
            backgroundColor: Colors.red,
          ),
        );
      }
    }
  }

  void _handleShare(Task task) {
    HapticFeedback.mediumImpact();
    final isLightTheme = _isLightTheme(context);

    showModalBottomSheet(
      context: context,
      isScrollControlled: isLightTheme,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (sheetContext) {
        final shareOptions = [
          _buildShareOption(Icons.message, 'Mensagem', () {
            Navigator.pop(sheetContext);
            ScaffoldMessenger.of(sheetContext).showSnackBar(
              const SnackBar(
                content: Text('Compartilhando via Mensagem...'),
              ),
            );
          }, isLightTheme: isLightTheme),
          _buildShareOption(Icons.email, 'Email', () {
            Navigator.pop(sheetContext);
            ScaffoldMessenger.of(sheetContext).showSnackBar(
              const SnackBar(
                content: Text('Compartilhando via Email...'),
              ),
            );
          }, isLightTheme: isLightTheme),
          _buildShareOption(Icons.link, 'Copiar Link', () async {
            final navigator = Navigator.of(sheetContext);
            await ClipboardHelper.copyAndNotify(
              sheetContext,
              'Tarefa: ${task.tarefa}',
              successMessage: 'Link copiado!',
              errorMessage: 'Não foi possível copiar.',
            );
            if (sheetContext.mounted) {
              navigator.pop();
            }
          }, isLightTheme: isLightTheme),
          _buildShareOption(Icons.more_horiz, 'Mais', () {
            Navigator.pop(sheetContext);
          }, isLightTheme: isLightTheme),
        ];

        if (isLightTheme) {
          final colors = sheetContext.tfColors;
          return SafeArea(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(20),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    'Compartilhar',
                    style: TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.bold,
                      color: colors.textPrimary,
                    ),
                  ),
                  const SizedBox(height: 16),
                  Wrap(
                    alignment: WrapAlignment.center,
                    spacing: 8,
                    runSpacing: 8,
                    children: shareOptions,
                  ),
                  const SizedBox(height: 12),
                ],
              ),
            ),
          );
        }

        return Container(
          padding: const EdgeInsets.all(20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Text(
                'Compartilhar',
                style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 20),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceAround,
                children: shareOptions,
              ),
              const SizedBox(height: 20),
            ],
          ),
        );
      },
    );
  }

  Future<void> _copiarParaAreaTransferencia(
    String texto,
    String mensagemSucesso,
  ) async {
    await ClipboardHelper.copyAndNotify(
      context,
      texto,
      successMessage: mensagemSucesso,
      errorMessage: 'Não foi possível copiar o texto.',
      duration: const Duration(seconds: 1),
    );
  }

  Widget _buildShareOption(
    IconData icon,
    String label,
    VoidCallback onTap, {
    bool isLightTheme = false,
  }) {
    final colors = isLightTheme ? context.tfColors : null;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: Container(
        padding: isLightTheme
            ? const EdgeInsets.symmetric(horizontal: 12, vertical: 12)
            : const EdgeInsets.all(16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              icon,
              size: 32,
              color: isLightTheme ? colors!.primary : Colors.blue,
            ),
            const SizedBox(height: 8),
            Text(
              label,
              style: TextStyle(
                fontSize: 12,
                color: isLightTheme ? colors!.textPrimary : null,
              ),
              textAlign: TextAlign.center,
            ),
          ],
        ),
      ),
    );
  }

  IconData _getIconForType(String tipo) {
    switch (tipo) {
      case 'PMP':
        return Icons.build;
      case 'FERIAS':
        return Icons.beach_access;
      case 'TREINAMENTO':
        return Icons.school;
      case 'COMPENSACAO':
        return Icons.access_time;
      case 'CORRECAO':
        return Icons.construction;
      default:
        return Icons.work;
    }
  }

  Widget _buildImageCarousel(Task task, List<String> imagens) {
    final index = (_currentPageIndex[task.id] ?? 0).clamp(0, imagens.length - 1);
    return KeyedSubtree(
      key: ValueKey('carousel_${task.id}_${imagens.length}'),
      child: TaskFeedImageCarousel(
        key: ValueKey('task-feed-carousel-${task.id}'),
        taskId: task.id,
        imagens: imagens,
        currentIndex: index,
        fallbackIcon: _getIconForType(task.tipo),
        imageBuilder: widget.imageBuilder,
        closeLabel: 'Fechar visualização',
        onPageChanged: (page) {
          if (mounted) setState(() => _currentPageIndex[task.id] = page);
        },
      ),
    );
  }

  void _mostrarDialogNotasSAP(List<NotaSAP> notas, Task task) {
    showDialog<void>(
      context: context,
      builder: (context) => TaskFeedSapLinksDialog.notas(
        notas: notas,
        task: task,
        onCopy: _copiarParaAreaTransferencia,
      ),
    );
  }

  void _mostrarDialogOrdens(List<Ordem> ordens, Task task) {
    showDialog<void>(
      context: context,
      builder: (context) => TaskFeedSapLinksDialog.ordens(
        ordens: ordens,
        task: task,
        onCopy: _copiarParaAreaTransferencia,
      ),
    );
  }

  void _mostrarDialogATs(List<AT> ats, Task task) {
    showDialog<void>(
      context: context,
      builder: (context) => TaskFeedSapLinksDialog.ats(
        ats: ats,
        task: task,
        onCopy: _copiarParaAreaTransferencia,
      ),
    );
  }

  void _mostrarDialogSIs(List<SI> sis, Task task) {
    showDialog<void>(
      context: context,
      builder: (context) => TaskFeedSapLinksDialog.sis(
        sis: sis,
        task: task,
        onCopy: _copiarParaAreaTransferencia,
      ),
    );
  }
}

/// Estrutura visual TFDS da lista do Feed de Atividades (UI-ATIV-005):
/// superfície da página, cabeçalho com busca e contadores, estados de
/// carregamento e vazio, listagem paginada e ação "Carregar mais".
///
/// Reutilizada diretamente por [TaskCardsView] e exposta para testes e prévia
/// offline por composição, sem dependência de serviços ou rotinas Supabase.
class TaskFeedListView extends StatefulWidget {
  final bool isLoading;
  final VoidCallback? onRetry;
  final List<Task> tasks;
  final int displayedCount;
  final TextEditingController searchController;
  final FocusNode? searchFocusNode;
  final String searchQuery;
  final ValueChanged<String> onSearchChanged;
  final VoidCallback onClearSearch;
  final VoidCallback onLoadMore;
  final Widget Function(BuildContext context, Task task, bool isMobile)
      itemBuilder;

  const TaskFeedListView({
    super.key,
    required this.isLoading,
    this.onRetry,
    required this.tasks,
    required this.displayedCount,
    required this.searchController,
    this.searchFocusNode,
    required this.searchQuery,
    required this.onSearchChanged,
    required this.onClearSearch,
    required this.onLoadMore,
    required this.itemBuilder,
  });

  @override
  State<TaskFeedListView> createState() => _TaskFeedListViewState();
}

class _TaskFeedListViewState extends State<TaskFeedListView> {
  FocusNode? _ownedSearchFocusNode;
  final FocusNode _clearButtonFocusNode = FocusNode(
    debugLabel: 'task-feed-clear-search',
  );

  FocusNode get _searchFocusNode =>
      widget.searchFocusNode ??
      (_ownedSearchFocusNode ??= FocusNode(debugLabel: 'task-feed-search'));

  @override
  void didUpdateWidget(covariant TaskFeedListView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.searchFocusNode != widget.searchFocusNode &&
        widget.searchFocusNode != null) {
      _ownedSearchFocusNode?.dispose();
      _ownedSearchFocusNode = null;
    }
  }

  @override
  void dispose() {
    _ownedSearchFocusNode?.dispose();
    _clearButtonFocusNode.dispose();
    super.dispose();
  }

  void _handleClearSearch() {
    final shouldRestoreFocus =
        _clearButtonFocusNode.hasFocus || _searchFocusNode.hasFocus;
    widget.onClearSearch();
    if (shouldRestoreFocus) {
      _searchFocusNode.requestFocus();
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.tfColors;
    final typography = context.tfTypography;
    final spacing = context.tfSpacing;
    final radius = context.tfRadius;
    final borders = context.tfBorders;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final accentColor = isDark ? colors.info : colors.primary;

    final isMobile = Responsive.isMobile(context);
    final isTablet = Responsive.isTablet(context);

    // Preserva larguras máximas atuais do Feed
    final double maxWidth = isMobile ? double.infinity : (isTablet ? 600 : 500);

    final onRetry = widget.onRetry;
    if (widget.isLoading || onRetry != null) {
      final isLoading = widget.isLoading;
      return ColoredBox(
        key: ValueKey(isLoading ? 'task-feed-loading-state' : 'task-feed-error-state'),
        color: colors.background,
        child: Center(
          child: SingleChildScrollView(
            padding: EdgeInsets.all(spacing.lg),
            child: ConstrainedBox(
              constraints: BoxConstraints(maxWidth: maxWidth),
              child: Semantics(
                liveRegion: true,
                label: isLoading
                    ? 'Carregando atividades do Feed Operacional'
                    : 'Falha ao carregar atividades do Feed Operacional',
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (isLoading) ...[
                      SizedBox(
                        width: 32,
                        height: 32,
                        child: CircularProgressIndicator(
                          strokeWidth: 2.5,
                          color: accentColor,
                        ),
                      ),
                      SizedBox(height: spacing.md),
                    ],
                    Text(
                      isLoading
                          ? 'Carregando Feed Operacional...'
                          : 'Não foi possível carregar o Feed Operacional.',
                      textAlign: TextAlign.center,
                      softWrap: true,
                      style: typography.bodyMedium.copyWith(
                        color: colors.textSecondary,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                    if (onRetry != null) ...[
                      SizedBox(height: spacing.md),
                      OutlinedButton(
                        onPressed: onRetry,
                        child: const Text('Tentar novamente'),
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ),
        ),
      );
    }

    final isEmpty = widget.tasks.isEmpty;
    final visibleTasks = widget.tasks.take(widget.displayedCount).toList();
    final hasMore = widget.tasks.length > widget.displayedCount;

    Widget buildListView() {
      final totalItemCount =
          isEmpty ? 2 : 1 + visibleTasks.length + (hasMore ? 1 : 0);

      return ListView.builder(
        key: const ValueKey('task-feed-list-view'),
        padding: EdgeInsets.symmetric(
          horizontal: isMobile ? 0 : spacing.lg,
          vertical: isMobile ? spacing.sm : spacing.lg,
        ),
        itemCount: totalItemCount,
        cacheExtent: 600,
        itemBuilder: (context, index) {
          // Item 0: Barra de filtros rápidos do feed (mesma instância em vazio e resultados)
          if (index == 0) {
            return Padding(
              padding: EdgeInsets.symmetric(horizontal: isMobile ? spacing.sm : 0),
              child: _buildHeader(
                context: context,
                isMobile: isMobile,
                totalCount: widget.tasks.length,
                hasMore: hasMore,
                accentColor: accentColor,
              ),
            );
          }

          // Item 1 no estado vazio: card de estado vazio abaixo do cabeçalho
          if (isEmpty) {
            return Padding(
              padding: EdgeInsets.fromLTRB(
                isMobile ? spacing.sm : 0,
                spacing.sm,
                isMobile ? spacing.sm : 0,
                spacing.lg,
              ),
              child: Container(
                key: const ValueKey('task-feed-empty-card'),
                padding: EdgeInsets.symmetric(
                  horizontal: spacing.lg,
                  vertical: spacing.xxl,
                ),
                decoration: BoxDecoration(
                  color: colors.surface,
                  borderRadius: radius.borderMd,
                  border: borders.allSubtle(colors.borderSubtle),
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      width: 56,
                      height: 56,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: colors.surfaceSecondary,
                        shape: BoxShape.circle,
                        border: borders.allSubtle(colors.borderSubtle),
                      ),
                      child: Icon(
                        Icons.dynamic_feed,
                        size: 28,
                        color: colors.textSecondary,
                      ),
                    ),
                    SizedBox(height: spacing.md),
                    Text(
                      widget.searchQuery.isNotEmpty
                          ? 'Nenhuma atividade encontrada para "${widget.searchQuery}".'
                          : 'Nenhuma atividade com interações no Feed.',
                      key: const ValueKey('task-feed-empty-message'),
                      style: typography.bodyLarge.copyWith(
                        color: colors.textSecondary,
                      ),
                      textAlign: TextAlign.center,
                      softWrap: true,
                    ),
                  ],
                ),
              ),
            );
          }

          // Último item: Botão carregar mais
          if (hasMore && index == totalItemCount - 1) {
            final restantes = widget.tasks.length - widget.displayedCount;
            return Padding(
              padding: EdgeInsets.symmetric(
                horizontal: isMobile ? spacing.sm : 0,
                vertical: spacing.xl,
              ),
              child: Center(
                child: OutlinedButton.icon(
                  key: const ValueKey('task-feed-load-more-button'),
                  icon: const Icon(Icons.expand_more, size: 20),
                  label: Text(
                    'Carregar mais atividades ($restantes restantes)',
                    softWrap: true,
                    textAlign: TextAlign.center,
                    style: typography.labelLarge.copyWith(
                      color: accentColor,
                    ),
                  ),
                  onPressed: widget.onLoadMore,
                  style: ButtonStyle(
                    foregroundColor: WidgetStatePropertyAll(accentColor),
                    backgroundColor: WidgetStatePropertyAll(colors.surface),
                    padding: WidgetStatePropertyAll(
                      EdgeInsets.symmetric(
                        horizontal: spacing.lg,
                        vertical: spacing.md,
                      ),
                    ),
                    shape: WidgetStatePropertyAll(
                      RoundedRectangleBorder(borderRadius: radius.borderFull),
                    ),
                    overlayColor: WidgetStateProperty.resolveWith((states) {
                      if (states.contains(WidgetState.focused)) {
                        return colors.focus;
                      }
                      if (states.contains(WidgetState.hovered)) {
                        return colors.hover;
                      }
                      return null;
                    }),
                    side: WidgetStateProperty.resolveWith((states) {
                      if (states.contains(WidgetState.focused)) {
                        return borders.sideFocus(colors.borderFocus);
                      }
                      if (states.contains(WidgetState.hovered)) {
                        return borders.sideDefault(accentColor);
                      }
                      return BorderSide(color: accentColor, width: 1.2);
                    }),
                  ),
                ),
              ),
            );
          }

          // Cards de atividades
          final task = visibleTasks[index - 1];
          return Padding(
            padding: EdgeInsets.only(bottom: isMobile ? spacing.md : spacing.lg),
            child: widget.itemBuilder(context, task, isMobile),
          );
        },
      );
    }

    return ColoredBox(
      key: const ValueKey('task-feed-list-surface'),
      color: colors.background,
      child: isMobile
          ? buildListView()
          : Center(
              child: ConstrainedBox(
                constraints: BoxConstraints(maxWidth: maxWidth),
                child: buildListView(),
              ),
            ),
    );
  }

  Widget _buildHeader({
    required BuildContext context,
    required bool isMobile,
    required int totalCount,
    required bool hasMore,
    required Color accentColor,
  }) {
    final colors = context.tfColors;
    final typography = context.tfTypography;
    final spacing = context.tfSpacing;
    final radius = context.tfRadius;
    final borders = context.tfBorders;
    final density = context.tfDensity;

    final headerVerticalPad = switch (density.mode) {
      TFDensityMode.comfortable => 10.0,
      TFDensityMode.compact => spacing.sm,
      TFDensityMode.dense => 6.0,
    };

    return Container(
      key: const ValueKey('task-feed-header'),
      padding: EdgeInsets.symmetric(
        horizontal: isMobile ? spacing.md : spacing.lg,
        vertical: headerVerticalPad,
      ),
      margin: EdgeInsets.only(
        bottom: isMobile ? spacing.sm : spacing.md,
      ),
      decoration: BoxDecoration(
        color: colors.surface,
        borderRadius: radius.borderMd,
        border: borders.allSubtle(colors.borderDefault),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          TextField(
            key: const ValueKey('task-feed-search-field'),
            controller: widget.searchController,
            focusNode: _searchFocusNode,
            onChanged: widget.onSearchChanged,
            textInputAction: TextInputAction.search,
            cursorColor: accentColor,
            style: typography.bodyMedium.copyWith(
              color: colors.textPrimary,
            ),
            decoration: InputDecoration(
              hintText: 'Filtrar no Feed (atividade, executor, observações...)',
              hintStyle: typography.bodyMedium.copyWith(
                color: colors.textSecondary,
              ),
              prefixIcon: Icon(
                Icons.search,
                size: 20,
                color: colors.textSecondary,
              ),
              suffixIcon: widget.searchQuery.isNotEmpty
                  ? IconButton(
                      key: const ValueKey('task-feed-clear-search-button'),
                      focusNode: _clearButtonFocusNode,
                      tooltip: 'Limpar busca',
                      icon: Icon(
                        Icons.clear,
                        size: 18,
                        color: colors.textSecondary,
                      ),
                      style: ButtonStyle(
                        shape: WidgetStatePropertyAll(
                          RoundedRectangleBorder(
                            borderRadius: radius.borderFull,
                          ),
                        ),
                        overlayColor: WidgetStateProperty.resolveWith((states) {
                          if (states.contains(WidgetState.focused)) {
                            return colors.focus;
                          }
                          if (states.contains(WidgetState.hovered)) {
                            return colors.hover;
                          }
                          return null;
                        }),
                        side: WidgetStateProperty.resolveWith((states) {
                          if (states.contains(WidgetState.focused)) {
                            return borders.sideFocus(colors.borderFocus);
                          }
                          return BorderSide.none;
                        }),
                      ),
                      onPressed: _handleClearSearch,
                    )
                  : null,
              isDense: true,
              contentPadding: EdgeInsets.symmetric(
                horizontal: spacing.md,
                vertical: 10,
              ),
              filled: true,
              fillColor: colors.surfaceSecondary,
              hoverColor: colors.hover,
              border: OutlineInputBorder(
                borderRadius: radius.borderFull,
                borderSide: borders.sideSubtle(colors.borderSubtle),
              ),
              enabledBorder: OutlineInputBorder(
                borderRadius: radius.borderFull,
                borderSide: borders.sideSubtle(colors.borderSubtle),
              ),
              focusedBorder: OutlineInputBorder(
                borderRadius: radius.borderFull,
                borderSide: borders.sideFocus(colors.borderFocus),
              ),
            ),
          ),
          SizedBox(height: spacing.xs + spacing.xxs),
          Padding(
            padding: EdgeInsets.symmetric(horizontal: spacing.xs),
            child: Wrap(
              key: const ValueKey('task-feed-counters'),
              spacing: spacing.sm,
              runSpacing: spacing.xs,
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                Text(
                  'Feed Operacional • $totalCount ${totalCount == 1 ? "atividade" : "atividades"}',
                  softWrap: true,
                  style: typography.labelSmall.copyWith(
                    color: colors.textSecondary,
                    fontWeight: FontWeight.w500,
                  ),
                ),
                if (hasMore)
                  Text(
                    'Exibindo ${widget.displayedCount.clamp(0, totalCount)} de $totalCount',
                    softWrap: true,
                    style: typography.labelSmall.copyWith(
                      color: accentColor,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Metadado complementar exibido na base do card de atividade do Feed.
@immutable
class TaskFeedMetadataItem {
  final String? label;
  final String value;

  const TaskFeedMetadataItem({
    this.label,
    required this.value,
  });
}

/// Composição visual TFDS do card de atividade do Feed (UI-ATIV-005).
///
/// Reutilizada pelo fluxo normal de [TaskCardsView] e exposta no mesmo arquivo
/// para renderização e validação offline por composição, sem dependência dos
/// serviços internos da view.
class TaskFeedCard extends StatelessWidget {
  final Task task;
  final bool isMobile;
  final String statusLabel;
  final Color statusColor;
  final String tipoDescricao;
  final int likeCount;
  final List<TaskFeedMetadataItem> extraMetadata;
  final Widget? media;
  final Widget? actions;
  final Widget? comments;
  final VoidCallback? onEdit;
  final VoidCallback? onDuplicate;
  final VoidCallback? onCreateSubtask;
  final VoidCallback? onDelete;

  const TaskFeedCard({
    super.key,
    required this.task,
    this.isMobile = false,
    required this.statusLabel,
    required this.statusColor,
    required this.tipoDescricao,
    this.likeCount = 0,
    this.extraMetadata = const [],
    this.media,
    this.actions,
    this.comments,
    this.onEdit,
    this.onDuplicate,
    this.onCreateSubtask,
    this.onDelete,
  });

  /// Formata contagem de curtidas mantendo a convenção do Feed.
  static String formatCount(int count) {
    if (count < 1000) {
      return count.toString();
    } else if (count < 1000000) {
      return '${(count / 1000).toStringAsFixed(1)}K';
    } else {
      return '${(count / 1000000).toStringAsFixed(1)}M';
    }
  }

  /// Calcula a razão de contraste WCAG entre duas cores opacas.
  static double contrastRatio(Color a, Color b) {
    final l1 = a.computeLuminance();
    final l2 = b.computeLuminance();
    final lighter = l1 > l2 ? l1 : l2;
    final darker = l1 > l2 ? l2 : l1;
    return (lighter + 0.05) / (darker + 0.05);
  }

  /// Resolve uma cor de texto/ícone derivada da cor configurada do status com
  /// contraste mínimo AA (>= 4.5:1) sobre [backgroundColor] em Claro, Escuro e AXIA.
  static Color resolveAccessibleStatusForeground(
    Color configuredColor,
    Color backgroundColor,
    Color fallbackColor,
  ) {
    final opaqueConfigured = configuredColor.withValues(alpha: 1.0);
    if (contrastRatio(opaqueConfigured, backgroundColor) >= 4.5) {
      return opaqueConfigured;
    }

    final hsl = HSLColor.fromColor(opaqueConfigured);
    final isLightBg = backgroundColor.computeLuminance() > 0.5;
    const double targetContrast = 4.8;

    if (isLightBg) {
      for (double l = hsl.lightness; l >= 0.06; l -= 0.02) {
        final candidate = hsl.withLightness(l.clamp(0.06, 0.94)).toColor();
        if (contrastRatio(candidate, backgroundColor) >= targetContrast) {
          return candidate;
        }
      }
    } else {
      for (double l = hsl.lightness; l <= 0.94; l += 0.02) {
        final candidate = hsl.withLightness(l.clamp(0.06, 0.94)).toColor();
        if (contrastRatio(candidate, backgroundColor) >= targetContrast) {
          return candidate;
        }
      }
    }

    return fallbackColor;
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.tfColors;
    final typography = context.tfTypography;
    final spacing = context.tfSpacing;
    final radius = context.tfRadius;
    final borders = context.tfBorders;
    final density = context.tfDensity;
    final isDark = Theme.of(context).brightness == Brightness.dark;

    final horizontalPad = switch (density.mode) {
      TFDensityMode.comfortable => spacing.md,
      TFDensityMode.compact => 10.0,
      TFDensityMode.dense => spacing.sm,
    };
    final headerVerticalPad = switch (density.mode) {
      TFDensityMode.comfortable => 10.0,
      TFDensityMode.compact => spacing.sm,
      TFDensityMode.dense => 6.0,
    };
    final sectionGap = switch (density.mode) {
      TFDensityMode.comfortable => spacing.sm,
      TFDensityMode.compact => 6.0,
      TFDensityMode.dense => spacing.xs,
    };
    final bodyBottomPad = switch (density.mode) {
      TFDensityMode.comfortable => spacing.md,
      TFDensityMode.compact => 10.0,
      TFDensityMode.dense => spacing.sm,
    };
    final avatarSize = switch (density.mode) {
      TFDensityMode.comfortable => 40.0,
      TFDensityMode.compact => 36.0,
      TFDensityMode.dense => 32.0,
    };
    final avatarIconSize = switch (density.mode) {
      TFDensityMode.comfortable => 20.0,
      TFDensityMode.compact => 18.0,
      TFDensityMode.dense => 16.0,
    };

    final cardRadius = isMobile ? radius.borderNone : radius.borderMd;
    final statusBg = Color.alphaBlend(
      statusColor.withValues(alpha: isDark ? 0.24 : 0.14),
      colors.surface,
    );
    final statusFg = resolveAccessibleStatusForeground(
      statusColor,
      statusBg,
      colors.textPrimary,
    );
    final statusBorder = statusColor.withValues(alpha: isDark ? 0.55 : 0.40);

    final execText = task.executores.isNotEmpty
        ? task.executores.join(', ')
        : task.executor;
    final hasLikes = likeCount > 0;
    final hasExecutors = execText.trim().isNotEmpty;
    final hasObservacoes =
        task.observacoes != null && task.observacoes!.trim().isNotEmpty;
    final hasNarrativeContent = hasLikes || hasExecutors || hasObservacoes;
    final hasLocais = task.locais.isNotEmpty;
    final hasTipo = tipoDescricao.trim().isNotEmpty;
    final hasPrimaryMeta = hasLocais || hasTipo;
    final hasMetadata = hasPrimaryMeta || extraMetadata.isNotEmpty;
    final hasBody = hasNarrativeContent || hasMetadata;

    return Material(
      color: colors.surface,
      elevation: 0,
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(
        borderRadius: cardRadius,
        side: borders.sideSubtle(colors.borderDefault),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          // Cabeçalho com avatar, título, coordenador, status e menu de ações
          Padding(
            padding: EdgeInsets.symmetric(
              horizontal: horizontalPad,
              vertical: headerVerticalPad,
            ),
            child: LayoutBuilder(
              builder: (context, constraints) {
                final textScale = MediaQuery.textScalerOf(context).scale(1.0);
                final stackStatusBelow =
                    constraints.maxWidth < 360 ||
                    (textScale >= 1.2 && constraints.maxWidth < 420);

                final statusBadge = _buildStatusBadge(
                  typography: typography,
                  spacing: spacing,
                  radius: radius,
                  borders: borders,
                  statusBg: statusBg,
                  statusFg: statusFg,
                  statusBorder: statusBorder,
                );

                return Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Avatar de status
                    Container(
                      width: avatarSize,
                      height: avatarSize,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: statusBg,
                        shape: BoxShape.circle,
                        border: Border.all(
                          color: statusBorder,
                          width: borders.widthSubtle,
                        ),
                      ),
                      child: Icon(
                        Icons.assignment,
                        size: avatarIconSize,
                        color: statusFg,
                      ),
                    ),
                    SizedBox(width: spacing.md),
                    // Título, coordenador e (em espaço estreito) status
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            task.tarefa,
                            style: typography.cardTitle.copyWith(
                              fontWeight: FontWeight.w700,
                              color: colors.textPrimary,
                            ),
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                          ),
                          if (task.coordenador.trim().isNotEmpty)
                            Padding(
                              padding: EdgeInsets.only(top: spacing.xxs),
                              child: Text(
                                task.coordenador,
                                style: typography.bodySmall.copyWith(
                                  color: colors.textSecondary,
                                ),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                          if (stackStatusBelow)
                            Padding(
                              padding: EdgeInsets.only(top: spacing.xs + 2),
                              child: statusBadge,
                            ),
                        ],
                      ),
                    ),
                    if (!stackStatusBelow) ...[
                      SizedBox(width: spacing.sm),
                      ConstrainedBox(
                        constraints: BoxConstraints(
                          maxWidth: constraints.maxWidth * 0.34,
                        ),
                        child: statusBadge,
                      ),
                    ],
                    SizedBox(width: spacing.xs),
                    _buildHeaderMenu(
                      colors: colors,
                      typography: typography,
                      spacing: spacing,
                      radius: radius,
                      borders: borders,
                    ),
                  ],
                );
              },
            ),
          ),
          Divider(
            height: 1,
            thickness: borders.widthSubtle,
            color: colors.borderSubtle,
          ),
          // Mídia (carrossel / imagem única preservados por composição)
          if (media != null) media!,
          // Ações (curtir, comentar, compartilhar, SAP preservadas por composição)
          if (actions != null) actions!,
          // Conteúdo (curtidas, executores, observações) e metadados da atividade
          if (hasBody)
            Padding(
              padding: EdgeInsets.fromLTRB(
                horizontalPad,
                actions != null ? 0 : sectionGap,
                horizontalPad,
                bodyBottomPad,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (hasLikes)
                    Padding(
                      padding: EdgeInsets.only(bottom: sectionGap),
                      child: Text(
                        '${formatCount(likeCount)} curtidas',
                        style: typography.labelLarge.copyWith(
                          color: colors.textPrimary,
                        ),
                      ),
                    ),
                  if (hasExecutors)
                    Text(
                      execText,
                      style: typography.cardTitle.copyWith(
                        color: colors.textPrimary,
                      ),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                  if (hasObservacoes) ...[
                    if (hasLikes || hasExecutors) SizedBox(height: sectionGap),
                    Text(
                      task.observacoes!.trim(),
                      style: typography.bodyLarge.copyWith(
                        color: colors.textPrimary,
                      ),
                    ),
                  ],
                  if (hasNarrativeContent && hasMetadata) ...[
                    SizedBox(height: sectionGap + spacing.xxs),
                    Divider(
                      height: 1,
                      thickness: borders.widthSubtle,
                      color: colors.borderSubtle,
                    ),
                    SizedBox(height: sectionGap + spacing.xxs),
                  ],
                  if (hasPrimaryMeta)
                    Wrap(
                      spacing: spacing.sm,
                      runSpacing: spacing.xs + spacing.xxs,
                      children: [
                        if (hasLocais)
                          _buildMetadataChip(
                            icon: Icons.location_on,
                            text: task.locais.join(', '),
                            colors: colors,
                            typography: typography,
                            spacing: spacing,
                            radius: radius,
                            borders: borders,
                            maxLines: 2,
                          ),
                        if (hasTipo)
                          _buildMetadataChip(
                            icon: Icons.category,
                            text: tipoDescricao,
                            colors: colors,
                            typography: typography,
                            spacing: spacing,
                            radius: radius,
                            borders: borders,
                            maxLines: 1,
                          ),
                      ],
                    ),
                  if (extraMetadata.isNotEmpty) ...[
                    if (hasPrimaryMeta) SizedBox(height: sectionGap),
                    ...extraMetadata.map(
                      (item) => _buildExtraMetadataRow(
                        item: item,
                        colors: colors,
                        typography: typography,
                        spacing: spacing,
                      ),
                    ),
                  ],
                ],
              ),
            ),
          // Seção de comentários preservada por composição
          if (comments != null) ...[
            Divider(
              height: 1,
              thickness: borders.widthSubtle,
              color: colors.borderSubtle,
            ),
            comments!,
          ],
        ],
      ),
    );
  }

  Widget _buildStatusBadge({
    required TFTypography typography,
    required TFSpacing spacing,
    required TFRadius radius,
    required TFBorders borders,
    required Color statusBg,
    required Color statusFg,
    required Color statusBorder,
  }) {
    return Semantics(
      label: 'Status: $statusLabel',
      child: Container(
        padding: EdgeInsets.symmetric(
          horizontal: spacing.sm,
          vertical: spacing.xs,
        ),
        decoration: BoxDecoration(
          color: statusBg,
          borderRadius: radius.borderFull,
          border: Border.all(
            color: statusBorder,
            width: borders.widthSubtle,
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 6,
              height: 6,
              decoration: BoxDecoration(
                color: statusColor,
                shape: BoxShape.circle,
                border: Border.all(
                  color: statusFg.withValues(alpha: 0.35),
                  width: 0.5,
                ),
              ),
            ),
            SizedBox(width: spacing.xs + spacing.xxs),
            Flexible(
              child: Text(
                statusLabel,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: typography.micro.copyWith(
                  fontWeight: FontWeight.w600,
                  color: statusFg,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildHeaderMenu({
    required TFSemanticColors colors,
    required TFTypography typography,
    required TFSpacing spacing,
    required TFRadius radius,
    required TFBorders borders,
  }) {
    final itemStyle = typography.bodyMedium.copyWith(color: colors.textPrimary);

    return PopupMenuButton<String>(
      key: ValueKey('task-feed-card-menu-${task.id}'),
      tooltip: 'Ações da atividade',
      color: colors.surfaceElevated,
      shape: RoundedRectangleBorder(
        borderRadius: radius.borderSm,
        side: borders.sideSubtle(colors.borderDefault),
      ),
      icon: Icon(
        Icons.more_vert,
        size: 20,
        color: colors.textSecondary,
      ),
      padding: EdgeInsets.all(spacing.xs),
      constraints: const BoxConstraints(minWidth: 32, minHeight: 32),
      style: ButtonStyle(
        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
        shape: WidgetStatePropertyAll(
          RoundedRectangleBorder(borderRadius: radius.borderSm),
        ),
        overlayColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.focused)) {
            return colors.focus;
          }
          if (states.contains(WidgetState.hovered)) {
            return colors.hover;
          }
          return null;
        }),
        side: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.focused)) {
            return borders.sideFocus(colors.borderFocus);
          }
          return BorderSide.none;
        }),
      ),
      onSelected: (value) {
        switch (value) {
          case 'edit':
            onEdit?.call();
            break;
          case 'delete':
            onDelete?.call();
            break;
          case 'duplicate':
            onDuplicate?.call();
            break;
          case 'subtask':
            onCreateSubtask?.call();
            break;
        }
      },
      itemBuilder: (context) => [
        PopupMenuItem(
          value: 'edit',
          child: Row(
            children: [
              Icon(Icons.edit, size: 18, color: colors.info),
              SizedBox(width: spacing.sm),
              Text('Editar', style: itemStyle),
            ],
          ),
        ),
        PopupMenuItem(
          value: 'duplicate',
          child: Row(
            children: [
              Icon(Icons.copy, size: 18, color: colors.warning),
              SizedBox(width: spacing.sm),
              Text('Duplicar', style: itemStyle),
            ],
          ),
        ),
        if (task.isMainTask)
          PopupMenuItem(
            value: 'subtask',
            child: Row(
              children: [
                Icon(Icons.add_task, size: 18, color: colors.success),
                SizedBox(width: spacing.sm),
                Text('Inserir Subtarefa', style: itemStyle),
              ],
            ),
          ),
        PopupMenuItem(
          value: 'delete',
          child: Row(
            children: [
              Icon(Icons.delete, size: 18, color: colors.danger),
              SizedBox(width: spacing.sm),
              Text('Excluir', style: itemStyle),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildMetadataChip({
    required IconData icon,
    required String text,
    required TFSemanticColors colors,
    required TFTypography typography,
    required TFSpacing spacing,
    required TFRadius radius,
    required TFBorders borders,
    required int maxLines,
  }) {
    return Container(
      padding: EdgeInsets.symmetric(
        horizontal: spacing.sm,
        vertical: spacing.xs,
      ),
      decoration: BoxDecoration(
        color: colors.surfaceSecondary,
        borderRadius: radius.borderXs,
        border: Border.all(
          color: colors.borderSubtle,
          width: borders.widthSubtle,
        ),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            icon,
            size: 14,
            color: colors.textSecondary,
          ),
          SizedBox(width: spacing.xs),
          Flexible(
            child: Text(
              text,
              maxLines: maxLines,
              overflow: TextOverflow.ellipsis,
              style: typography.bodySmall.copyWith(
                color: colors.textSecondary,
                fontWeight: FontWeight.w500,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildExtraMetadataRow({
    required TaskFeedMetadataItem item,
    required TFSemanticColors colors,
    required TFTypography typography,
    required TFSpacing spacing,
  }) {
    final hasLabel = item.label != null && item.label!.isNotEmpty;
    return Padding(
      padding: EdgeInsets.only(top: spacing.xxs),
      child: hasLabel
          ? Text.rich(
              TextSpan(
                style: typography.bodySmall.copyWith(
                  color: colors.textPrimary,
                  fontWeight: FontWeight.w500,
                ),
                children: [
                  TextSpan(
                    text: '${item.label}: ',
                    style: TextStyle(
                      color: colors.textSecondary,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  TextSpan(text: item.value),
                ],
              ),
              maxLines: 3,
              overflow: TextOverflow.ellipsis,
            )
          : Text(
              item.value,
              style: typography.bodySmall.copyWith(
                color: colors.textSecondary,
                fontWeight: FontWeight.w500,
              ),
              maxLines: 3,
              overflow: TextOverflow.ellipsis,
            ),
    );
  }
}

/// Seção inline de comentários de um card de atividade do Feed (UI-ATIV-005).
///
/// Reutilizada diretamente por [TaskCardsView] e exposta no mesmo arquivo para
/// testes e prévia offline por composição, sem dependência de serviços.
class TaskFeedComments extends StatelessWidget {
  final List<Mensagem> mensagens;
  final TextEditingController controller;
  final String currentUserInitial;
  final String Function(DateTime dateTime) formatTime;
  final VoidCallback onViewAll;
  final VoidCallback onSubmit;

  const TaskFeedComments({
    super.key,
    required this.mensagens,
    required this.controller,
    required this.currentUserInitial,
    required this.formatTime,
    required this.onViewAll,
    required this.onSubmit,
  });

  /// Resolve a inicial do avatar com segurança para nomes nulos, vazios ou em branco.
  static String resolveInitial(String? name) {
    final trimmed = name?.trim() ?? '';
    if (trimmed.isEmpty) return 'U';
    return trimmed.substring(0, 1).toUpperCase();
  }

  /// Resolve o nome do autor preservando fallback padrão para nome nulo/vazio/em branco.
  static String resolveAuthorName(String? name) {
    final trimmed = name?.trim() ?? '';
    if (trimmed.isEmpty) return 'Usuário';
    return trimmed;
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.tfColors;
    final typography = context.tfTypography;
    final spacing = context.tfSpacing;
    final radius = context.tfRadius;
    final borders = context.tfBorders;
    final density = context.tfDensity;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final accentColor = isDark ? colors.info : colors.primary;

    final horizontalPad = switch (density.mode) {
      TFDensityMode.comfortable => spacing.md,
      TFDensityMode.compact => 10.0,
      TFDensityMode.dense => spacing.sm,
    };
    final verticalPad = switch (density.mode) {
      TFDensityMode.comfortable => spacing.sm,
      TFDensityMode.compact => 6.0,
      TFDensityMode.dense => spacing.xs,
    };

    final recentMessages = mensagens.reversed.take(2).toList();

    return Column(
      key: const ValueKey('task-feed-comments-section'),
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        // Lista dos 2 comentários mais recentes + acesso "Ver todos" (> 2)
        if (mensagens.isNotEmpty) ...[
          Padding(
            padding: EdgeInsets.symmetric(
              horizontal: horizontalPad,
              vertical: verticalPad,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                if (mensagens.length > 2)
                  Padding(
                    padding: EdgeInsets.only(bottom: spacing.sm),
                    child: TextButton(
                      key: const ValueKey('task-feed-comments-view-all'),
                      onPressed: onViewAll,
                      style: ButtonStyle(
                        padding: WidgetStatePropertyAll(
                          EdgeInsets.symmetric(
                            horizontal: spacing.xs,
                            vertical: spacing.xxs,
                          ),
                        ),
                        minimumSize: const WidgetStatePropertyAll(Size(0, 32)),
                        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                        alignment: Alignment.centerLeft,
                        foregroundColor: WidgetStatePropertyAll(accentColor),
                        shape: WidgetStatePropertyAll(
                          RoundedRectangleBorder(
                            borderRadius: radius.borderXs,
                          ),
                        ),
                        overlayColor: WidgetStateProperty.resolveWith((states) {
                          if (states.contains(WidgetState.focused)) {
                            return colors.focus;
                          }
                          if (states.contains(WidgetState.hovered)) {
                            return colors.hover;
                          }
                          return null;
                        }),
                        side: WidgetStateProperty.resolveWith((states) {
                          if (states.contains(WidgetState.focused)) {
                            return borders.sideFocus(colors.borderFocus);
                          }
                          return BorderSide.none;
                        }),
                      ),
                      child: Text(
                        'Ver todos os ${mensagens.length} comentários',
                        softWrap: true,
                        style: typography.bodyMedium.copyWith(
                          color: accentColor,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ),
                ...recentMessages.map(
                  (mensagem) => Padding(
                    padding: EdgeInsets.only(bottom: spacing.sm),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        // Avatar pequeno do autor
                        Container(
                          width: 24,
                          height: 24,
                          alignment: Alignment.center,
                          decoration: BoxDecoration(
                            color: colors.surfaceSecondary,
                            shape: BoxShape.circle,
                            border: borders.allSubtle(colors.borderDefault),
                          ),
                          child: ExcludeSemantics(
                            child: Text(
                              resolveInitial(mensagem.usuarioNome),
                              style: typography.micro.copyWith(
                                color: colors.textPrimary,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                        ),
                        SizedBox(width: spacing.sm),
                        // Autor, conteúdo e horário
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text.rich(
                                TextSpan(
                                  style: typography.bodyLarge.copyWith(
                                    color: colors.textPrimary,
                                  ),
                                  children: [
                                    TextSpan(
                                      text: resolveAuthorName(
                                        mensagem.usuarioNome,
                                      ),
                                      style: const TextStyle(
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                    const TextSpan(text: ' '),
                                    TextSpan(text: mensagem.conteudo),
                                  ],
                                ),
                                softWrap: true,
                              ),
                              SizedBox(height: spacing.xs),
                              Text(
                                formatTime(mensagem.createdAt),
                                style: typography.bodySmall.copyWith(
                                  color: colors.textSecondary,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
          Divider(
            height: 1,
            thickness: borders.widthSubtle,
            color: colors.borderSubtle,
          ),
        ],
        // Campo de entrada para novo comentário
        Padding(
          padding: EdgeInsets.symmetric(
            horizontal: horizontalPad,
            vertical: verticalPad,
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              // Avatar do usuário atual
              Container(
                key: const ValueKey('task-feed-comment-current-avatar'),
                width: 32,
                height: 32,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: colors.surfaceSecondary,
                  shape: BoxShape.circle,
                  border: borders.allSubtle(colors.borderDefault),
                ),
                child: ExcludeSemantics(
                  child: Text(
                    resolveInitial(currentUserInitial),
                    style: typography.labelMedium.copyWith(
                      color: colors.textPrimary,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ),
              SizedBox(width: spacing.sm),
              // Campo de comentário
              Expanded(
                child: TextField(
                  key: const ValueKey('task-feed-comment-input'),
                  controller: controller,
                  style: typography.bodyLarge.copyWith(
                    color: colors.textPrimary,
                  ),
                  cursorColor: accentColor,
                  maxLines: null,
                  textInputAction: TextInputAction.send,
                  onSubmitted: (_) => onSubmit(),
                  decoration: InputDecoration(
                    hintText: 'Adicione um comentário...',
                    hintStyle: typography.bodyLarge.copyWith(
                      color: colors.textSecondary,
                    ),
                    isDense: true,
                    filled: true,
                    fillColor: colors.surfaceSecondary,
                    hoverColor: colors.hover,
                    contentPadding: EdgeInsets.symmetric(
                      horizontal: spacing.md,
                      vertical: spacing.sm,
                    ),
                    border: OutlineInputBorder(
                      borderRadius: radius.borderMd,
                      borderSide: borders.sideSubtle(colors.borderSubtle),
                    ),
                    enabledBorder: OutlineInputBorder(
                      borderRadius: radius.borderMd,
                      borderSide: borders.sideSubtle(colors.borderSubtle),
                    ),
                    focusedBorder: OutlineInputBorder(
                      borderRadius: radius.borderMd,
                      borderSide: borders.sideFocus(colors.borderFocus),
                    ),
                  ),
                ),
              ),
              SizedBox(width: spacing.xs),
              // Botão de enviar comentário
              IconButton(
                key: const ValueKey('task-feed-comment-send-button'),
                tooltip: 'Enviar comentário',
                icon: Icon(
                  Icons.send,
                  size: 20,
                  color: accentColor,
                ),
                padding: EdgeInsets.all(spacing.sm),
                constraints: const BoxConstraints(minWidth: 36, minHeight: 36),
                style: ButtonStyle(
                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  shape: WidgetStatePropertyAll(
                    RoundedRectangleBorder(borderRadius: radius.borderSm),
                  ),
                  overlayColor: WidgetStateProperty.resolveWith((states) {
                    if (states.contains(WidgetState.focused)) {
                      return colors.focus;
                    }
                    if (states.contains(WidgetState.hovered)) {
                      return colors.hover;
                    }
                    return null;
                  }),
                  side: WidgetStateProperty.resolveWith((states) {
                    if (states.contains(WidgetState.focused)) {
                      return borders.sideFocus(colors.borderFocus);
                    }
                    return BorderSide.none;
                  }),
                ),
                onPressed: onSubmit,
              ),
            ],
          ),
        ),
      ],
    );
  }
}

/// Provedor opcional de imagem para testes e prévia offline do carrossel do Feed.
/// Quando retorna `null`, o fluxo de produção utiliza [CachedNetworkImage].
typedef TaskFeedImageProviderBuilder = ImageProvider<Object>? Function(
  String imageUrl,
);

/// Carrossel de imagens 1:1 do card do Feed de Atividades (UI-ATIV-005).
///
/// Reutilizado diretamente por [TaskCardsView] e exposto no mesmo arquivo para
/// testes e prévia offline sem rede via [imageProviderBuilder].
class TaskFeedImageCarousel extends StatefulWidget {
  final String taskId;
  final List<String> imagens;
  final PageController? controller;
  final int currentIndex;
  final ValueChanged<int>? onPageChanged;
  final IconData fallbackIcon;
  final TaskFeedImageProviderBuilder? imageProviderBuilder;
  final Widget Function(BuildContext, String, BoxFit)? imageBuilder;
  final String closeLabel;

  const TaskFeedImageCarousel({
    super.key,
    required this.taskId,
    required this.imagens,
    this.controller,
    this.currentIndex = 0,
    this.onPageChanged,
    this.fallbackIcon = Icons.broken_image_outlined,
    this.imageProviderBuilder,
    this.imageBuilder,
    this.closeLabel = 'Fechar visualizador',
  });

  @override
  State<TaskFeedImageCarousel> createState() => _TaskFeedImageCarouselState();
}

class _TaskFeedImageCarouselState extends State<TaskFeedImageCarousel> {
  PageController? _ownedController;
  late int _localIndex = _clampedIndex(widget.currentIndex, widget.imagens.length);

  final FocusNode _photoFocusNode = FocusNode(
    debugLabel: 'Foto do carrossel do Feed',
  );
  final FocusNode _prevFocusNode = FocusNode(
    debugLabel: 'Imagem anterior do Feed',
  );
  final FocusNode _nextFocusNode = FocusNode(
    debugLabel: 'Próxima imagem do Feed',
  );
  bool _photoHasFocus = false;

  static int _clampedIndex(int index, int length) {
    if (length <= 0) return 0;
    return index.clamp(0, length - 1);
  }

  int get _activeIndex {
    final raw = widget.controller != null ? widget.currentIndex : _localIndex;
    return _clampedIndex(raw, widget.imagens.length);
  }

  PageController get _effectiveController {
    if (widget.controller != null) return widget.controller!;
    return _ownedController ??= PageController(initialPage: _activeIndex);
  }

  @override
  void initState() {
    super.initState();
    _photoHasFocus = _photoFocusNode.hasFocus;
    _photoFocusNode.addListener(_handlePhotoFocusChanged);
  }

  @override
  void didUpdateWidget(covariant TaskFeedImageCarousel oldWidget) {
    super.didUpdateWidget(oldWidget);

    if (oldWidget.controller == null && widget.controller != null) {
      _ownedController?.dispose();
      _ownedController = null;
    }

    final safeIndex = _activeIndex;
    if (widget.controller == null && _localIndex != safeIndex) {
      _localIndex = safeIndex;
    }

    final listReduced = widget.imagens.length < oldWidget.imagens.length;
    final outOfRangeParent =
        widget.controller != null &&
        widget.imagens.isNotEmpty &&
        widget.currentIndex >= widget.imagens.length;

    if (widget.imagens.length > 1 && (listReduced || outOfRangeParent)) {
      final controller = _effectiveController;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        if (controller.hasClients) {
          final currentPage = controller.page?.round();
          if (currentPage != null && currentPage != safeIndex) {
            controller.jumpToPage(safeIndex);
          }
        }
        if (outOfRangeParent) {
          widget.onPageChanged?.call(safeIndex);
        }
      });
    } else if (outOfRangeParent) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) {
          widget.onPageChanged?.call(safeIndex);
        }
      });
    }

    final prevDisappearing =
        (widget.imagens.length <= 1 || safeIndex <= 0) &&
        _prevFocusNode.hasFocus;
    final nextDisappearing =
        (widget.imagens.length <= 1 ||
            safeIndex >= widget.imagens.length - 1) &&
        _nextFocusNode.hasFocus;
    if (prevDisappearing || nextDisappearing) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && !_photoFocusNode.hasFocus) {
          _restoreFocusToPhoto();
        }
      });
    }
  }

  @override
  void dispose() {
    _photoFocusNode.removeListener(_handlePhotoFocusChanged);
    _photoFocusNode.dispose();
    _prevFocusNode.dispose();
    _nextFocusNode.dispose();
    _ownedController?.dispose();
    super.dispose();
  }

  void _handlePhotoFocusChanged() {
    final focused = _photoFocusNode.hasFocus;
    if (_photoHasFocus != focused && mounted) {
      setState(() => _photoHasFocus = focused);
    }
  }

  void _restoreFocusToPhoto() {
    if (!mounted || !_photoFocusNode.canRequestFocus) return;
    _photoFocusNode.requestFocus();
  }

  void _handlePageChanged(int index) {
    final safeIndex = _clampedIndex(index, widget.imagens.length);
    final reachedStartWithPrevFocused =
        safeIndex <= 0 && _prevFocusNode.hasFocus;
    final reachedEndWithNextFocused =
        safeIndex >= widget.imagens.length - 1 && _nextFocusNode.hasFocus;
    if (reachedStartWithPrevFocused || reachedEndWithNextFocused) {
      _restoreFocusToPhoto();
    }
    if (widget.controller == null) {
      setState(() => _localIndex = safeIndex);
    }
    widget.onPageChanged?.call(safeIndex);
  }

  void _animateToPage(int targetIndex) {
    if (widget.imagens.length <= 1) return;
    final safeTarget = _clampedIndex(targetIndex, widget.imagens.length);
    final controller = _effectiveController;
    if (!controller.hasClients) return;
    controller.animateToPage(
      safeTarget,
      duration: const Duration(milliseconds: 250),
      curve: Curves.easeInOut,
    );
  }

  void _openFullscreen(int index, {FocusNode? returnFocusTo}) {
    if (widget.imagens.isEmpty) return;
    final safeIndex = _clampedIndex(index, widget.imagens.length);
    final restoreNode = returnFocusTo ?? _photoFocusNode;

    showDialog<void>(
      context: context,
      barrierDismissible: true,
      barrierColor: Colors.black.withValues(alpha: 0.90),
      builder: (dialogContext) {
        return TaskFeedFullscreenImageViewer(
          imagens: widget.imagens,
          initialIndex: safeIndex,
          closeLabel: widget.closeLabel,
          fallbackIcon: widget.fallbackIcon,
          imageProviderBuilder: widget.imageProviderBuilder,
          imageBuilder: widget.imageBuilder,
        );
      },
    ).whenComplete(() {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && restoreNode.canRequestFocus) {
          restoreNode.requestFocus();
        }
      });
    });
  }

  Widget _buildMediaTile(BuildContext context, String imageUrl, int index) {
    return _TaskFeedMediaImage(
      imageUrl: imageUrl,
      fit: BoxFit.cover,
      darkOverlay: false,
      fallbackIcon: widget.fallbackIcon,
      loadingKey: ValueKey('feed-carousel-loading-$index'),
      errorKey: ValueKey('feed-carousel-error-$index'),
      imageProviderBuilder: widget.imageProviderBuilder,
          imageBuilder: widget.imageBuilder,
    );
  }

  @override
  Widget build(BuildContext context) {
    if (widget.imagens.isEmpty) return const SizedBox.shrink();

    final colors = context.tfColors;
    final typography = context.tfTypography;
    final hasMultipleImages = widget.imagens.length > 1;
    final activeIndex = _activeIndex;
    final hasPhotoFocus = _photoFocusNode.hasFocus;
    final showClickableDots = hasMultipleImages && widget.imagens.length <= 10;

    final photoLayer = Positioned.fill(
      key: const ValueKey('feed-carousel-photo-surface'),
      child: FocusTraversalOrder(
        order: const NumericFocusOrder(1),
        child: Semantics(
          button: true,
          focused: hasPhotoFocus,
          label: hasMultipleImages
              ? 'Foto ${activeIndex + 1} de ${widget.imagens.length}, abrir imagem ampliada'
              : 'Abrir imagem ampliada',
          child: FocusableActionDetector(
            focusNode: _photoFocusNode,
            mouseCursor: SystemMouseCursors.click,
            onFocusChange: (focused) {
              if (_photoHasFocus != focused && mounted) {
                setState(() => _photoHasFocus = focused);
              }
            },
            actions: <Type, Action<Intent>>{
              ActivateIntent: CallbackAction<ActivateIntent>(
                onInvoke: (_) {
                  _openFullscreen(activeIndex, returnFocusTo: _photoFocusNode);
                  return null;
                },
              ),
            },
            child: hasMultipleImages
                ? PageView.builder(
                    key: ValueKey('feed-carousel-pageview-${widget.taskId}'),
                    controller: _effectiveController,
                    itemCount: widget.imagens.length,
                    onPageChanged: _handlePageChanged,
                    itemBuilder: (context, index) {
                      return GestureDetector(
                        onTap: () => _openFullscreen(
                          index,
                          returnFocusTo: _photoFocusNode,
                        ),
                        child: _buildMediaTile(
                          context,
                          widget.imagens[index],
                          index,
                        ),
                      );
                    },
                  )
                : GestureDetector(
                    onTap: () => _openFullscreen(
                      0,
                      returnFocusTo: _photoFocusNode,
                    ),
                    child: _buildMediaTile(
                      context,
                      widget.imagens.first,
                      0,
                    ),
                  ),
          ),
        ),
      ),
    );

    return FocusTraversalGroup(
      policy: OrderedTraversalPolicy(),
      child: AspectRatio(
        aspectRatio: 1.0,
        child: DecoratedBox(
          key: const ValueKey('feed-carousel-photo-focus-border'),
          position: DecorationPosition.foreground,
          decoration: BoxDecoration(
            border: hasPhotoFocus
                ? Border.all(
                    color: colors.borderFocus,
                    width: 2.5,
                  )
                : null,
          ),
          child: ColoredBox(
            key: const ValueKey('feed-carousel-surface'),
            color: colors.surfaceSecondary,
            child: LayoutBuilder(
              builder: (context, constraints) {
                return Stack(
                  children: [
                    photoLayer,
                    if (hasMultipleImages && activeIndex > 0)
                      Positioned(
                        key: const ValueKey('feed-carousel-prev-button'),
                        left: 8,
                        top: 0,
                        bottom: 0,
                        child: Center(
                          child: FocusTraversalOrder(
                            order: const NumericFocusOrder(2),
                            child: _FeedCarouselOverlayButton(
                              key: const ValueKey(
                                'feed-carousel-prev-overlay-button',
                              ),
                              focusNode: _prevFocusNode,
                              semanticsLabel: 'Imagem anterior',
                              tooltip: 'Imagem anterior',
                              onPressed: () => _animateToPage(activeIndex - 1),
                              child: const Padding(
                                padding: EdgeInsets.all(6),
                                child: Icon(
                                  Icons.chevron_left,
                                  color: Colors.white,
                                  size: 22,
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                    if (hasMultipleImages &&
                        activeIndex < widget.imagens.length - 1)
                      Positioned(
                        key: const ValueKey('feed-carousel-next-button'),
                        right: 8,
                        top: 0,
                        bottom: 0,
                        child: Center(
                          child: FocusTraversalOrder(
                            order: const NumericFocusOrder(3),
                            child: _FeedCarouselOverlayButton(
                              key: const ValueKey(
                                'feed-carousel-next-overlay-button',
                              ),
                              focusNode: _nextFocusNode,
                              semanticsLabel: 'Próxima imagem',
                              tooltip: 'Próxima imagem',
                              onPressed: () => _animateToPage(activeIndex + 1),
                              child: const Padding(
                                padding: EdgeInsets.all(6),
                                child: Icon(
                                  Icons.chevron_right,
                                  color: Colors.white,
                                  size: 22,
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                    if (hasMultipleImages)
                      Positioned(
                        key: const ValueKey('feed-carousel-indicator'),
                        bottom: 10,
                        left: 8,
                        right: 8,
                        child: Center(
                          child: ConstrainedBox(
                            constraints: BoxConstraints(
                              maxWidth: (constraints.maxWidth - 16)
                                  .clamp(0.0, double.infinity),
                            ),
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10,
                                vertical: 4,
                              ),
                              decoration: BoxDecoration(
                                color: const Color(0xCC0F172A),
                                borderRadius: BorderRadius.circular(16),
                                border: Border.all(color: Colors.white24),
                              ),
                              child: SingleChildScrollView(
                                scrollDirection: Axis.horizontal,
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Text(
                                      showClickableDots
                                          ? '${activeIndex + 1}/${widget.imagens.length}'
                                          : '${activeIndex + 1} / ${widget.imagens.length}',
                                      key: const ValueKey(
                                        'feed-carousel-counter',
                                      ),
                                      style: typography.micro.copyWith(
                                        color: Colors.white,
                                        fontSize: 11,
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                    if (showClickableDots) ...[
                                      const SizedBox(width: 6),
                                      ...List.generate(
                                        widget.imagens.length,
                                        (index) => FocusTraversalOrder(
                                          order: NumericFocusOrder(
                                            4 + index.toDouble(),
                                          ),
                                          child: _FeedCarouselDotButton(
                                            key: ValueKey(
                                              'feed-carousel-dot-$index',
                                            ),
                                            index: index,
                                            total: widget.imagens.length,
                                            isActive: activeIndex == index,
                                            onTap: () => _animateToPage(index),
                                          ),
                                        ),
                                      ),
                                    ],
                                  ],
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                  ],
                );
              },
            ),
          ),
        ),
      ),
    );
  }
}

/// Visualizador ampliado (fullscreen) das imagens do Feed (UI-ATIV-005).
///
/// Gerencia o ciclo completo de [PageController] e foco, suporta zoom/pan via
/// [InteractiveViewer], clique fora para fechar sem fechar ao interagir na foto
/// e fechamento por `Esc` ou botão Fechar.
class TaskFeedFullscreenImageViewer extends StatefulWidget {
  final List<String> imagens;
  final int initialIndex;
  final IconData fallbackIcon;
  final TaskFeedImageProviderBuilder? imageProviderBuilder;
  final Widget Function(BuildContext, String, BoxFit)? imageBuilder;
  final String closeLabel;

  const TaskFeedFullscreenImageViewer({
    super.key,
    required this.imagens,
    required this.initialIndex,
    this.fallbackIcon = Icons.broken_image_outlined,
    this.imageProviderBuilder,
    this.imageBuilder,
    this.closeLabel = 'Fechar visualizador',
  });

  @override
  State<TaskFeedFullscreenImageViewer> createState() =>
      _TaskFeedFullscreenImageViewerState();
}

class _TaskFeedFullscreenImageViewerState
    extends State<TaskFeedFullscreenImageViewer> {
  late final PageController _pageController = PageController(
    initialPage: _clampedIndex(widget.initialIndex, widget.imagens.length),
  );
  late int _currentIndex =
      _clampedIndex(widget.initialIndex, widget.imagens.length);

  final FocusNode _closeFocusNode = FocusNode(
    debugLabel: 'Fechar visualizador do Feed',
  );
  final FocusNode _prevFocusNode = FocusNode(
    debugLabel: 'Imagem anterior (visualizador do Feed)',
  );
  final FocusNode _nextFocusNode = FocusNode(
    debugLabel: 'Próxima imagem (visualizador do Feed)',
  );

  static int _clampedIndex(int index, int length) {
    if (length <= 0) return 0;
    return index.clamp(0, length - 1);
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && _closeFocusNode.canRequestFocus) {
        _closeFocusNode.requestFocus();
      }
    });
  }

  @override
  void didUpdateWidget(covariant TaskFeedFullscreenImageViewer oldWidget) {
    super.didUpdateWidget(oldWidget);
    final safeIndex = _clampedIndex(_currentIndex, widget.imagens.length);
    if (_currentIndex != safeIndex) {
      _currentIndex = safeIndex;
      if (_pageController.hasClients) {
        _pageController.jumpToPage(safeIndex);
      }
    }
  }

  @override
  void dispose() {
    _pageController.dispose();
    _closeFocusNode.dispose();
    _prevFocusNode.dispose();
    _nextFocusNode.dispose();
    super.dispose();
  }

  void _closeViewer() {
    Navigator.of(context).maybePop();
  }

  void _handlePageChanged(int index) {
    final safeIndex = _clampedIndex(index, widget.imagens.length);
    final prevDisappearing = safeIndex <= 0 && _prevFocusNode.hasFocus;
    final nextDisappearing =
        safeIndex >= widget.imagens.length - 1 && _nextFocusNode.hasFocus;
    if (prevDisappearing || nextDisappearing) {
      _closeFocusNode.requestFocus();
    }
    setState(() {
      _currentIndex = safeIndex;
    });
  }

  @override
  Widget build(BuildContext context) {
    if (widget.imagens.isEmpty) {
      return const SizedBox.shrink();
    }

    final safeIndex = _clampedIndex(_currentIndex, widget.imagens.length);

    return CallbackShortcuts(
      bindings: <ShortcutActivator, VoidCallback>{
        const SingleActivator(LogicalKeyboardKey.escape): _closeViewer,
      },
      child: FocusTraversalGroup(
        policy: OrderedTraversalPolicy(),
        child: LayoutBuilder(
          builder: (context, constraints) {
            final horizontalPad = constraints.maxWidth < 420 ? 24.0 : 56.0;
            final verticalPad = constraints.maxHeight < 480 ? 52.0 : 72.0;
            final stageWidth = (constraints.maxWidth - horizontalPad * 2)
                .clamp(0.0, double.infinity);
            final stageHeight = (constraints.maxHeight - verticalPad * 2)
                .clamp(0.0, double.infinity);

            return Stack(
              key: const ValueKey('feed-viewer-stack'),
              children: [
                PageView.builder(
                  key: const ValueKey('feed-viewer-pageview'),
                  controller: _pageController,
                  itemCount: widget.imagens.length,
                  onPageChanged: _handlePageChanged,
                  itemBuilder: (context, index) {
                    return Stack(
                      fit: StackFit.expand,
                      children: [
                        // Clique fora da foto fecha o visualizador sem interceptar swipe
                        Positioned.fill(
                          child: GestureDetector(
                            key: ValueKey('feed-viewer-backdrop-$index'),
                            behavior: HitTestBehavior.opaque,
                            onTap: _closeViewer,
                          ),
                        ),
                        // Foto ajustada à área útil em BoxFit.contain, preservando margem externa clicável
                        Center(
                          child: SizedBox(
                            width: stageWidth,
                            height: stageHeight,
                            child: InteractiveViewer(
                              key: ValueKey('feed-viewer-interactive-$index'),
                              minScale: 0.8,
                              maxScale: 4.0,
                              clipBehavior: Clip.none,
                              child: GestureDetector(
                                key: ValueKey('feed-viewer-photo-hit-$index'),
                                behavior: HitTestBehavior.opaque,
                                onTap: () {},
                                child: _TaskFeedMediaImage(
                                  imageUrl: widget.imagens[index],
                                  fit: BoxFit.contain,
                                  darkOverlay: true,
                                  width: stageWidth,
                                  height: stageHeight,
                                  fallbackIcon: widget.fallbackIcon,
                                  loadingKey: ValueKey(
                                    'feed-viewer-loading-$index',
                                  ),
                                  errorKey: ValueKey(
                                    'feed-viewer-error-$index',
                                  ),
                                  imageProviderBuilder:
                                      widget.imageProviderBuilder,
                                  imageBuilder: widget.imageBuilder,
                                ),
                              ),
                            ),
                          ),
                        ),
                      ],
                    );
                  },
                ),
                // Botão fechar superior
                Positioned(
                  key: const ValueKey('feed-viewer-close-button'),
                  top: 20,
                  right: 20,
                  child: FocusTraversalOrder(
                    order: const NumericFocusOrder(3),
                    child: _FeedCarouselOverlayButton(
                      key: const ValueKey('feed-viewer-close-overlay-button'),
                      focusNode: _closeFocusNode,
                      semanticsLabel: widget.closeLabel,
                      tooltip: widget.closeLabel,
                      onPressed: _closeViewer,
                      child: const Padding(
                        padding: EdgeInsets.all(10),
                        child: Icon(Icons.close, color: Colors.white, size: 24),
                      ),
                    ),
                  ),
                ),
                // Navegação e contador para múltiplas imagens
                if (widget.imagens.length > 1) ...[
                  if (safeIndex > 0)
                    Positioned(
                      key: const ValueKey('feed-viewer-prev-button'),
                      left: 12,
                      top: 0,
                      bottom: 0,
                      child: Center(
                        child: FocusTraversalOrder(
                          order: const NumericFocusOrder(1),
                          child: _FeedCarouselOverlayButton(
                            key: const ValueKey(
                              'feed-viewer-prev-overlay-button',
                            ),
                            focusNode: _prevFocusNode,
                            semanticsLabel: 'Imagem anterior',
                            tooltip: 'Imagem anterior',
                            onPressed: () => _pageController.previousPage(
                              duration: const Duration(milliseconds: 250),
                              curve: Curves.easeInOut,
                            ),
                            child: const Padding(
                              padding: EdgeInsets.all(10),
                              child: Icon(
                                Icons.chevron_left,
                                color: Colors.white,
                                size: 28,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  if (safeIndex < widget.imagens.length - 1)
                    Positioned(
                      key: const ValueKey('feed-viewer-next-button'),
                      right: 12,
                      top: 0,
                      bottom: 0,
                      child: Center(
                        child: FocusTraversalOrder(
                          order: const NumericFocusOrder(2),
                          child: _FeedCarouselOverlayButton(
                            key: const ValueKey(
                              'feed-viewer-next-overlay-button',
                            ),
                            focusNode: _nextFocusNode,
                            semanticsLabel: 'Próxima imagem',
                            tooltip: 'Próxima imagem',
                            onPressed: () => _pageController.nextPage(
                              duration: const Duration(milliseconds: 250),
                              curve: Curves.easeInOut,
                            ),
                            child: const Padding(
                              padding: EdgeInsets.all(10),
                              child: Icon(
                                Icons.chevron_right,
                                color: Colors.white,
                                size: 28,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  Positioned(
                    key: const ValueKey('feed-viewer-counter'),
                    bottom: 20,
                    left: 16,
                    right: 16,
                    child: Center(
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 6,
                        ),
                        decoration: BoxDecoration(
                          color: const Color(0xCC0F172A),
                          borderRadius: BorderRadius.circular(20),
                          border: Border.all(color: Colors.white24),
                        ),
                        child: Text(
                          '${safeIndex + 1} de ${widget.imagens.length}',
                          softWrap: true,
                          style: context.tfTypography.labelSmall.copyWith(
                            color: Colors.white,
                            fontSize: 13,
                            fontWeight: FontWeight.w700,
                            decoration: TextDecoration.none,
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ],
            );
          },
        ),
      ),
    );
  }
}

class _TaskFeedMediaImage extends StatelessWidget {
  final String imageUrl;
  final BoxFit fit;
  final bool darkOverlay;
  final double? width;
  final double? height;
  final IconData fallbackIcon;
  final Key loadingKey;
  final Key errorKey;
  final TaskFeedImageProviderBuilder? imageProviderBuilder;
  final Widget Function(BuildContext, String, BoxFit)? imageBuilder;

  const _TaskFeedMediaImage({
    required this.imageUrl,
    required this.fit,
    required this.darkOverlay,
    this.width,
    this.height,
    required this.fallbackIcon,
    required this.loadingKey,
    required this.errorKey,
    this.imageProviderBuilder,
    this.imageBuilder,
  });

  Widget _buildLoading(BuildContext context) {
    final colors = context.tfColors;
    final typography = context.tfTypography;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final bg = darkOverlay ? const Color(0xFF0F172A) : colors.surfaceSecondary;
    final spinnerColor = darkOverlay
        ? const Color(0xFF93C5FD)
        : (isDark ? colors.info : colors.primary);
    final labelColor =
        darkOverlay ? const Color(0xFFCBD5E1) : colors.textSecondary;

    return Container(
      key: loadingKey,
      color: bg,
      padding: const EdgeInsets.all(16),
      child: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            SizedBox(
              width: 28,
              height: 28,
              child: CircularProgressIndicator(
                strokeWidth: 2.5,
                color: spinnerColor,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              'Carregando imagem...',
              textAlign: TextAlign.center,
              softWrap: true,
              style: typography.bodySmall.copyWith(
                color: labelColor,
                decoration: TextDecoration.none,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildError(BuildContext context) {
    final colors = context.tfColors;
    final typography = context.tfTypography;
    final bg = darkOverlay ? const Color(0xFF0F172A) : colors.surfaceSecondary;
    final iconColor =
        darkOverlay ? const Color(0xFF94A3B8) : colors.textSecondary;
    final titleColor =
        darkOverlay ? const Color(0xFFF1F5F9) : colors.textPrimary;
    final subtitleColor =
        darkOverlay ? const Color(0xFFCBD5E1) : colors.textSecondary;

    return Container(
      key: errorKey,
      color: bg,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 20),
      child: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              darkOverlay ? Icons.broken_image_outlined : fallbackIcon,
              size: 40,
              color: iconColor,
            ),
            const SizedBox(height: 8),
            Text(
              'Imagem indisponível',
              textAlign: TextAlign.center,
              softWrap: true,
              style: typography.labelMedium.copyWith(
                color: titleColor,
                decoration: TextDecoration.none,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              'Não foi possível carregar o arquivo',
              textAlign: TextAlign.center,
              softWrap: true,
              style: typography.bodySmall.copyWith(
                color: subtitleColor,
                decoration: TextDecoration.none,
              ),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final builder = imageBuilder;
    if (builder != null) return builder(context, imageUrl, fit);
    final resolvedWidth = width ?? (darkOverlay ? null : double.infinity);
    final resolvedHeight = height ?? (darkOverlay ? null : double.infinity);
    final ImageProvider<Object> provider = imageProviderBuilder?.call(imageUrl) ??
        (kIsWeb
            ? NetworkImage(imageUrl)
            : CachedNetworkImageProvider(imageUrl));
    return Image(
      key: ValueKey(imageUrl),
      image: provider,
      fit: fit,
      width: resolvedWidth,
      height: resolvedHeight,
      frameBuilder: (context, child, frame, wasSynchronouslyLoaded) {
        if (wasSynchronouslyLoaded || frame != null) return child;
        return _buildLoading(context);
      },
      errorBuilder: (context, error, stackTrace) => _buildError(context),
    );
  }
}

class _FeedCarouselDotButton extends StatefulWidget {
  final int index;
  final int total;
  final bool isActive;
  final VoidCallback onTap;

  const _FeedCarouselDotButton({
    super.key,
    required this.index,
    required this.total,
    required this.isActive,
    required this.onTap,
  });

  @override
  State<_FeedCarouselDotButton> createState() => _FeedCarouselDotButtonState();
}

class _FeedCarouselDotButtonState extends State<_FeedCarouselDotButton> {
  bool _hasFocus = false;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      selected: widget.isActive,
      focused: _hasFocus,
      label: 'Ir para imagem ${widget.index + 1} de ${widget.total}',
      child: Tooltip(
        message: 'Imagem ${widget.index + 1} de ${widget.total}',
        child: Material(
          type: MaterialType.transparency,
          child: InkWell(
            customBorder: const CircleBorder(),
            focusColor: Colors.white30,
            hoverColor: Colors.white24,
            onFocusChange: (focused) {
              if (_hasFocus != focused && mounted) {
                setState(() => _hasFocus = focused);
              }
            },
            onTap: widget.onTap,
            child: Container(
              width: 14,
              height: 14,
              alignment: Alignment.center,
              decoration: _hasFocus
                  ? BoxDecoration(
                      shape: BoxShape.circle,
                      border: Border.all(
                        color: const Color(0xFF93C5FD),
                        width: 1.5,
                      ),
                    )
                  : null,
              child: Container(
                width: widget.isActive ? 7 : 6,
                height: widget.isActive ? 7 : 6,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: widget.isActive
                      ? Colors.white
                      : Colors.white.withValues(alpha: 0.45),
                  border: widget.isActive
                      ? null
                      : Border.all(
                          color: Colors.white.withValues(alpha: 0.65),
                          width: 0.75,
                        ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _FeedCarouselOverlayButton extends StatefulWidget {
  final String semanticsLabel;
  final String tooltip;
  final VoidCallback onPressed;
  final Widget child;
  final FocusNode? focusNode;

  const _FeedCarouselOverlayButton({
    super.key,
    required this.semanticsLabel,
    required this.tooltip,
    required this.onPressed,
    required this.child,
    this.focusNode,
  });

  @override
  State<_FeedCarouselOverlayButton> createState() =>
      _FeedCarouselOverlayButtonState();
}

class _FeedCarouselOverlayButtonState
    extends State<_FeedCarouselOverlayButton> {
  FocusNode? _internalFocusNode;
  bool _hasFocus = false;

  FocusNode get _effectiveFocusNode =>
      widget.focusNode ??
      (_internalFocusNode ??= FocusNode(debugLabel: widget.semanticsLabel));

  @override
  void initState() {
    super.initState();
    final node = _effectiveFocusNode;
    _hasFocus = node.hasFocus;
    node.addListener(_handleFocusChanged);
  }

  @override
  void didUpdateWidget(covariant _FeedCarouselOverlayButton oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.focusNode != widget.focusNode) {
      final oldNode = oldWidget.focusNode ?? _internalFocusNode;
      oldNode?.removeListener(_handleFocusChanged);
      if (oldWidget.focusNode == null && widget.focusNode != null) {
        _internalFocusNode?.dispose();
        _internalFocusNode = null;
      }
      final newNode = _effectiveFocusNode;
      _hasFocus = newNode.hasFocus;
      newNode.addListener(_handleFocusChanged);
    }
  }

  void _handleFocusChanged() {
    final focused = _effectiveFocusNode.hasFocus;
    if (_hasFocus != focused && mounted) {
      setState(() => _hasFocus = focused);
    }
  }

  @override
  void dispose() {
    final node = widget.focusNode ?? _internalFocusNode;
    node?.removeListener(_handleFocusChanged);
    _internalFocusNode?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isFocused = _effectiveFocusNode.hasFocus;
    final borderSide = isFocused
        ? const BorderSide(color: Color(0xFF93C5FD), width: 2.5)
        : const BorderSide(color: Colors.white24, width: 1);

    return Semantics(
      button: true,
      label: widget.semanticsLabel,
      focused: isFocused,
      child: Tooltip(
        message: widget.tooltip,
        child: DecoratedBox(
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            boxShadow: isFocused
                ? const [
                    BoxShadow(
                      color: Color(0xCC93C5FD),
                      blurRadius: 0,
                      spreadRadius: 2,
                    ),
                  ]
                : null,
          ),
          child: Material(
            color: const Color(0xCC0F172A),
            shape: CircleBorder(side: borderSide),
            clipBehavior: Clip.antiAlias,
            child: InkWell(
              focusNode: _effectiveFocusNode,
              customBorder: const CircleBorder(),
              focusColor: Colors.white30,
              hoverColor: Colors.white24,
              onFocusChange: (focused) {
                if (_hasFocus != focused && mounted) {
                  setState(() => _hasFocus = focused);
                }
              },
              onTap: widget.onPressed,
              child: widget.child,
            ),
          ),
        ),
      ),
    );
  }
}

/// Tipo de vínculo SAP exibido nos subdiálogos do Feed de Atividades (UI-ATIV-005).
enum TaskFeedSapDialogKind {
  notas,
  ordens,
  ats,
  sis,
}

/// Callback disparado ao copiar o identificador de um registro SAP no Feed.
typedef TaskFeedSapCopyCallback = void Function(
  String value,
  String feedbackMessage,
);

/// Diálogo compartilhado TFDS para os 4 subdiálogos de vínculos SAP do Feed
/// (Notas SAP, Ordens, ATs e SIs) — UI-ATIV-005.
///
/// Reutilizado diretamente pela entrada real de [TaskCardsView] e exposto no
/// mesmo arquivo para testes e prévia offline com modelos sintéticos, sem
/// dependência de serviços ou Supabase.
class TaskFeedSapLinksDialog extends StatelessWidget {
  final TaskFeedSapDialogKind kind;
  final Task task;
  final List<NotaSAP> notas;
  final List<Ordem> ordens;
  final List<AT> ats;
  final List<SI> sis;
  final TaskFeedSapCopyCallback onCopy;

  const TaskFeedSapLinksDialog.notas({
    super.key,
    required this.notas,
    required this.task,
    required this.onCopy,
  })  : kind = TaskFeedSapDialogKind.notas,
        ordens = const [],
        ats = const [],
        sis = const [];

  const TaskFeedSapLinksDialog.ordens({
    super.key,
    required this.ordens,
    required this.task,
    required this.onCopy,
  })  : kind = TaskFeedSapDialogKind.ordens,
        notas = const [],
        ats = const [],
        sis = const [];

  const TaskFeedSapLinksDialog.ats({
    super.key,
    required this.ats,
    required this.task,
    required this.onCopy,
  })  : kind = TaskFeedSapDialogKind.ats,
        notas = const [],
        ordens = const [],
        sis = const [];

  const TaskFeedSapLinksDialog.sis({
    super.key,
    required this.sis,
    required this.task,
    required this.onCopy,
  })  : kind = TaskFeedSapDialogKind.sis,
        notas = const [],
        ordens = const [],
        ats = const [];

  /// Formata datas de campos SAP preservando o padrão `DD/MM/AAAA`.
  static String formatDate(DateTime date) {
    return '${date.day.toString().padLeft(2, '0')}/${date.month.toString().padLeft(2, '0')}/${date.year}';
  }

  /// Resolve par `(bg, fg, border)` de alto contraste (>= 4.5:1) para chips de
  /// Status Sistema em Claro, Escuro e AXIA.
  static ({Color bg, Color fg, Color border}) resolveStatusSistemaColors(
    String? statusSistema, {
    required Color surface,
    required Color surfaceSecondary,
    required Color borderSubtle,
    required bool isDark,
  }) {
    final status = (statusSistema ?? '').toUpperCase();
    if (status.contains('MSPR')) {
      final tint = isDark ? const Color(0xFFFB923C) : const Color(0xFFEA580C);
      return (
        bg: Color.alphaBlend(
          tint.withValues(alpha: isDark ? 0.22 : 0.12),
          surface,
        ),
        fg: isDark ? const Color(0xFFFED7AA) : const Color(0xFF9A3412),
        border: tint.withValues(alpha: isDark ? 0.50 : 0.38),
      );
    }
    if (status.contains('MSPN')) {
      final tint = isDark ? const Color(0xFF60A5FA) : const Color(0xFF2563EB);
      return (
        bg: Color.alphaBlend(
          tint.withValues(alpha: isDark ? 0.22 : 0.12),
          surface,
        ),
        fg: isDark ? const Color(0xFFBFDBFE) : const Color(0xFF1D4ED8),
        border: tint.withValues(alpha: isDark ? 0.50 : 0.38),
      );
    }
    if (status.contains('MECE') || status.contains('CONC')) {
      final tint = isDark ? const Color(0xFF4ADE80) : const Color(0xFF16A34A);
      return (
        bg: Color.alphaBlend(
          tint.withValues(alpha: isDark ? 0.22 : 0.12),
          surface,
        ),
        fg: isDark ? const Color(0xFFBBF7D0) : const Color(0xFF166534),
        border: tint.withValues(alpha: isDark ? 0.50 : 0.38),
      );
    }
    return (
      bg: surfaceSecondary,
      fg: isDark ? const Color(0xFFE2E8F0) : const Color(0xFF1E3A5F),
      border: borderSubtle,
    );
  }

  /// Resolve par sólido `(bg, fg)` de alto contraste (>= 4.5:1) para chips de
  /// Status Usuário em Claro, Escuro e AXIA.
  static ({Color bg, Color fg}) resolveStatusUsuarioColors(
    String? statusUsuario,
  ) {
    final status = (statusUsuario ?? '').toUpperCase();
    if (status.contains('CONC')) {
      return (bg: const Color(0xFF166534), fg: Colors.white);
    }
    if (status.contains('CADU') || status.contains('CAIM')) {
      return (bg: const Color(0xFF475569), fg: Colors.white);
    }
    if (status.contains('REGI')) {
      return (bg: const Color(0xFFC2410C), fg: Colors.white);
    }
    if (status.contains('EMAM')) {
      return (bg: const Color(0xFFFACC15), fg: const Color(0xFF0F172A));
    }
    if (status.contains('ANLS')) {
      return (bg: const Color(0xFF1D4ED8), fg: Colors.white);
    }
    return (bg: const Color(0xFF475569), fg: Colors.white);
  }

  String get _dialogTitle => switch (kind) {
    TaskFeedSapDialogKind.notas => 'Notas SAP Vinculadas',
    TaskFeedSapDialogKind.ordens => 'Ordens Vinculadas',
    TaskFeedSapDialogKind.ats => 'ATs Vinculadas',
    TaskFeedSapDialogKind.sis => 'SIs Vinculadas',
  };

  IconData get _headerIcon => switch (kind) {
    TaskFeedSapDialogKind.notas => Icons.description,
    TaskFeedSapDialogKind.ordens => Icons.receipt_long,
    TaskFeedSapDialogKind.ats => Icons.assignment,
    TaskFeedSapDialogKind.sis => Icons.info,
  };

  Color _accentColor(bool isDark) => switch (kind) {
    TaskFeedSapDialogKind.notas =>
      isDark ? const Color(0xFF93C5FD) : const Color(0xFF1D4ED8),
    TaskFeedSapDialogKind.ordens =>
      isDark ? const Color(0xFFFDBA74) : const Color(0xFFC2410C),
    TaskFeedSapDialogKind.ats =>
      isDark ? const Color(0xFFD8B4FE) : const Color(0xFF7E22CE),
    TaskFeedSapDialogKind.sis =>
      isDark ? const Color(0xFF5EEAD4) : const Color(0xFF0F766E),
  };

  int get _itemCount => switch (kind) {
    TaskFeedSapDialogKind.notas => notas.length,
    TaskFeedSapDialogKind.ordens => ordens.length,
    TaskFeedSapDialogKind.ats => ats.length,
    TaskFeedSapDialogKind.sis => sis.length,
  };

  /// Resolve pares efetivamente renderizados `(bg, fg, border)` de alto
  /// contraste (>= 4.5:1) para as cápsulas de contagem do cabeçalho de Notas
  /// SAP e Ordens nos temas Claro, Escuro e AXIA.
  static ({
    ({Color bg, Color fg, Color border}) total,
    ({Color bg, Color fg, Color border}) emAberto,
    ({Color bg, Color fg, Color border}) concluidas,
  }) resolveHeaderBadgeColors({
    required TFSemanticColors colors,
    required bool isDark,
  }) {
    final total = (
      bg: colors.surfaceSecondary,
      fg: colors.textPrimary,
      border: colors.borderSubtle,
    );
    final emAberto = (
      bg: Color.alphaBlend(
        colors.warning.withValues(alpha: isDark ? 0.22 : 0.14),
        colors.surface,
      ),
      fg: isDark ? const Color(0xFFFEF3C7) : const Color(0xFF92400E),
      border: colors.warning.withValues(alpha: isDark ? 0.45 : 0.40),
    );
    final concluidas = (
      bg: Color.alphaBlend(
        colors.success.withValues(alpha: isDark ? 0.22 : 0.14),
        colors.surface,
      ),
      fg: isDark ? const Color(0xFFD1FAE5) : const Color(0xFF166534),
      border: colors.success.withValues(alpha: isDark ? 0.45 : 0.38),
    );
    return (total: total, emAberto: emAberto, concluidas: concluidas);
  }

  Widget? _buildHeaderBadges({
    required TFSemanticColors colors,
    required TFTypography typography,
    required TFRadius radius,
    required bool isDark,
  }) {
    final int total;
    final int emAberto;
    final int concluidas;

    switch (kind) {
      case TaskFeedSapDialogKind.notas:
        total = notas.length;
        emAberto = notas.where((n) => n.estaAberta).length;
        concluidas = notas.where((n) => n.estaConcluida).length;
        break;
      case TaskFeedSapDialogKind.ordens:
        total = ordens.length;
        emAberto = ordens.where((o) => o.estaAberta).length;
        concluidas = ordens.where((o) => o.estaConcluida).length;
        break;
      case TaskFeedSapDialogKind.ats:
      case TaskFeedSapDialogKind.sis:
        return null;
    }

    final palette = resolveHeaderBadgeColors(colors: colors, isDark: isDark);

    Widget buildPill({
      required Key key,
      required String label,
      required ({Color bg, Color fg, Color border}) style,
    }) {
      return Container(
        key: key,
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
        decoration: BoxDecoration(
          color: style.bg,
          borderRadius: radius.borderMd,
          border: Border.all(color: style.border),
        ),
        child: Text(
          label,
          style: typography.labelMedium.copyWith(
            color: style.fg,
            fontWeight: FontWeight.w700,
          ),
        ),
      );
    }

    return Wrap(
      key: const ValueKey('sap-dialog-header-badges'),
      spacing: 6,
      runSpacing: 4,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        buildPill(
          key: const ValueKey('sap-dialog-badge-total'),
          label: '$total',
          style: palette.total,
        ),
        buildPill(
          key: const ValueKey('sap-dialog-badge-open'),
          label:
              'Em aberto: $emAberto (${VinculadasStatusBadges.formatPercentual(emAberto, total)})',
          style: palette.emAberto,
        ),
        buildPill(
          key: const ValueKey('sap-dialog-badge-done'),
          label:
              'Concluídas: $concluidas (${VinculadasStatusBadges.formatPercentual(concluidas, total)})',
          style: palette.concluidas,
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.tfColors;
    final typography = context.tfTypography;
    final spacing = context.tfSpacing;
    final radius = context.tfRadius;
    final borders = context.tfBorders;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final accent = _accentColor(isDark);
    final accentTintBg = Color.alphaBlend(
      accent.withValues(alpha: isDark ? 0.20 : 0.12),
      colors.surface,
    );
    final accentBorder = accent.withValues(alpha: isDark ? 0.45 : 0.32);

    final mediaSize = MediaQuery.sizeOf(context);
    final isCompact = mediaSize.width < 420;
    final dialogWidth = isCompact
        ? (mediaSize.width - 24).clamp(260.0, 760.0)
        : (mediaSize.width * 0.9).clamp(320.0, 760.0);
    final dialogMaxHeight = mediaSize.height * (isCompact ? 0.90 : 0.84);
    final badges = _buildHeaderBadges(
      colors: colors,
      typography: typography,
      radius: radius,
      isDark: isDark,
    );

    return CallbackShortcuts(
      bindings: <ShortcutActivator, VoidCallback>{
        const SingleActivator(LogicalKeyboardKey.escape): () =>
            Navigator.of(context).maybePop(),
      },
      child: Dialog(
        key: ValueKey('sap-dialog-${kind.name}'),
        insetPadding: EdgeInsets.symmetric(
          horizontal: isCompact ? 12 : 24,
          vertical: isCompact ? 16 : 24,
        ),
        backgroundColor: colors.surface,
        elevation: 0,
        clipBehavior: Clip.antiAlias,
        shape: RoundedRectangleBorder(
          borderRadius: radius.borderLg,
          side: borders.sideSubtle(colors.borderDefault),
        ),
        child: SizedBox(
          width: dialogWidth,
          child: ConstrainedBox(
            constraints: BoxConstraints(maxHeight: dialogMaxHeight),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // Faixa sutil de identidade visual no topo
                ColoredBox(
                  color: accent,
                  child: const SizedBox(height: 3),
                ),
                // Cabeçalho compartilhado TFDS
                Container(
                  key: const ValueKey('sap-dialog-header'),
                  color: colors.surface,
                  padding: EdgeInsets.fromLTRB(
                    isCompact ? spacing.md : spacing.lg,
                    isCompact ? spacing.md : spacing.lg,
                    isCompact ? spacing.sm : spacing.md,
                    isCompact ? spacing.sm + 2 : spacing.md,
                  ),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Container(
                        width: isCompact ? 36 : 40,
                        height: isCompact ? 36 : 40,
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          color: accentTintBg,
                          borderRadius: radius.borderSm,
                          border: Border.all(color: accentBorder),
                        ),
                        child: Icon(
                          _headerIcon,
                          color: accent,
                          size: isCompact ? 20 : 22,
                        ),
                      ),
                      SizedBox(width: spacing.md),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              _dialogTitle,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: typography.sectionTitle.copyWith(
                                color: colors.textPrimary,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            SizedBox(height: spacing.xxs),
                            Tooltip(
                              message: 'Tarefa: ${task.tarefa}',
                              child: Text(
                                'Tarefa: ${task.tarefa}',
                                key: const ValueKey('sap-dialog-task-subtitle'),
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: typography.bodySmall.copyWith(
                                  color: colors.textSecondary,
                                ),
                              ),
                            ),
                            if (badges != null) ...[
                              SizedBox(height: spacing.xs + 2),
                              badges,
                            ],
                          ],
                        ),
                      ),
                      SizedBox(width: spacing.xs),
                      IconButton(
                        key: const ValueKey('sap-dialog-close-button'),
                        tooltip: 'Fechar diálogo',
                        icon: Icon(
                          Icons.close,
                          color: colors.textPrimary,
                          size: 20,
                        ),
                        padding: EdgeInsets.all(spacing.sm),
                        constraints: const BoxConstraints(
                          minWidth: 36,
                          minHeight: 36,
                        ),
                        style: ButtonStyle(
                          tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                          shape: WidgetStatePropertyAll(
                            RoundedRectangleBorder(
                              borderRadius: radius.borderSm,
                            ),
                          ),
                          overlayColor: WidgetStateProperty.resolveWith((
                            states,
                          ) {
                            if (states.contains(WidgetState.focused)) {
                              return colors.focus;
                            }
                            if (states.contains(WidgetState.hovered)) {
                              return colors.hover;
                            }
                            return null;
                          }),
                          side: WidgetStateProperty.resolveWith((states) {
                            if (states.contains(WidgetState.focused)) {
                              return borders.sideFocus(colors.borderFocus);
                            }
                            return BorderSide.none;
                          }),
                        ),
                        onPressed: () => Navigator.of(context).maybePop(),
                      ),
                    ],
                  ),
                ),
                Divider(
                  height: 1,
                  thickness: borders.widthSubtle,
                  color: colors.borderSubtle,
                ),
                // Lista rolável de registros vinculados
                Expanded(
                  child: ColoredBox(
                    color: colors.background,
                    child: ListView.builder(
                      key: const ValueKey('sap-dialog-list'),
                      padding: EdgeInsets.all(
                        isCompact ? spacing.md : spacing.lg,
                      ),
                      itemCount: _itemCount,
                      itemBuilder: (context, index) => _buildItemCard(
                        context: context,
                        index: index,
                        accent: accent,
                        accentTintBg: accentTintBg,
                        accentBorder: accentBorder,
                        isDark: isDark,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildItemCard({
    required BuildContext context,
    required int index,
    required Color accent,
    required Color accentTintBg,
    required Color accentBorder,
    required bool isDark,
  }) {
    switch (kind) {
      case TaskFeedSapDialogKind.notas:
        return _buildNotaCard(
          context: context,
          nota: notas[index],
          index: index,
          accent: accent,
          accentTintBg: accentTintBg,
          accentBorder: accentBorder,
          isDark: isDark,
        );
      case TaskFeedSapDialogKind.ordens:
        return _buildOrdemCard(
          context: context,
          ordem: ordens[index],
          index: index,
          accent: accent,
          accentTintBg: accentTintBg,
          accentBorder: accentBorder,
          isDark: isDark,
        );
      case TaskFeedSapDialogKind.ats:
        return _buildATCard(
          context: context,
          at: ats[index],
          index: index,
          accent: accent,
          accentTintBg: accentTintBg,
          accentBorder: accentBorder,
        );
      case TaskFeedSapDialogKind.sis:
        return _buildSICard(
          context: context,
          si: sis[index],
          index: index,
          accent: accent,
          accentTintBg: accentTintBg,
          accentBorder: accentBorder,
        );
    }
  }

  Widget _buildNotaCard({
    required BuildContext context,
    required NotaSAP nota,
    required int index,
    required Color accent,
    required Color accentTintBg,
    required Color accentBorder,
    required bool isDark,
  }) {
    final statusSis = nota.statusSistema?.trim();
    final statusUsu = nota.statusUsuario?.trim();
    final sala = nota.sala?.trim();
    final descricao = nota.descricao?.trim();
    final local = nota.localInstalacao?.trim();

    return _TaskFeedSapExpandableCard(
      cardId: 'nota-$index',
      leadingIcon: Icons.description_outlined,
      accent: accent,
      accentTintBg: accentTintBg,
      accentBorder: accentBorder,
      copyIcon: Icons.copy_rounded,
      copyTooltip: 'Copiar nota',
      semanticsLabel: 'Nota ${nota.nota}',
      onCopy: () => onCopy(nota.nota, 'Nota copiada!'),
      summary: _buildRichSummary(
        context: context,
        title: 'Nota: ${nota.nota}',
        accent: accent,
        tipo: nota.tipo,
        statusSis: statusSis,
        statusUsu: statusUsu,
        sala: sala,
        descricao: descricao,
        local: local,
        isDark: isDark,
      ),
      details: [
        _SapDetailField('Tipo', nota.tipo),
        _SapDetailField('Status Sistema', nota.statusSistema),
        _SapDetailField('Status Usuário', nota.statusUsuario),
        _SapDetailField('Descrição', nota.descricao),
        _SapDetailField('Local Instalação', nota.localInstalacao),
        _SapDetailField('Sala', nota.sala),
        _SapDetailField('Ordem', nota.ordem),
        _SapDetailField('GPM', nota.gpm),
        _SapDetailField('Centro Trabalho', nota.centroTrabalhoResponsavel),
        if (nota.inicioDesejado != null)
          _SapDetailField('Início Desejado', formatDate(nota.inicioDesejado!)),
        if (nota.conclusaoDesejada != null)
          _SapDetailField(
            'Conclusão Desejada',
            formatDate(nota.conclusaoDesejada!),
          ),
      ],
    );
  }

  Widget _buildOrdemCard({
    required BuildContext context,
    required Ordem ordem,
    required int index,
    required Color accent,
    required Color accentTintBg,
    required Color accentBorder,
    required bool isDark,
  }) {
    final statusSis = ordem.statusSistema?.trim();
    final statusUsu = ordem.statusUsuario?.trim();
    final sala = ordem.sala?.trim();
    final descricao = (ordem.textoBreve?.trim().isNotEmpty == true)
        ? ordem.textoBreve!.trim()
        : ordem.denominacaoObjeto?.trim();
    final local = (ordem.localInstalacao?.trim().isNotEmpty == true)
        ? ordem.localInstalacao!.trim()
        : (ordem.denominacaoLocalInstalacao?.trim().isNotEmpty == true
            ? ordem.denominacaoLocalInstalacao!.trim()
            : ordem.local?.trim());

    return _TaskFeedSapExpandableCard(
      cardId: 'ordem-$index',
      leadingIcon: Icons.receipt_long_outlined,
      accent: accent,
      accentTintBg: accentTintBg,
      accentBorder: accentBorder,
      copyIcon: Icons.copy_rounded,
      copyTooltip: 'Copiar ordem',
      semanticsLabel: 'Ordem ${ordem.ordem}',
      onCopy: () => onCopy(ordem.ordem, 'Ordem copiada!'),
      summary: _buildRichSummary(
        context: context,
        title: 'Ordem: ${ordem.ordem}',
        accent: accent,
        tipo: ordem.tipo,
        statusSis: statusSis,
        statusUsu: statusUsu,
        sala: sala,
        descricao: descricao,
        local: local,
        isDark: isDark,
      ),
      details: [
        _SapDetailField('Tipo', ordem.tipo),
        _SapDetailField('Status Sistema', ordem.statusSistema),
        _SapDetailField('Status Usuário', ordem.statusUsuario),
        _SapDetailField('Texto Breve', ordem.textoBreve),
        _SapDetailField('Denominação Local', ordem.denominacaoLocalInstalacao),
        _SapDetailField('Denominação Objeto', ordem.denominacaoObjeto),
        _SapDetailField('Local Instalação', ordem.localInstalacao),
        _SapDetailField('Sala', ordem.sala),
        _SapDetailField('Local', ordem.local),
        if (ordem.tolerancia != null)
          _SapDetailField('Tolerância', formatDate(ordem.tolerancia!)),
        _SapDetailField('Código SI', ordem.codigoSI),
        _SapDetailField('GPM', ordem.gpm),
        if (ordem.inicioBase != null)
          _SapDetailField('Início Base', formatDate(ordem.inicioBase!)),
        if (ordem.fimBase != null)
          _SapDetailField('Fim Base', formatDate(ordem.fimBase!)),
      ],
    );
  }

  Widget _buildATCard({
    required BuildContext context,
    required AT at,
    required int index,
    required Color accent,
    required Color accentTintBg,
    required Color accentBorder,
  }) {
    final colors = context.tfColors;
    final typography = context.tfTypography;
    final spacing = context.tfSpacing;

    return _TaskFeedSapExpandableCard(
      cardId: 'at-$index',
      leadingIcon: Icons.assignment,
      accent: accent,
      accentTintBg: accentTintBg,
      accentBorder: accentBorder,
      copyIcon: Icons.copy,
      copyTooltip: 'Copiar AT',
      semanticsLabel: 'AT ${at.autorzTrab}',
      onCopy: () => onCopy(at.autorzTrab, 'AT copiada!'),
      summary: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            'AT: ${at.autorzTrab}',
            softWrap: true,
            style: typography.cardTitle.copyWith(
              fontSize: 15,
              fontWeight: FontWeight.w700,
              color: accent,
            ),
          ),
          if (at.statusSistema != null) ...[
            SizedBox(height: spacing.xxs),
            Text(
              'Status: ${at.statusSistema}',
              softWrap: true,
              style: typography.bodySmall.copyWith(
                color: colors.textSecondary,
              ),
            ),
          ],
        ],
      ),
      details: [
        _SapDetailField('Edificação', at.edificacao),
        _SapDetailField('Status Sistema', at.statusSistema),
        _SapDetailField('Status Usuário', at.statusUsuario),
        _SapDetailField('Texto Breve', at.textoBreve),
        _SapDetailField('Local Instalação', at.localInstalacao),
        _SapDetailField('Centro Trabalho', at.cntrTrab),
        _SapDetailField('Cen', at.cen),
        _SapDetailField('SI', at.si),
        if (at.dataInicio != null)
          _SapDetailField('Data Início', formatDate(at.dataInicio!)),
        if (at.dataFim != null)
          _SapDetailField('Data Fim', formatDate(at.dataFim!)),
      ],
    );
  }

  Widget _buildSICard({
    required BuildContext context,
    required SI si,
    required int index,
    required Color accent,
    required Color accentTintBg,
    required Color accentBorder,
  }) {
    final colors = context.tfColors;
    final typography = context.tfTypography;
    final spacing = context.tfSpacing;

    final subtitleParts = <String>[
      if (si.tipo != null) 'Tipo: ${si.tipo}',
      if (si.resumoPeriodo != null) si.resumoPeriodo!,
    ];

    return _TaskFeedSapExpandableCard(
      cardId: 'si-$index',
      leadingIcon: Icons.info,
      accent: accent,
      accentTintBg: accentTintBg,
      accentBorder: accentBorder,
      copyIcon: Icons.copy,
      copyTooltip: 'Copiar SI',
      semanticsLabel: 'SI ${si.solicitacao}',
      onCopy: () => onCopy(si.solicitacao, 'SI copiada!'),
      summary: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            'SI: ${si.solicitacao}',
            softWrap: true,
            style: typography.cardTitle.copyWith(
              fontSize: 15,
              fontWeight: FontWeight.w700,
              color: accent,
            ),
          ),
          if (subtitleParts.isNotEmpty) ...[
            SizedBox(height: spacing.xxs),
            Text(
              subtitleParts.join(' · '),
              softWrap: true,
              style: typography.bodySmall.copyWith(
                color: colors.textSecondary,
              ),
            ),
          ],
        ],
      ),
      details: [
        _SapDetailField('Tipo', si.tipo),
        _SapDetailField('Status Sistema', si.statusSistema),
        _SapDetailField('Status Usuário', si.statusUsuario),
        _SapDetailField('Texto Breve', si.textoBreve),
        _SapDetailField('Local Instalação', si.localInstalacao),
        _SapDetailField('Criado Por', si.criadoPor),
        _SapDetailField('Centro Trabalho', si.cntrTrab),
        _SapDetailField('Cen', si.cen),
        _SapDetailField('Atrib AT', si.atribAT),
        if (si.dataInicio != null)
          _SapDetailField('Data Início', formatDate(si.dataInicio!)),
        if (si.horaInicioFormatada != null)
          _SapDetailField('Hora Início', si.horaInicioFormatada),
        if (si.dataFim != null)
          _SapDetailField('Data Fim', formatDate(si.dataFim!)),
        if (si.horaFimFormatada != null)
          _SapDetailField('Hora Fim', si.horaFimFormatada),
      ],
    );
  }

  Widget _buildRichSummary({
    required BuildContext context,
    required String title,
    required Color accent,
    required String? tipo,
    required String? statusSis,
    required String? statusUsu,
    required String? sala,
    required String? descricao,
    required String? local,
    required bool isDark,
  }) {
    final colors = context.tfColors;
    final typography = context.tfTypography;
    final spacing = context.tfSpacing;
    final radius = context.tfRadius;
    final borders = context.tfBorders;

    final salaTint = isDark ? const Color(0xFF818CF8) : const Color(0xFF4338CA);
    final salaBg = Color.alphaBlend(
      salaTint.withValues(alpha: isDark ? 0.20 : 0.10),
      colors.surface,
    );
    final salaFg = isDark ? const Color(0xFFC7D2FE) : const Color(0xFF3730A3);
    final salaBorder = salaTint.withValues(alpha: isDark ? 0.45 : 0.30);

    return Wrap(
      spacing: spacing.sm,
      runSpacing: spacing.xs + 2,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        Text(
          title,
          softWrap: true,
          style: typography.cardTitle.copyWith(
            fontSize: 15,
            fontWeight: FontWeight.w700,
            color: accent,
          ),
        ),
        if (tipo != null && tipo.isNotEmpty)
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
            decoration: BoxDecoration(
              color: colors.surfaceSecondary,
              borderRadius: radius.borderXs,
              border: borders.allSubtle(colors.borderSubtle),
            ),
            child: Text(
              tipo,
              style: typography.labelSmall.copyWith(
                fontWeight: FontWeight.w700,
                color: colors.textPrimary,
              ),
            ),
          ),
        if (statusSis != null && statusSis.isNotEmpty)
          Builder(
            builder: (_) {
              final chip = resolveStatusSistemaColors(
                statusSis,
                surface: colors.surface,
                surfaceSecondary: colors.surfaceSecondary,
                borderSubtle: colors.borderSubtle,
                isDark: isDark,
              );
              return Container(
                padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                decoration: BoxDecoration(
                  color: chip.bg,
                  borderRadius: radius.borderXs,
                  border: Border.all(color: chip.border),
                ),
                child: Text(
                  statusSis,
                  softWrap: true,
                  style: typography.labelSmall.copyWith(
                    color: chip.fg,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              );
            },
          ),
        if (statusUsu != null && statusUsu.isNotEmpty)
          Builder(
            builder: (_) {
              final chip = resolveStatusUsuarioColors(statusUsu);
              return Container(
                padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                decoration: BoxDecoration(
                  color: chip.bg,
                  borderRadius: radius.borderXs,
                ),
                child: Text(
                  statusUsu,
                  softWrap: true,
                  style: typography.labelSmall.copyWith(
                    color: chip.fg,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              );
            },
          ),
        if (sala != null && sala.isNotEmpty)
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
            decoration: BoxDecoration(
              color: salaBg,
              borderRadius: radius.borderXs,
              border: Border.all(color: salaBorder),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(Icons.meeting_room_outlined, size: 13, color: salaFg),
                const SizedBox(width: 4),
                Flexible(
                  child: Text(
                    'Sala: $sala',
                    softWrap: true,
                    style: typography.labelSmall.copyWith(
                      fontWeight: FontWeight.w600,
                      color: salaFg,
                    ),
                  ),
                ),
              ],
            ),
          ),
        if (descricao != null && descricao.isNotEmpty)
          Text(
            descricao,
            softWrap: true,
            style: typography.bodyMedium.copyWith(
              fontWeight: FontWeight.w600,
              color: colors.textPrimary,
            ),
          ),
        if (local != null && local.isNotEmpty)
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
            decoration: BoxDecoration(
              color: colors.surfaceSecondary,
              borderRadius: radius.borderXs,
              border: borders.allSubtle(colors.borderSubtle),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  Icons.location_on_outlined,
                  size: 13,
                  color: colors.textSecondary,
                ),
                const SizedBox(width: 4),
                Flexible(
                  child: Text(
                    local,
                    softWrap: true,
                    style: typography.labelSmall.copyWith(
                      fontWeight: FontWeight.w500,
                      color: colors.textSecondary,
                    ),
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  }
}

@immutable
class _SapDetailField {
  final String label;
  final String? value;

  const _SapDetailField(this.label, this.value);
}

class _TaskFeedSapExpandableCard extends StatefulWidget {
  final String cardId;
  final IconData leadingIcon;
  final Color accent;
  final Color accentTintBg;
  final Color accentBorder;
  final IconData copyIcon;
  final String copyTooltip;
  final String semanticsLabel;
  final VoidCallback onCopy;
  final Widget summary;
  final List<_SapDetailField> details;

  const _TaskFeedSapExpandableCard({
    required this.cardId,
    required this.leadingIcon,
    required this.accent,
    required this.accentTintBg,
    required this.accentBorder,
    required this.copyIcon,
    required this.copyTooltip,
    required this.semanticsLabel,
    required this.onCopy,
    required this.summary,
    required this.details,
  });

  @override
  State<_TaskFeedSapExpandableCard> createState() =>
      _TaskFeedSapExpandableCardState();
}

class _TaskFeedSapExpandableCardState
    extends State<_TaskFeedSapExpandableCard> {
  bool _isExpanded = false;
  bool _toggleHasFocus = false;

  void _toggleExpanded() {
    setState(() {
      _isExpanded = !_isExpanded;
    });
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.tfColors;
    final typography = context.tfTypography;
    final spacing = context.tfSpacing;
    final radius = context.tfRadius;
    final borders = context.tfBorders;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final copyAccent = isDark ? colors.info : colors.primary;

    final visibleDetails = widget.details
        .where((d) => d.value != null && d.value!.isNotEmpty)
        .toList();

    return Container(
      key: ValueKey('sap-card-${widget.cardId}'),
      margin: EdgeInsets.only(bottom: spacing.md),
      decoration: BoxDecoration(
        color: colors.surface,
        borderRadius: radius.borderMd,
        border: Border.all(
          color: _isExpanded ? widget.accentBorder : colors.borderDefault,
          width: borders.widthSubtle,
        ),
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Controle independente de expansão (separado do botão Copiar)
              Expanded(
                child: Semantics(
                  button: true,
                  expanded: _isExpanded,
                  label:
                      '${widget.semanticsLabel}, ${_isExpanded ? "recolher detalhes" : "expandir detalhes"}',
                  child: Material(
                    type: MaterialType.transparency,
                    child: InkWell(
                      key: ValueKey('sap-card-toggle-${widget.cardId}'),
                      onTap: _toggleExpanded,
                      focusColor: colors.focus,
                      hoverColor: colors.hover,
                      onFocusChange: (focused) {
                        if (_toggleHasFocus != focused && mounted) {
                          setState(() => _toggleHasFocus = focused);
                        }
                      },
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          border: _toggleHasFocus
                              ? Border.all(
                                  color: colors.borderFocus,
                                  width: borders.widthFocus,
                                )
                              : null,
                          borderRadius: radius.borderMd,
                        ),
                        child: Padding(
                          padding: EdgeInsets.fromLTRB(
                            spacing.md,
                            spacing.md,
                            spacing.sm,
                            spacing.md,
                          ),
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Container(
                                width: 34,
                                height: 34,
                                alignment: Alignment.center,
                                decoration: BoxDecoration(
                                  color: widget.accentTintBg,
                                  borderRadius: radius.borderSm,
                                  border: Border.all(
                                    color: widget.accentBorder,
                                  ),
                                ),
                                child: Icon(
                                  widget.leadingIcon,
                                  color: widget.accent,
                                  size: 18,
                                ),
                              ),
                              SizedBox(width: spacing.sm + 2),
                              Expanded(child: widget.summary),
                              SizedBox(width: spacing.xs),
                              Padding(
                                padding: const EdgeInsets.only(top: 2),
                                child: Icon(
                                  _isExpanded
                                      ? Icons.expand_less
                                      : Icons.expand_more,
                                  size: 20,
                                  color: colors.textSecondary,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
              // Botão Copiar como irmão: acionamento por clique ou teclado nunca expande o card
              Padding(
                padding: EdgeInsets.only(
                  top: spacing.sm,
                  right: spacing.sm,
                ),
                child: IconButton(
                  key: ValueKey('sap-card-copy-${widget.cardId}'),
                  tooltip: widget.copyTooltip,
                  icon: Icon(
                    widget.copyIcon,
                    size: 18,
                    color: copyAccent,
                  ),
                  padding: EdgeInsets.all(spacing.sm),
                  constraints: const BoxConstraints(
                    minWidth: 36,
                    minHeight: 36,
                  ),
                  style: ButtonStyle(
                    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    shape: WidgetStatePropertyAll(
                      RoundedRectangleBorder(borderRadius: radius.borderSm),
                    ),
                    overlayColor: WidgetStateProperty.resolveWith((states) {
                      if (states.contains(WidgetState.focused)) {
                        return colors.focus;
                      }
                      if (states.contains(WidgetState.hovered)) {
                        return colors.hover;
                      }
                      return null;
                    }),
                    side: WidgetStateProperty.resolveWith((states) {
                      if (states.contains(WidgetState.focused)) {
                        return borders.sideFocus(colors.borderFocus);
                      }
                      return BorderSide.none;
                    }),
                  ),
                  onPressed: widget.onCopy,
                ),
              ),
            ],
          ),
          if (_isExpanded)
            Padding(
              key: ValueKey('sap-card-details-${widget.cardId}'),
              padding: EdgeInsets.fromLTRB(
                spacing.md,
                0,
                spacing.md,
                spacing.md,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Divider(
                    height: 1,
                    thickness: borders.widthSubtle,
                    color: colors.borderSubtle,
                  ),
                  SizedBox(height: spacing.md),
                  ...visibleDetails.map(
                    (field) => _buildDetailRow(
                      label: field.label,
                      value: field.value!,
                      colors: colors,
                      typography: typography,
                      spacing: spacing,
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildDetailRow({
    required String label,
    required String value,
    required TFSemanticColors colors,
    required TFTypography typography,
    required TFSpacing spacing,
  }) {
    return Padding(
      padding: EdgeInsets.only(bottom: spacing.sm + 2),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final stackVertically = constraints.maxWidth < 340;
          if (stackVertically) {
            return Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  label,
                  softWrap: true,
                  style: typography.bodySmall.copyWith(
                    fontWeight: FontWeight.w600,
                    color: colors.textSecondary,
                  ),
                ),
                SizedBox(height: spacing.xxs),
                Text(
                  value,
                  softWrap: true,
                  style: typography.bodyMedium.copyWith(
                    color: colors.textPrimary,
                  ),
                ),
              ],
            );
          }

          return Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SizedBox(
                width: 140,
                child: Text(
                  label,
                  softWrap: true,
                  style: typography.bodyMedium.copyWith(
                    fontWeight: FontWeight.w600,
                    color: colors.textSecondary,
                  ),
                ),
              ),
              SizedBox(width: spacing.sm),
              Expanded(
                child: Text(
                  value,
                  softWrap: true,
                  style: typography.bodyMedium.copyWith(
                    color: colors.textPrimary,
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}
