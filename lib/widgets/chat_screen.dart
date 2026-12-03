import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter/gestures.dart';
import '../models/mensagem.dart';
import '../models/grupo_chat.dart';
import '../services/chat_service.dart';
import '../services/auth_service_simples.dart';
import '../services/anexo_service.dart';
import '../models/anexo.dart';
import '../services/unread_chat_manager.dart';
import '../models/task.dart';
import '../models/nota_sap.dart';
import 'nota_analise_workspace.dart';
import '../services/task_service.dart';
import 'package:file_picker/file_picker.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:image_picker/image_picker.dart';
import 'package:share_plus/share_plus.dart';
import 'package:geolocator/geolocator.dart';
import 'package:record/record.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:emoji_picker_flutter/emoji_picker_flutter.dart';
import 'package:desktop_drop/desktop_drop.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'dart:async';
import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:path_provider/path_provider.dart';
import 'telegram_config_dialog.dart';
import '../features/chat_feedback/presentation/widgets/chat_feedback_item_picker.dart';
import '../features/chat_feedback/data/repositories/chat_feedback_repository_impl.dart';
import '../features/chat_feedback/domain/models/chat_feedback_session.dart';
import '../features/chat_feedback/domain/models/chat_feedback_item.dart';
import '../features/chat_feedback/domain/models/chat_item_feedback.dart';
import '../features/chat_feedback/domain/enums/chat_feedback_session_status.dart';
import '../features/chat_feedback/domain/enums/chat_feedback_item_type.dart';
import '../features/chat_feedback/domain/enums/execution_status.dart';
import '../features/chat_feedback/domain/enums/non_execution_reason.dart';
import 'package:uuid/uuid.dart';
import '../services/local_database_service.dart';
import '../services/sync_service.dart';
import 'package:sqflite/sqflite.dart';
import 'dart:convert';
import '../config/supabase_config.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class ChatScreen extends StatefulWidget {
  final String grupoId;
  final VoidCallback onBack;
  final bool isEmbedded;

  const ChatScreen({
    super.key,
    required this.grupoId,
    required this.onBack,
    this.isEmbedded = false,
  });

  @override
  State<ChatScreen> createState() => _ChatScreenState();
}

class _ChatScreenState extends State<ChatScreen> {
  final ChatService _chatService = ChatService();
  final TextEditingController _messageController = TextEditingController();
  final ScrollController _scrollController = ScrollController();
  final FocusNode _focusNode = FocusNode();

  List<Mensagem> _mensagens = [];
  bool _isLoading = true;
  StreamSubscription<List<Mensagem>>? _mensagensSubscription;
  String? _grupoNome;
  String? _mensagemEditandoId; // ID da mensagem sendo editada
  final TextEditingController _editController = TextEditingController();

  // Para resposta de mensagens
  Mensagem? _mensagemRespondendo;

  // Para gravação de áudio
  final AudioRecorder _audioRecorder = AudioRecorder();
  bool _isRecording = false;
  String? _audioPath;
  Timer? _recordingTimer;
  int _recordingDuration = 0;

  // Para menções (será usado futuramente para sugestões de usuários)
  // List<String> _usuariosDisponiveis = [];

  // Para emoji picker
  bool _mostrarEmojiPicker = false;

  // Para tags Nota/Ordem (LEGADO)
  String? _selectedRefType; // 'GERAL' | 'NOTA' | 'ORDEM'
  String? _selectedRefId; // UUID da nota ou ordem
  String? _selectedRefLabel; // Label para exibição (ex: "NOTA 12345")
  bool? _selectedRefExecutado; // Status Executado

  // Novo Sistema de Tags (Múltipla Seleção)
  bool _isGeralSelected = true;
  List<String> _selectedNotaIds = [];
  List<String> _selectedOrdemIds = [];
  List<Map<String, dynamic>> _selectedNotasInfo = [];
  List<Map<String, dynamic>> _selectedOrdensInfo = [];
  Map<String, Map<String, dynamic>> _itemFeedbacks = {};
  
  late final ChatFeedbackRepositoryImpl _feedbackRepo = ChatFeedbackRepositoryImpl(LocalDatabaseService());
  final TaskService _taskService = TaskService();
  final AnexoService _anexoService = AnexoService();

  // Contexto da Tarefa (Observações e Anexos)
  Task? _tarefaAssociada;
  List<Anexo> _anexosTarefa = [];
  bool _carregandoContextoTarefa = false;
  bool _contextoExpandido = false;

  // Listas de opções
  List<Map<String, dynamic>> _notasDisponiveis = [];
  List<Map<String, dynamic>> _ordensDisponiveis = [];
  String? _taskId; // ID da tarefa (obtido do grupo)

  final SupabaseClient _supabase = SupabaseConfig.client;

  @override
  void initState() {
    super.initState();
    UnreadChatManager().setActiveChat(widget.grupoId);
    _loadMensagens();
    _setupRealtimeSubscription();
    _carregarNotasEOrdens();
  }

  @override
  void dispose() {
    _mensagensSubscription?.cancel();
    _messageController.dispose();
    _scrollController.dispose();
    _focusNode.dispose();
    _editController.dispose();
    _recordingTimer?.cancel();
    _audioRecorder.dispose();
    final manager = UnreadChatManager();
    if (manager.activeChatGrupoId == widget.grupoId) {
      manager.clearActiveChat();
    }
    super.dispose();
  }

  Future<void> _marcarMensagensComoLidas() async {
    try {
      await _chatService.marcarMensagensComoLidasPorGrupo(widget.grupoId);
      UnreadChatManager().markGroupAsReadLocal(widget.grupoId);
    } catch (e) {
      debugPrint('⚠️ [ChatScreen] Erro ao persistir leitura: $e. Reconciliando com o Supabase...');
      UnreadChatManager().refreshAll(force: true);
    }
  }

  Future<void> _loadMensagens() async {
    setState(() => _isLoading = true);
    try {
      // Buscar últimas 80 mensagens e dados do grupo em paralelo para resposta rápida
      final results = await Future.wait<dynamic>([
        _chatService.listarMensagens(widget.grupoId, limit: 80),
        _chatService.obterGrupoPorId(widget.grupoId),
      ]);
      final mensagens = results[0] as List<Mensagem>;
      final grupo = results[1] as GrupoChat?;

      if (grupo == null) {
        // Tentar buscar por tarefa_id caso widget.grupoId seja o ID da tarefa
        final grupoPorTarefa = await _chatService.obterGrupoPorTarefaId(
          widget.grupoId,
        );
        _grupoNome = grupoPorTarefa?.tarefaNome ?? 'Grupo';
      } else {
        _grupoNome = grupo.tarefaNome;
      }

      if (!mounted) return;
      setState(() {
        _mensagens = mensagens;
        _isLoading = false;
      });

      // Scroll para o final
      WidgetsBinding.instance.addPostFrameCallback((_) {
        _scrollToBottom();
      });

      // Marcar todas as mensagens como lidas com atualização local e reconciliação em caso de erro
      _marcarMensagensComoLidas();
    } catch (e) {
      print('Erro ao carregar mensagens: $e');
      if (mounted) {
        setState(() => _isLoading = false);
      }
    }
  }

  void _setupRealtimeSubscription() {
    // Usar stream do Supabase para atualizações em tempo real
    _mensagensSubscription = _chatService
        .streamMensagens(widget.grupoId)
        .listen((mensagens) {
          // Evitar duplicações: mesclar mensagens existentes com novas
          setState(() {
            // Criar um mapa de IDs para evitar duplicações
            final mensagensMap = <String, Mensagem>{};

            // Adicionar mensagens existentes (incluindo temporárias)
            for (var msg in _mensagens) {
              if (msg.id != null) {
                mensagensMap[msg.id!] = msg;
              }
            }

            // Adicionar/atualizar com mensagens do stream
            for (var msg in mensagens) {
              if (msg.id != null) {
                mensagensMap[msg.id!] = msg;
              }
            }

            // Converter de volta para lista e ordenar por data
            _mensagens = mensagensMap.values.toList()
              ..sort((a, b) => a.createdAt.compareTo(b.createdAt));
          });
          _scrollToBottom();

          // Marcar mensagens como lidas com atualização no manager
          _marcarMensagensComoLidas();
        });
  }

  void _scrollToBottom() {
    if (_scrollController.hasClients) {
      _scrollController.animateTo(
        _scrollController.position.maxScrollExtent,
        duration: const Duration(milliseconds: 300),
        curve: Curves.easeOut,
      );
    }
  }

  // ========== CARREGAR NOTAS E ORDENS ==========

  Future<void> _carregarNotasEOrdens() async {
    try {
      // 1. Obter grupo para pegar tarefa_id
      final grupoResponse = await _supabase
          .from('grupos_chat')
          .select('tarefa_id')
          .eq('id', widget.grupoId)
          .maybeSingle();

      if (grupoResponse == null || grupoResponse['tarefa_id'] == null) {
        print(
          '⚠️ [Chat] Grupo sem tarefa_id, não é possível carregar notas/ordens',
        );
        return;
      }

      _taskId = grupoResponse['tarefa_id'] as String;

      // Carregar contexto da tarefa (Observações e Anexos)
      _carregarContextoTarefa();

      // Tentar carregar rascunho de feedbacks
      try {
        final draftData = await _feedbackRepo.getSessionLocal(_taskId!);
        if (draftData != null) {
          final session = draftData['session'];
          final items = draftData['items'] as List;
          final feedbacks = draftData['feedbacks'] as List;
          
          if (mounted) {
            setState(() {
              _isGeralSelected = session['isGeral'] == true;
              _selectedNotaIds = items.where((i) => i['ref_type'] == 'NOTA').map((i) => i['ref_id'] as String).toList();
              _selectedOrdemIds = items.where((i) => i['ref_type'] == 'ORDEM').map((i) => i['ref_id'] as String).toList();
              
              for (var fb in feedbacks) {
                // Find matching item
                final item = items.firstWhere((i) => i['id'] == fb['item_id'], orElse: () => null);
                if (item != null) {
                  _itemFeedbacks[item['ref_id']] = {
                    'status': fb['status_execucao'],
                    'percentual': fb['percentual_execucao'],
                    'motivoNaoExecucao': fb['motivo_nao_execucao'],
                    'comentario': fb['comentario'],
                  };
                }
              }
            });
            print('✅ [Chat] Rascunho carregado para tarefa $_taskId');
          }
        }
      } catch (e) {
        print('⚠️ [Chat] Erro ao carregar rascunho: $e');
      }

      // 2. Carregar notas da tarefa
      try {
        final notasResponse = await _supabase
            .from('tasks_notas_sap')
            .select('nota_sap_id, notas_sap(id, nota, descricao, sala)')
            .eq('task_id', _taskId!);

        _notasDisponiveis = (notasResponse as List)
            .map((item) {
              final nota = item['notas_sap'] as Map<String, dynamic>?;
              if (nota == null) return null;
              return {
                'id': item['nota_sap_id'],
                'nota': nota['nota'],
                'label': 'NOTA ${nota['nota']}',
                'descricao': nota['descricao'],
                'sala': nota['sala'],
              };
            })
            .whereType<Map<String, dynamic>>()
            .toList();

        print('✅ [Chat] Carregadas ${_notasDisponiveis.length} notas');
      } catch (e) {
        print('⚠️ [Chat] Erro ao carregar notas: $e');
        _notasDisponiveis = [];
      }

      // 3. Carregar ordens da tarefa
      try {
        final ordensResponse = await _supabase
            .from('tasks_ordens')
            .select('ordem_id, ordens(id, ordem, texto_breve, sala)')
            .eq('task_id', _taskId!);

        _ordensDisponiveis = (ordensResponse as List)
            .map((item) {
              final ordem = item['ordens'] as Map<String, dynamic>?;
              if (ordem == null) return null;
              return {
                'id': item['ordem_id'],
                'ordem': ordem['ordem'],
                'label': 'ORDEM ${ordem['ordem']}',
                'descricao': ordem['texto_breve'],
                'sala': ordem['sala'],
              };
            })
            .whereType<Map<String, dynamic>>()
            .toList();

        print('✅ [Chat] Carregadas ${_ordensDisponiveis.length} ordens');
      } catch (e) {
        print('⚠️ [Chat] Erro ao carregar ordens: $e');
        _ordensDisponiveis = [];
      }
    } catch (e) {
      print('❌ [Chat] Erro ao carregar notas/ordens: $e');
    }
  }

  /// Carrega a tarefa associada e seus anexos oficiais
  Future<void> _carregarContextoTarefa() async {
    if (_taskId == null) return;
    setState(() {
      _carregandoContextoTarefa = true;
    });

    try {
      final taskFuture = _taskService.getTaskById(_taskId!);
      final anexosFuture = _anexoService.getAnexosByTaskId(_taskId!);

      final results = await Future.wait([taskFuture, anexosFuture]);
      if (mounted) {
        setState(() {
          _tarefaAssociada = results[0] as Task?;
          _anexosTarefa = results[1] as List<Anexo>;
          _carregandoContextoTarefa = false;
        });
        print('✅ [Chat] Contexto carregado: Tarefa ${_tarefaAssociada?.tarefa} com ${_anexosTarefa.length} anexos');
      }
    } catch (e) {
      print('⚠️ [Chat] Erro ao carregar contexto da tarefa: $e');
      if (mounted) {
        setState(() {
          _carregandoContextoTarefa = false;
        });
      }
    }
  }

  void _abrirImagemVisualizacao(String url, String titulo) {
    showDialog(
      context: context,
      builder: (context) => Dialog(
        backgroundColor: Colors.black,
        insetPadding: EdgeInsets.zero,
        child: Stack(
          children: [
            Center(
              child: InteractiveViewer(
                minScale: 0.5,
                maxScale: 4.0,
                child: CachedNetworkImage(
                  imageUrl: url,
                  placeholder: (context, url) => const Center(
                    child: CircularProgressIndicator(color: Colors.white),
                  ),
                  errorWidget: (context, url, error) => const Center(
                    child: Icon(Icons.broken_image, color: Colors.white, size: 48),
                  ),
                ),
              ),
            ),
            Positioned(
              top: 40,
              left: 16,
              right: 16,
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Expanded(
                    child: Text(
                      titulo,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 15,
                        fontWeight: FontWeight.bold,
                      ),
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  IconButton(
                    icon: const Icon(Icons.close, color: Colors.white, size: 28),
                    onPressed: () => Navigator.pop(context),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  void _abrirAnexoArquivo(Anexo anexo) async {
    final url = _anexoService.getPublicUrl(anexo);
    if (anexo.tipoArquivo == 'imagem') {
      _abrirImagemVisualizacao(url, anexo.nomeArquivo);
      return;
    }

    try {
      final uri = Uri.parse(url);
      if (await canLaunchUrl(uri)) {
        await launchUrl(uri, mode: LaunchMode.externalApplication);
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Não foi possível abrir o anexo: ${anexo.nomeArquivo}'),
            backgroundColor: Colors.orange,
          ),
        );
      }
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Erro ao abrir anexo: $e'),
          backgroundColor: Colors.red,
        ),
      );
    }
  }

  Widget _buildActivityContextBanner(BuildContext context) {
    if (_carregandoContextoTarefa && _tarefaAssociada == null) {
      return Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        color: Colors.blue.withOpacity(0.06),
        child: const Row(
          children: [
            SizedBox(
              width: 14,
              height: 14,
              child: CircularProgressIndicator(strokeWidth: 2),
            ),
            SizedBox(width: 8),
            Text(
              'Carregando contexto da atividade...',
              style: TextStyle(fontSize: 12, color: Colors.black54),
            ),
          ],
        ),
      );
    }

    if (_tarefaAssociada == null) return const SizedBox.shrink();

    final hasObservacoes = _tarefaAssociada!.observacoes != null &&
        _tarefaAssociada!.observacoes!.trim().isNotEmpty;
    final hasAnexos = _anexosTarefa.isNotEmpty;
    final hasNotas = _notasDisponiveis.isNotEmpty;

    if (!hasObservacoes && !hasAnexos && !hasNotas) return const SizedBox.shrink();

    final observacoesTexto = _tarefaAssociada!.observacoes?.trim() ?? '';
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return AnimatedContainer(
      duration: const Duration(milliseconds: 250),
      curve: Curves.easeInOut,
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF1E2830) : const Color(0xFFF7F9FC),
        border: Border(
          bottom: BorderSide(
            color: isDark ? Colors.white12 : Colors.blueGrey.withOpacity(0.15),
            width: 1,
          ),
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.04),
            blurRadius: 4,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          // Cabeçalho do Banner
          InkWell(
            onTap: () => setState(() => _contextoExpandido = !_contextoExpandido),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              child: Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(5),
                    decoration: BoxDecoration(
                      color: const Color(0xFF075E54).withOpacity(0.12),
                      borderRadius: BorderRadius.circular(6),
                    ),
                    child: const Icon(
                      Icons.assignment_outlined,
                      size: 16,
                      color: Color(0xFF075E54),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Row(
                      children: [
                        const Text(
                          'Contexto da Atividade',
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                            color: Color(0xFF075E54),
                          ),
                        ),
                        const SizedBox(width: 8),
                        if (hasObservacoes)
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                            decoration: BoxDecoration(
                              color: Colors.amber.withOpacity(0.2),
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: const Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(Icons.notes, size: 12, color: Colors.amber),
                                SizedBox(width: 2),
                                Text(
                                  'Observações',
                                  style: TextStyle(
                                    fontSize: 10,
                                    fontWeight: FontWeight.w600,
                                    color: Colors.amber,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        if (hasAnexos) ...[
                          const SizedBox(width: 4),
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                            decoration: BoxDecoration(
                              color: Colors.blue.withOpacity(0.15),
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                const Icon(Icons.attach_file, size: 12, color: Colors.blue),
                                const SizedBox(width: 2),
                                Text(
                                  '${_anexosTarefa.length}',
                                  style: const TextStyle(
                                    fontSize: 10,
                                    fontWeight: FontWeight.w600,
                                    color: Colors.blue,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                  // Botão recarregar
                  IconButton(
                    icon: const Icon(Icons.refresh, size: 16),
                    tooltip: 'Atualizar Observações e Anexos',
                    padding: EdgeInsets.zero,
                    constraints: const BoxConstraints(),
                    onPressed: _carregarContextoTarefa,
                  ),
                  const SizedBox(width: 6),
                  Icon(
                    _contextoExpandido
                        ? Icons.keyboard_arrow_up
                        : Icons.keyboard_arrow_down,
                    size: 20,
                    color: Colors.grey[700],
                  ),
                ],
              ),
            ),
          ),

          // Modo recolhido: Exibição compacta em uma linha
          if (!_contextoExpandido)
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 0, 12, 8),
              child: Row(
                children: [
                  if (hasObservacoes)
                    Expanded(
                      child: Text(
                        '📝 $observacoesTexto',
                        style: TextStyle(
                          fontSize: 12,
                          color: isDark ? Colors.white70 : Colors.black87,
                          fontStyle: FontStyle.italic,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  if (!hasObservacoes && hasAnexos)
                    Expanded(
                      child: Text(
                        '📎 ${_anexosTarefa.length} anexo(s) disponível(is)',
                        style: TextStyle(
                          fontSize: 12,
                          color: isDark ? Colors.white70 : Colors.black87,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  TextButton(
                    onPressed: () => _mostrarBottomSheetContextoTarefa(context),
                    style: TextButton.styleFrom(
                      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                      minimumSize: Size.zero,
                      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    ),
                    child: const Text(
                      'Ver tudo',
                      style: TextStyle(fontSize: 11, fontWeight: FontWeight.w600),
                    ),
                  ),
                ],
              ),
            ),

          // Modo expandido: Painel com Observações completas e Miniaturas de Anexos
          if (_contextoExpandido) ...[
            Container(
              padding: const EdgeInsets.fromLTRB(12, 0, 12, 10),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Bloco de Observações
                  if (hasObservacoes) ...[
                    Container(
                      width: double.infinity,
                      constraints: const BoxConstraints(maxHeight: 120),
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: isDark ? const Color(0xFF141E24) : Colors.white,
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(
                          color: Colors.amber.withOpacity(0.35),
                          width: 1,
                        ),
                      ),
                      child: SingleChildScrollView(
                        child: SelectableText(
                          observacoesTexto,
                          style: TextStyle(
                            fontSize: 13,
                            color: isDark ? Colors.white : Colors.black87,
                            height: 1.35,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 8),
                  ],

                  // Bloco de Anexos da Atividade
                  if (hasAnexos) ...[
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          'Anexos da Atividade (${_anexosTarefa.length})',
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            color: isDark ? Colors.white70 : Colors.black87,
                          ),
                        ),
                        GestureDetector(
                          onTap: () => _mostrarBottomSheetContextoTarefa(context),
                          child: const Text(
                            'Abrir galeria',
                            style: TextStyle(
                              fontSize: 11,
                              color: Colors.blue,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    SizedBox(
                      height: 72,
                      child: ListView.separated(
                        scrollDirection: Axis.horizontal,
                        itemCount: _anexosTarefa.length,
                        separatorBuilder: (_, __) => const SizedBox(width: 8),
                        itemBuilder: (context, index) {
                          final anexo = _anexosTarefa[index];
                          final url = _anexoService.getPublicUrl(anexo);
                          final isImagem = anexo.tipoArquivo == 'imagem';

                          return InkWell(
                            onTap: () => _abrirAnexoArquivo(anexo),
                            borderRadius: BorderRadius.circular(8),
                            child: Container(
                              width: 72,
                              height: 72,
                              decoration: BoxDecoration(
                                color: isDark ? Colors.black26 : Colors.white,
                                borderRadius: BorderRadius.circular(8),
                                border: Border.all(
                                  color: isDark ? Colors.white24 : Colors.grey[300]!,
                                ),
                              ),
                              clipBehavior: Clip.antiAlias,
                              child: isImagem
                                  ? CachedNetworkImage(
                                      imageUrl: url,
                                      fit: BoxFit.cover,
                                      placeholder: (_, __) => const Center(
                                        child: SizedBox(
                                          width: 16,
                                          height: 16,
                                          child: CircularProgressIndicator(strokeWidth: 2),
                                        ),
                                      ),
                                      errorWidget: (_, __, ___) => const Icon(
                                        Icons.broken_image,
                                        size: 24,
                                        color: Colors.grey,
                                      ),
                                    )
                                  : Column(
                                      mainAxisAlignment: MainAxisAlignment.center,
                                      children: [
                                        Icon(
                                          anexo.tipoArquivo == 'pdf'
                                              ? Icons.picture_as_pdf
                                              : Icons.insert_drive_file,
                                          color: anexo.tipoArquivo == 'pdf'
                                              ? Colors.red
                                              : Colors.blueGrey,
                                          size: 26,
                                        ),
                                        const SizedBox(height: 4),
                                        Padding(
                                          padding: const EdgeInsets.symmetric(horizontal: 4),
                                          child: Text(
                                            anexo.nomeArquivo,
                                            style: const TextStyle(fontSize: 9),
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            textAlign: TextAlign.center,
                                          ),
                                        ),
                                      ],
                                    ),
                            ),
                          );
                        },
                      ),
                    ),
                  ],
                  if (_notasDisponiveis.isNotEmpty) ...[
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 8,
                      runSpacing: 6,
                      children: _notasDisponiveis.map((notaMap) {
                        final numeroNota = notaMap['nota']?.toString() ?? '';
                        return Container(
                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                          decoration: BoxDecoration(
                            color: const Color(0xFF1E3A5F).withOpacity(0.08),
                            borderRadius: BorderRadius.circular(8),
                            border: Border.all(color: const Color(0xFF1E3A5F).withOpacity(0.2)),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const Icon(Icons.assignment_outlined, size: 14, color: Color(0xFF1E3A5F)),
                              const SizedBox(width: 6),
                              Text(
                                'Nota SAP vinculada: $numeroNota',
                                style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: Color(0xFF1E3A5F)),
                              ),
                              const SizedBox(width: 8),
                              InkWell(
                                onTap: () {
                                  final notaObj = NotaSAP(
                                    id: notaMap['id']?.toString() ?? '',
                                    nota: numeroNota,
                                    descricao: notaMap['descricao']?.toString(),
                                    sala: notaMap['sala']?.toString(),
                                  );
                                  NotaAnaliseWorkspace.abrir(context, nota: notaObj, readOnly: true);
                                },
                                child: const Text(
                                  'Ver análise técnica',
                                  style: TextStyle(
                                    fontSize: 11,
                                    fontWeight: FontWeight.w600,
                                    color: Colors.blue,
                                    decoration: TextDecoration.underline,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        );
                      }).toList(),
                    ),
                  ],
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }

  void _mostrarBottomSheetContextoTarefa(BuildContext context) {
    if (_tarefaAssociada == null) return;
    final isDark = Theme.of(context).brightness == Brightness.dark;

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: isDark ? const Color(0xFF1E2830) : Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
      ),
      builder: (context) {
        return DraggableScrollableSheet(
          initialChildSize: 0.65,
          minChildSize: 0.4,
          maxChildSize: 0.9,
          expand: false,
          builder: (context, scrollController) {
            final task = _tarefaAssociada!;
            final hasObs = task.observacoes != null && task.observacoes!.trim().isNotEmpty;

            return SingleChildScrollView(
              controller: scrollController,
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Center(
                    child: Container(
                      width: 40,
                      height: 4,
                      decoration: BoxDecoration(
                        color: Colors.grey[400],
                        borderRadius: BorderRadius.circular(2),
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),
                  Row(
                    children: [
                      const Icon(Icons.assignment, color: Color(0xFF075E54), size: 24),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          task.tarefa,
                          style: const TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    runSpacing: 4,
                    children: [
                      if (task.status.isNotEmpty)
                        Chip(
                          label: Text(
                            task.status,
                            style: const TextStyle(fontSize: 11, color: Colors.white),
                          ),
                          backgroundColor: const Color(0xFF075E54),
                          padding: EdgeInsets.zero,
                          materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                        ),
                      if (task.coordenador.isNotEmpty)
                        Chip(
                          avatar: const Icon(Icons.person, size: 14),
                          label: Text(
                            'Coord: ${task.coordenador}',
                            style: const TextStyle(fontSize: 11),
                          ),
                          padding: EdgeInsets.zero,
                          materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                        ),
                      if (task.locais.isNotEmpty)
                        Chip(
                          avatar: const Icon(Icons.location_on, size: 14),
                          label: Text(
                            task.locais.join(', '),
                            style: const TextStyle(fontSize: 11),
                          ),
                          padding: EdgeInsets.zero,
                          materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                        ),
                    ],
                  ),
                  const Divider(height: 24),
                  const Text(
                    'Observações da Atividade',
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: isDark ? const Color(0xFF141E24) : const Color(0xFFF9F9F9),
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(color: Colors.amber.withOpacity(0.4)),
                    ),
                    child: hasObs
                        ? SelectableText(
                            task.observacoes!,
                            style: const TextStyle(fontSize: 14, height: 1.4),
                          )
                        : Text(
                            'Nenhuma observação registrada para esta atividade.',
                            style: TextStyle(
                              fontSize: 13,
                              color: Colors.grey[600],
                              fontStyle: FontStyle.italic,
                            ),
                          ),
                  ),
                  const SizedBox(height: 20),
                  Text(
                    'Anexos da Atividade (${_anexosTarefa.length})',
                    style: const TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 8),
                  if (_anexosTarefa.isEmpty)
                    Text(
                      'Nenhum anexo cadastrado para esta atividade.',
                      style: TextStyle(
                        fontSize: 13,
                        color: Colors.grey[600],
                        fontStyle: FontStyle.italic,
                      ),
                    )
                  else
                    ListView.builder(
                      shrinkWrap: true,
                      physics: const NeverScrollableScrollPhysics(),
                      itemCount: _anexosTarefa.length,
                      itemBuilder: (context, index) {
                        final anexo = _anexosTarefa[index];
                        final url = _anexoService.getPublicUrl(anexo);
                        final isImagem = anexo.tipoArquivo == 'imagem';

                        return ListTile(
                          contentPadding: const EdgeInsets.symmetric(vertical: 4),
                          leading: Container(
                            width: 48,
                            height: 48,
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(6),
                              border: Border.all(color: Colors.grey[300]!),
                            ),
                            clipBehavior: Clip.antiAlias,
                            child: isImagem
                                ? CachedNetworkImage(
                                    imageUrl: url,
                                    fit: BoxFit.cover,
                                  )
                                : Icon(
                                    anexo.tipoArquivo == 'pdf'
                                        ? Icons.picture_as_pdf
                                        : Icons.insert_drive_file,
                                    color: anexo.tipoArquivo == 'pdf'
                                        ? Colors.red
                                        : Colors.blueGrey,
                                  ),
                          ),
                          title: Text(
                            anexo.nomeArquivo,
                            style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                          subtitle: Text(
                            _formatarTamanhoBytes(anexo.tamanhoBytes),
                            style: TextStyle(fontSize: 11, color: Colors.grey[600]),
                          ),
                          trailing: IconButton(
                            icon: const Icon(Icons.open_in_new, size: 20),
                            tooltip: 'Abrir Anexo',
                            onPressed: () => _abrirAnexoArquivo(anexo),
                          ),
                        );
                      },
                    ),
                ],
              ),
            );
          },
        );
      },
    );
  }

  String _formatarTamanhoBytes(int bytes) {
    if (bytes < 1024) return '$bytes B';
    if (bytes < 1024 * 1024) return '${(bytes / 1024).toStringAsFixed(1)} KB';
    return '${(bytes / (1024 * 1024)).toStringAsFixed(1)} MB';
  }

  // ========== WIDGETS DE TAG ==========

  Widget _buildCurrentTagIndicator() {
    int totalSelected = _selectedNotaIds.length + _selectedOrdemIds.length;
    String label = _isGeralSelected ? 'GERAL' : (totalSelected == 1 ? (_selectedNotasInfo.isNotEmpty ? 'NOTA ${_selectedNotasInfo.first['nota']}' : 'ORDEM ${_selectedOrdensInfo.first['ordem']}') : '$totalSelected Itens Vinculados');
    
    return GestureDetector(
      onTap: _mostrarSeletorTag,
      child: Container(
        margin: EdgeInsets.only(bottom: 8, left: 8, right: 8),
        padding: EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        decoration: BoxDecoration(
          color: _getTagColor(),
          borderRadius: BorderRadius.circular(16),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(_getTagIcon(), size: 16, color: Colors.white),
            SizedBox(width: 6),
            Text(
              label,
              style: TextStyle(
                color: Colors.white,
                fontSize: 12,
                fontWeight: FontWeight.w500,
              ),
            ),
            SizedBox(width: 4),
            Icon(Icons.arrow_drop_down, size: 16, color: Colors.white),
          ],
        ),
      ),
    );
  }

  Color _getTagColor() {
    if (_isGeralSelected) return Colors.grey.shade600;
    if (_selectedNotaIds.isNotEmpty && _selectedOrdemIds.isNotEmpty) return Colors.purple;
    if (_selectedNotaIds.isNotEmpty) return Colors.blue;
    if (_selectedOrdemIds.isNotEmpty) return Colors.orange;
    return Colors.grey.shade600;
  }

  IconData _getTagIcon() {
    if (_isGeralSelected) return Icons.chat_bubble_outline;
    if (_selectedNotaIds.isNotEmpty && _selectedOrdemIds.isNotEmpty) return Icons.list_alt;
    if (_selectedNotaIds.isNotEmpty) return Icons.push_pin;
    if (_selectedOrdemIds.isNotEmpty) return Icons.receipt;
    return Icons.chat_bubble_outline;
  }

  Future<void> _mostrarSeletorTag() async {
    if (_taskId == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Tarefa não identificada. Não é possível vincular itens.')),
      );
      return;
    }

    final result = await showDialog<Map<String, dynamic>>(
      context: context,
      builder: (context) => ChatFeedbackItemPicker(
        taskId: _taskId!,
        initialIsGeralSelected: _isGeralSelected,
        initialSelectedNotaIds: _selectedNotaIds.toSet(),
        initialSelectedOrdemIds: _selectedOrdemIds.toSet(),
        initialFeedbacks: _itemFeedbacks,
      ),
    );

    if (result != null) {
      setState(() {
        _isGeralSelected = result['isGeral'];
        _selectedNotaIds = List<String>.from(result['selectedNotaIds']);
        _selectedOrdemIds = List<String>.from(result['selectedOrdemIds']);
        _selectedNotasInfo = List<Map<String, dynamic>>.from(result['selectedNotasInfo']);
        _selectedOrdensInfo = List<Map<String, dynamic>>.from(result['selectedOrdensInfo']);
        if (result['feedbacks'] != null) {
          _itemFeedbacks = Map<String, Map<String, dynamic>>.from(result['feedbacks']);
        }
        
        // Compatibilidade temporária com o envio de mensagem legado (Etapa B1 fallback)
        if (_isGeralSelected) {
          _selectedRefType = 'GERAL';
          _selectedRefId = null;
          _selectedRefLabel = null;
        } else if (_selectedNotaIds.isNotEmpty && _selectedOrdemIds.isEmpty && _selectedNotaIds.length == 1) {
          _selectedRefType = 'NOTA';
          _selectedRefId = _selectedNotaIds.first;
          _selectedRefLabel = 'NOTA ${_selectedNotasInfo.first['nota']}';
        } else if (_selectedOrdemIds.isNotEmpty && _selectedNotaIds.isEmpty && _selectedOrdemIds.length == 1) {
          _selectedRefType = 'ORDEM';
          _selectedRefId = _selectedOrdemIds.first;
          _selectedRefLabel = 'ORDEM ${_selectedOrdensInfo.first['ordem']}';
        } else {
          // Se houver mais de um, vamos enviar como GERAL por enquanto até a Etapa B2
          _selectedRefType = 'GERAL';
          _selectedRefId = null;
          _selectedRefLabel = null;
        }
      });
      _salvarRascunho();
    }
  }

  Future<void> _salvarRascunho() async {
    if (_taskId == null) return;
    
    // Simulate domain models for saving as draft
    final sessionData = {
      'id': 'draft',
      'task_id': _taskId,
      'isGeral': _isGeralSelected,
    };
    
    final itemsData = [];
    final feedbacksData = [];
    
    for (var id in _selectedNotaIds) {
      final itemId = 'item_nota_$id';
      itemsData.add({
        'id': itemId,
        'ref_type': 'NOTA',
        'ref_id': id,
      });
      if (_itemFeedbacks.containsKey(id)) {
        final fb = _itemFeedbacks[id]!;
        feedbacksData.add({
          'id': 'fb_$id',
          'item_id': itemId,
          'status_execucao': fb['status'],
          'percentual_execucao': fb['percentual'],
          'motivo_nao_execucao': fb['motivoNaoExecucao'],
          'comentario': fb['comentario'],
        });
      }
    }
    
    for (var id in _selectedOrdemIds) {
      final itemId = 'item_ordem_$id';
      itemsData.add({
        'id': itemId,
        'ref_type': 'ORDEM',
        'ref_id': id,
      });
      if (_itemFeedbacks.containsKey(id)) {
        final fb = _itemFeedbacks[id]!;
        feedbacksData.add({
          'id': 'fb_$id',
          'item_id': itemId,
          'status_execucao': fb['status'],
          'percentual_execucao': fb['percentual'],
          'motivo_nao_execucao': fb['motivoNaoExecucao'],
          'comentario': fb['comentario'],
        });
      }
    }
    
    try {
      final db = await LocalDatabaseService().database;
      await db.insert(
        'chat_feedback_drafts',
        {
          'task_id': _taskId,
          'draft_data': jsonEncode({
            'session': sessionData,
            'items': itemsData,
            'feedbacks': feedbacksData,
          }),
          'updated_at': DateTime.now().toIso8601String(),
        },
        conflictAlgorithm: ConflictAlgorithm.replace,
      );
      print('✅ [Chat] Rascunho salvo para tarefa $_taskId');
    } catch (e) {
      print('⚠️ [Chat] Erro ao salvar rascunho: $e');
    }
  }

  Future<void> _limparRascunho() async {
    if (_taskId == null) return;
    try {
      final db = await LocalDatabaseService().database;
      await db.delete(
        'chat_feedback_drafts',
        where: 'task_id = ?',
        whereArgs: [_taskId],
      );
      if (mounted) {
        setState(() {
          _isGeralSelected = true;
          _selectedNotaIds = [];
          _selectedOrdemIds = [];
          _selectedNotasInfo = [];
          _selectedOrdensInfo = [];
          _itemFeedbacks = {};
          
          _selectedRefType = 'GERAL';
          _selectedRefId = null;
          _selectedRefLabel = null;
        });
      }
      print('✅ [Chat] Rascunho removido para tarefa $_taskId');
    } catch (e) {
      print('⚠️ [Chat] Erro ao remover rascunho: $e');
    }
  }


  Future<void> _mostrarOpcoesAnexo() async {
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (context) => Container(
        decoration: const BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
        ),
        child: SafeArea(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              ListTile(
                leading: const Icon(Icons.camera_alt, color: Color(0xFF075E54)),
                title: const Text('Tirar foto'),
                onTap: () {
                  Navigator.pop(context);
                  _tirarFoto();
                },
              ),
              ListTile(
                leading: const Icon(
                  Icons.photo_library,
                  color: Color(0xFF075E54),
                ),
                title: const Text('Galeria'),
                onTap: () {
                  Navigator.pop(context);
                  _escolherDaGaleria();
                },
              ),
              ListTile(
                leading: const Icon(
                  Icons.attach_file,
                  color: Color(0xFF075E54),
                ),
                title: const Text('Documentos'),
                onTap: () {
                  Navigator.pop(context);
                  _enviarAnexo();
                },
              ),
              ListTile(
                leading: const Icon(Icons.mic, color: Color(0xFF075E54)),
                title: const Text('Áudio'),
                onTap: () {
                  Navigator.pop(context);
                  _iniciarGravacaoAudio();
                },
              ),
              ListTile(
                leading: const Icon(
                  Icons.location_on,
                  color: Color(0xFF075E54),
                ),
                title: const Text('Localização'),
                onTap: () {
                  Navigator.pop(context);
                  _enviarLocalizacao();
                },
              ),
              const SizedBox(height: 8),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _tirarFoto() async {
    try {
      final ImagePicker picker = ImagePicker();
      final XFile? photo = await picker.pickImage(
        source: ImageSource.camera,
        imageQuality: 85,
      );

      if (photo != null) {
        await _processarImagem(photo);
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Erro ao tirar foto: $e'),
            backgroundColor: Colors.red,
          ),
        );
      }
    }
  }

  Future<void> _escolherDaGaleria() async {
    try {
      final ImagePicker picker = ImagePicker();
      final XFile? image = await picker.pickImage(
        source: ImageSource.gallery,
        imageQuality: 85,
      );

      if (image != null) {
        await _processarImagem(image);
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Erro ao escolher imagem: $e'),
            backgroundColor: Colors.red,
          ),
        );
      }
    }
  }

  bool _isImageFile(XFile file) {
    final name = file.name.toLowerCase();
    final mime = (file.mimeType ?? '').toLowerCase();
    return mime.startsWith('image/') ||
        name.endsWith('.png') ||
        name.endsWith('.jpg') ||
        name.endsWith('.jpeg') ||
        name.endsWith('.gif') ||
        name.endsWith('.webp');
  }

  Future<void> _processarImagem(XFile imageFile) async {
    try {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Enviando imagem...'),
            duration: Duration(seconds: 2),
          ),
        );
      }

      // Obter tarefaId do grupo
      final grupo = await _chatService.obterGrupoPorId(widget.grupoId);
      if (grupo == null) {
        throw Exception('Grupo não encontrado');
      }

      // Ler bytes da imagem
      Uint8List bytes;
      if (kIsWeb) {
        bytes = await imageFile.readAsBytes();
      } else {
        final file = File(imageFile.path);
        bytes = await file.readAsBytes();
      }

      if (bytes.isEmpty) {
        throw Exception('Imagem vazia');
      }

      // Usar AnexoService para fazer upload
      final anexoService = AnexoService();
      final fileName = imageFile.name;
      final mimeType = 'image/${fileName.split('.').last.toLowerCase()}';

      Anexo anexo;
      if (kIsWeb) {
        debugPrint(
          '[Chat] upload imagem (web) task=${grupo.tarefaId} file=$fileName bytes=${bytes.length}',
        );
        anexo = await anexoService.uploadAnexoFromBytes(
          taskId: grupo.tarefaId,
          bytes: bytes,
          nomeArquivo: fileName,
          mimeType: mimeType,
        );
      } else {
        debugPrint(
          '[Chat] upload imagem (device) task=${grupo.tarefaId} file=${imageFile.path}',
        );
        anexo = await anexoService.uploadAnexo(
          taskId: grupo.tarefaId,
          file: File(imageFile.path),
        );
      }

      // Obter URL (pública ou assinada)
      final arquivoUrl = await anexoService.getSignedUrl(anexo);
      debugPrint(
        '[Chat] upload imagem OK task=${grupo.tarefaId} id=${anexo.id} path=${anexo.caminhoArquivo} url=$arquivoUrl',
      );

      // Enviar mensagem com imagem (sem nome do arquivo)
      await _enviarMensagemComAnexo(
        conteudo: '', // Não enviar nome do arquivo para imagens/vídeos
        tipo: 'imagem',
        arquivoUrl: arquivoUrl,
      );

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Imagem enviada com sucesso!'),
            backgroundColor: Colors.green,
          ),
        );
      }
    } catch (e) {
      debugPrint('[Chat] erro ao processar/enviar imagem: $e');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Erro ao enviar imagem: $e'),
            backgroundColor: Colors.red,
          ),
        );
      }
    }
  }

  Future<void> _enviarAnexo() async {
    try {
      FilePickerResult? result = await FilePicker.platform.pickFiles(
        type: FileType.any,
        allowMultiple: false,
      );

      if (result != null && result.files.isNotEmpty) {
        final file = result.files.single;
        final fileName = file.name;

        // Mostrar indicador de carregamento
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Enviando arquivo...'),
              duration: Duration(seconds: 2),
            ),
          );
        }

        // Obter tarefaId do grupo
        final grupo = await _chatService.obterGrupoPorId(widget.grupoId);
        if (grupo == null) {
          throw Exception('Grupo não encontrado');
        }

        // Ler bytes do arquivo
        Uint8List bytes;
        String? mimeType;

        if (kIsWeb) {
          // Web: usar bytes diretamente (path não está disponível)
          if (file.bytes == null || file.bytes!.isEmpty) {
            throw Exception('Arquivo vazio ou não foi possível ler');
          }
          bytes = Uint8List.fromList(file.bytes!);
          mimeType = file.extension != null
              ? _getMimeTypeFromExtension(file.extension!)
              : null;
          debugPrint(
            '[Chat] upload anexo (web) task=${grupo.tarefaId} file=$fileName bytes=${bytes.length}',
          );
        } else {
          // Mobile/Desktop: ler do arquivo usando path
          if (file.path == null) {
            throw Exception('Caminho do arquivo não disponível');
          }
          final fileObj = File(file.path!);
          bytes = await fileObj.readAsBytes();
          mimeType = _getMimeTypeFromExtension(fileName.split('.').last);
          debugPrint(
            '[Chat] upload anexo (device) task=${grupo.tarefaId} file=${file.path} bytes=${bytes.length}',
          );
        }

        if (bytes.isEmpty) {
          throw Exception('Arquivo vazio');
        }

        // Usar AnexoService para fazer upload (mesma tabela das tarefas)
        final anexoService = AnexoService();
        Anexo anexo;

        if (kIsWeb) {
          anexo = await anexoService.uploadAnexoFromBytes(
            taskId: grupo.tarefaId,
            bytes: bytes,
            nomeArquivo: fileName,
            mimeType: mimeType,
          );
        } else {
          anexo = await anexoService.uploadAnexo(
            taskId: grupo.tarefaId,
            file: File(file.path!),
          );
        }
        debugPrint(
          '[Chat] upload anexo OK task=${grupo.tarefaId} id=${anexo.id} path=${anexo.caminhoArquivo}',
        );

        // Obter URL assinada do arquivo
        final arquivoUrl = await anexoService.getSignedUrl(anexo);

        // Determinar tipo de arquivo
        final tipoArquivo = anexo.tipoArquivo;

        // Enviar mensagem com anexo
        // Para imagens e vídeos, não enviar nome do arquivo
        final conteudo = (tipoArquivo == 'imagem' || tipoArquivo == 'video')
            ? ''
            : fileName;
        await _enviarMensagemComAnexo(
          conteudo: conteudo,
          tipo: tipoArquivo,
          arquivoUrl: arquivoUrl,
        );

        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Arquivo enviado com sucesso!'),
              backgroundColor: Colors.green,
            ),
          );
        }
      }
    } catch (e) {
      debugPrint('[Chat] erro ao enviar arquivo: $e');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Erro ao enviar arquivo: $e'),
            backgroundColor: Colors.red,
          ),
        );
      }
    }
  }

  Future<void> _enviarMensagemComAnexo({
    required String conteudo,
    required String tipo,
    required String arquivoUrl,
  }) async {
    // Obter nome do usuário atual
    final authService = AuthServiceSimples();
    final nomeUsuario = authService.getUserName() ?? 'Você';
    final userId = _chatService.currentUserId ?? 'anonymous';

    // Criar mensagem temporária
    final mensagemTemporaria = Mensagem(
      grupoId: widget.grupoId,
      usuarioId: userId,
      usuarioNome: nomeUsuario,
      conteudo: conteudo,
      tipo: tipo,
      arquivoUrl: arquivoUrl,
      createdAt: DateTime.now(),
    );

    // Adicionar mensagem localmente imediatamente
    setState(() {
      _mensagens = [..._mensagens, mensagemTemporaria];
    });

    // Scroll para o final
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _scrollToBottom();
    });

    try {
      // Enviar mensagem ao servidor
      final mensagemEnviada = await _chatService.enviarMensagem(
        widget.grupoId,
        conteudo,
        tipo: tipo,
        arquivoUrl: arquivoUrl,
        usuarioNome: nomeUsuario,
      );

      // Atualizar a mensagem temporária
      setState(() {
        final index = _mensagens.indexWhere(
          (m) =>
              m.id == null &&
              m.conteudo == conteudo &&
              m.usuarioId == userId &&
              m.createdAt.difference(mensagemTemporaria.createdAt).inSeconds <
                  5,
        );
        if (index != -1) {
          _mensagens[index] = mensagemEnviada;
        } else {
          final existeMensagem = _mensagens.any(
            (m) => m.id == mensagemEnviada.id,
          );
          if (!existeMensagem) {
            _mensagens = [..._mensagens, mensagemEnviada];
          }
        }
      });

      WidgetsBinding.instance.addPostFrameCallback((_) {
        _scrollToBottom();
      });
    } catch (e) {
      // Remover mensagem temporária em caso de erro
      setState(() {
        _mensagens.removeWhere(
          (m) =>
              m.id == null &&
              m.conteudo == conteudo &&
              m.usuarioId == userId &&
              m.createdAt.difference(mensagemTemporaria.createdAt).inSeconds <
                  5,
        );
      });

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Erro ao enviar mensagem: $e'),
            backgroundColor: Colors.red,
          ),
        );
      }
    }
  }

  String? _getMimeTypeFromExtension(String extension) {
    final ext = extension.toLowerCase();
    final mimeTypes = {
      'jpg': 'image/jpeg',
      'jpeg': 'image/jpeg',
      'png': 'image/png',
      'gif': 'image/gif',
      'pdf': 'application/pdf',
      'doc': 'application/msword',
      'docx':
          'application/vnd.openxmlformats-officedocument.wordprocessingml.document',
      'xls': 'application/vnd.ms-excel',
      'xlsx':
          'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet',
      'mp4': 'video/mp4',
      'mp3': 'audio/mpeg',
    };
    return mimeTypes[ext];
  }

  Future<void> _enviarMensagem() async {
    final texto = _messageController.text.trim();
    if (texto.isEmpty) return;

    // Obter nome do usuário atual
    final authService = AuthServiceSimples();
    final nomeUsuario = authService.getUserName() ?? 'Você';
    final userId = _chatService.currentUserId ?? 'anonymous';

    // Processar menções no texto (detectar @menções)
    // TODO: Em produção, mapear nomes de menções para IDs de usuários
    final usuariosMencionados = <String>[];

    // Salvar ID da mensagem respondida antes de limpar
    final mensagemRespondidaId = _mensagemRespondendo?.id;
    final mensagemRespondida = _mensagemRespondendo;

    Map<String, dynamic>? structuredPayload;
    if (_selectedNotaIds.isNotEmpty || _selectedOrdemIds.isNotEmpty) {
      final itemsList = [];
      for (final id in _selectedNotaIds) {
        final info = _selectedNotasInfo.firstWhere((e) => e['id'] == id, orElse: () => {});
        final fb = _itemFeedbacks[id];
        itemsList.add({
          'tipo': 'NOTA',
          'id': id,
          'numero': info['nota'] ?? '',
          'descricao': info['descricao'] ?? '',
          'local': info['local'] ?? '',
          'sala': info['sala'] ?? '',
          'status': fb?['status'] ?? 'pendente',
          'percentual': fb?['percentual'],
          'motivoNaoExecucao': fb?['motivoNaoExecucao'],
          'comentario': fb?['comentario'],
        });
      }
      for (final id in _selectedOrdemIds) {
        final info = _selectedOrdensInfo.firstWhere((e) => e['id'] == id, orElse: () => {});
        final fb = _itemFeedbacks[id];
        itemsList.add({
          'tipo': 'ORDEM',
          'id': id,
          'numero': info['ordem'] ?? '',
          'descricao': info['descricao'] ?? '',
          'local': info['local'] ?? '',
          'sala': info['sala'] ?? '',
          'status': fb?['status'] ?? 'pendente',
          'percentual': fb?['percentual'],
          'motivoNaoExecucao': fb?['motivoNaoExecucao'],
          'comentario': fb?['comentario'],
        });
      }
      structuredPayload = {'items': itemsList};
    }

    // Criar mensagem temporária para adicionar imediatamente (otimistic update)
    final mensagemTemporaria = Mensagem(
      grupoId: widget.grupoId,
      usuarioId: userId,
      usuarioNome: nomeUsuario,
      conteudo: texto,
      mensagemRespondidaId: mensagemRespondidaId,
      mensagemRespondida: mensagemRespondida,
      usuariosMencionados: usuariosMencionados.isNotEmpty
          ? usuariosMencionados
          : null,
      structuredPayload: structuredPayload,
      createdAt: DateTime.now(),
    );

    // Adicionar mensagem localmente imediatamente
    setState(() {
      _mensagens = [..._mensagens, mensagemTemporaria];
    });
    _messageController.clear();
    _cancelarResposta(); // Limpar preview da resposta
    _focusNode.requestFocus();

    // Scroll para o final imediatamente
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _scrollToBottom();
    });

    try {
      // Enviar mensagem ao servidor (usar variáveis salvas, não _mensagemRespondendo que já foi limpo)
      final mensagemEnviada = await _chatService.enviarMensagem(
        widget.grupoId,
        texto,
        usuarioNome: nomeUsuario,
        mensagemRespondidaId: mensagemRespondidaId,
        usuariosMencionados: usuariosMencionados.isNotEmpty
            ? usuariosMencionados
            : null,
        // Adicionar tags se selecionadas
        refType: _selectedRefType,
        refId: _selectedRefId,
        refLabel: _selectedRefLabel,
        refExecutado: _selectedRefExecutado,
        structuredPayload: structuredPayload,
      );

      // Atualizar a mensagem temporária com os dados reais do servidor
      setState(() {
        final index = _mensagens.indexWhere(
          (m) =>
              m.id == null && // Mensagem temporária não tem ID
              m.conteudo == texto &&
              m.usuarioId == userId &&
              m.createdAt.difference(mensagemTemporaria.createdAt).inSeconds <
                  5,
        );
        if (index != -1) {
          _mensagens[index] = mensagemEnviada;
        } else {
          // Se não encontrou, verificar se a mensagem já existe (pelo ID)
          final existeMensagem = _mensagens.any(
            (m) => m.id == mensagemEnviada.id,
          );
          if (!existeMensagem) {
            _mensagens = [..._mensagens, mensagemEnviada];
          }
        }
      });

      // Scroll novamente após atualização
      WidgetsBinding.instance.addPostFrameCallback((_) {
        _scrollToBottom();
      });

      // Enfileirar feedbacks para envio ao backend (Etapa C)
      if (_taskId != null && (!_isGeralSelected && (_selectedNotaIds.isNotEmpty || _selectedOrdemIds.isNotEmpty))) {
        try {
          final uuid = const Uuid();
          final sessionId = uuid.v4();
          
          final session = ChatFeedbackSession(
            id: sessionId,
            taskId: _taskId!,
            messageId: mensagemEnviada.id,
            status: ChatFeedbackSessionStatus.submitted,
            createdBy: userId,
            createdAt: DateTime.now(),
            updatedAt: DateTime.now(),
            submittedAt: DateTime.now(),
            clientId: uuid.v4(),
          );

          final items = <ChatFeedbackItem>[];
          final feedbacks = <ChatItemFeedback>[];
          
          for (final id in _selectedNotaIds) {
            final itemId = uuid.v4();
            items.add(ChatFeedbackItem(
              id: itemId,
              sessionId: sessionId,
              taskId: _taskId!,
              itemType: ChatFeedbackItemType.nota,
              sourceItemId: id,
              createdBy: userId,
              createdAt: DateTime.now(),
            ));
            if (_itemFeedbacks.containsKey(id)) {
              final fb = _itemFeedbacks[id]!;
              feedbacks.add(ChatItemFeedback(
                id: uuid.v4(),
                feedbackItemId: itemId,
                sequenceNumber: 1,
                executionStatus: ExecutionStatus.fromString(fb['status'] ?? 'pendente'),
                executionPercentage: fb['percentual'] is double ? fb['percentual'] : (fb['percentual'] as num?)?.toDouble(),
                nonExecutionReason: fb['motivoNaoExecucao'] != null ? NonExecutionReason.fromString(fb['motivoNaoExecucao']) : null,
                comment: fb['comentario'],
                executionDate: DateTime.now(),
                followUpRequired: false,
                isClosed: false,
                createdBy: userId,
                createdAt: DateTime.now(),
                updatedAt: DateTime.now(),
              ));
            }
          }
          
          for (final id in _selectedOrdemIds) {
            final itemId = uuid.v4();
            items.add(ChatFeedbackItem(
              id: itemId,
              sessionId: sessionId,
              taskId: _taskId!,
              itemType: ChatFeedbackItemType.ordem,
              sourceItemId: id,
              createdBy: userId,
              createdAt: DateTime.now(),
            ));
            if (_itemFeedbacks.containsKey(id)) {
              final fb = _itemFeedbacks[id]!;
              feedbacks.add(ChatItemFeedback(
                id: uuid.v4(),
                feedbackItemId: itemId,
                sequenceNumber: 1,
                executionStatus: ExecutionStatus.fromString(fb['status'] ?? 'pendente'),
                executionPercentage: fb['percentual'] is double ? fb['percentual'] : (fb['percentual'] as num?)?.toDouble(),
                nonExecutionReason: fb['motivoNaoExecucao'] != null ? NonExecutionReason.fromString(fb['motivoNaoExecucao']) : null,
                comment: fb['comentario'],
                executionDate: DateTime.now(),
                followUpRequired: false,
                isClosed: false,
                createdBy: userId,
                createdAt: DateTime.now(),
                updatedAt: DateTime.now(),
              ));
            }
          }
          
          await _feedbackRepo.enqueueSessionSync(session, items, feedbacks, []);
          print('✅ [Chat] Sessão de feedback enfileirada: $sessionId');
          
          // Disparar sincronização em background para enviar a sessão que acabou de ser enfileirada
          SyncService().markHasLocalChanges();
          SyncService().syncAll();
        } catch (e) {
          print('⚠️ [Chat] Erro ao enfileirar sessão de feedback: $e');
        }
      }

      // Limpar rascunho de feedbacks
      _limparRascunho();
    } catch (e) {
      // Remover mensagem temporária em caso de erro
      setState(() {
        _mensagens.removeWhere(
          (m) =>
              m.id == null && // Mensagem temporária não tem ID
              m.conteudo == texto &&
              m.usuarioId == userId &&
              m.createdAt.difference(mensagemTemporaria.createdAt).inSeconds <
                  5,
        );
      });

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Erro ao enviar mensagem: $e'),
            backgroundColor: Colors.red,
          ),
        );
      }
    }
  }

  // ========== GRAVAÇÃO DE ÁUDIO ==========

  Future<void> _iniciarGravacaoAudio() async {
    try {
      final status = await Permission.microphone.request();
      if (!status.isGranted) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Permissão de microfone negada'),
              backgroundColor: Colors.orange,
            ),
          );
        }
        return;
      }

      final directory = await getTemporaryDirectory();
      final timestamp = DateTime.now().millisecondsSinceEpoch;
      _audioPath = '${directory.path}/audio_$timestamp.m4a';

      if (await _audioRecorder.hasPermission()) {
        await _audioRecorder.start(
          const RecordConfig(
            encoder: AudioEncoder.aacLc,
            bitRate: 128000,
            sampleRate: 44100,
          ),
          path: _audioPath!,
        );

        setState(() {
          _isRecording = true;
          _recordingDuration = 0;
        });

        _recordingTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
          setState(() {
            _recordingDuration++;
          });
        });
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Erro ao iniciar gravação: $e'),
            backgroundColor: Colors.red,
          ),
        );
      }
    }
  }



  String _formatarDuracao(int segundos) {
    final minutos = segundos ~/ 60;
    final segs = segundos % 60;
    return '${minutos.toString().padLeft(2, '0')}:${segs.toString().padLeft(2, '0')}';
  }

  Future<void> _pararGravacao() async {
    if (!_isRecording || _audioPath == null) return;

    try {
      final path = await _audioRecorder.stop();
      _recordingTimer?.cancel();

      setState(() {
        _isRecording = false;
        _recordingDuration = 0;
      });

      if (path != null && path.isNotEmpty) {
        await _enviarAudio(path);
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Erro ao parar gravação: $e'),
            backgroundColor: Colors.red,
          ),
        );
      }
    }
  }

  Future<void> _cancelarGravacao() async {
    if (!_isRecording) return;

    try {
      await _audioRecorder.stop();
      _recordingTimer?.cancel();

      setState(() {
        _isRecording = false;
        _recordingDuration = 0;
      });

      if (_audioPath != null) {
        final file = File(_audioPath!);
        if (await file.exists()) {
          await file.delete();
        }
      }
      _audioPath = null;
    } catch (e) {
      // Ignorar erros ao cancelar
    }
  }

  Future<void> _enviarAudio(String audioPath) async {
    try {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Enviando áudio...'),
            duration: Duration(seconds: 2),
          ),
        );
      }

      final grupo = await _chatService.obterGrupoPorId(widget.grupoId);
      if (grupo == null) {
        throw Exception('Grupo não encontrado');
      }

      final file = File(audioPath);
      final bytes = await file.readAsBytes();

      if (bytes.isEmpty) {
        throw Exception('Áudio vazio');
      }

      final anexoService = AnexoService();
      final anexo = await anexoService.uploadAnexoFromBytes(
        taskId: grupo.tarefaId,
        bytes: bytes,
        nomeArquivo: 'audio_${DateTime.now().millisecondsSinceEpoch}.m4a',
        mimeType: 'audio/m4a',
      );

      final arquivoUrl = await anexoService.getSignedUrl(anexo);

      await _enviarMensagemComAnexo(
        conteudo: '',
        tipo: 'audio',
        arquivoUrl: arquivoUrl,
      );

      if (await file.exists()) {
        await file.delete();
      }

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Áudio enviado com sucesso!'),
            backgroundColor: Colors.green,
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Erro ao enviar áudio: $e'),
            backgroundColor: Colors.red,
          ),
        );
      }
    }
  }

  // ========== ENVIO DE LOCALIZAÇÃO ==========

  Future<void> _enviarLocalizacao() async {
    try {
      bool serviceEnabled = await Geolocator.isLocationServiceEnabled();
      if (!serviceEnabled) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Serviço de localização desabilitado'),
              backgroundColor: Colors.orange,
            ),
          );
        }
        return;
      }

      LocationPermission permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
        if (permission == LocationPermission.denied) {
          if (mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(
                content: Text('Permissão de localização negada'),
                backgroundColor: Colors.orange,
              ),
            );
          }
          return;
        }
      }

      if (permission == LocationPermission.deniedForever) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Permissão de localização negada permanentemente'),
              backgroundColor: Colors.orange,
            ),
          );
        }
        return;
      }

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Obtendo localização...'),
            duration: Duration(seconds: 2),
          ),
        );
      }

      final position = await Geolocator.getCurrentPosition(
        desiredAccuracy: LocationAccuracy.high,
      );

      String? endereco =
          '${position.latitude.toStringAsFixed(6)}, ${position.longitude.toStringAsFixed(6)}';

      final authService = AuthServiceSimples();
      final nomeUsuario = authService.getUserName() ?? 'Você';
      final userId = _chatService.currentUserId ?? 'anonymous';

      final mensagemTemporaria = Mensagem(
        grupoId: widget.grupoId,
        usuarioId: userId,
        usuarioNome: nomeUsuario,
        conteudo: '📍 Localização',
        tipo: 'localizacao',
        localizacao: {
          'lat': position.latitude,
          'lng': position.longitude,
          'endereco': endereco,
        },
        createdAt: DateTime.now(),
      );

      setState(() {
        _mensagens = [..._mensagens, mensagemTemporaria];
      });

      WidgetsBinding.instance.addPostFrameCallback((_) {
        _scrollToBottom();
      });

      try {
        final mensagemEnviada = await _chatService.enviarMensagem(
          widget.grupoId,
          '📍 Localização',
          tipo: 'localizacao',
          usuarioNome: nomeUsuario,
          localizacao: {
            'lat': position.latitude,
            'lng': position.longitude,
            'endereco': endereco,
          },
        );

        setState(() {
          final index = _mensagens.indexWhere(
            (m) =>
                m.id == null &&
                m.conteudo == '📍 Localização' &&
                m.usuarioId == userId &&
                m.createdAt.difference(mensagemTemporaria.createdAt).inSeconds <
                    5,
          );
          if (index != -1) {
            _mensagens[index] = mensagemEnviada;
          } else {
            final existeMensagem = _mensagens.any(
              (m) => m.id == mensagemEnviada.id,
            );
            if (!existeMensagem) {
              _mensagens = [..._mensagens, mensagemEnviada];
            }
          }
        });

        WidgetsBinding.instance.addPostFrameCallback((_) {
          _scrollToBottom();
        });
      } catch (e) {
        setState(() {
          _mensagens.removeWhere(
            (m) =>
                m.id == null &&
                m.conteudo == '📍 Localização' &&
                m.usuarioId == userId &&
                m.createdAt.difference(mensagemTemporaria.createdAt).inSeconds <
                    5,
          );
        });

        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('Erro ao enviar localização: $e'),
              backgroundColor: Colors.red,
            ),
          );
        }
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Erro ao obter localização: $e'),
            backgroundColor: Colors.red,
          ),
        );
      }
    }
  }

  // ========== RESPOSTA A MENSAGENS ==========

  void _responderMensagem(Mensagem mensagem) {
    setState(() {
      _mensagemRespondendo = mensagem;
    });
    _focusNode.requestFocus();
  }

  void _cancelarResposta() {
    setState(() {
      _mensagemRespondendo = null;
    });
  }

  // ========== MARCAÇÃO DE USUÁRIOS ==========

  // TODO: Implementar sugestões de usuários ao digitar @
  // void _processarMencao(String texto) {
  //   final regex = RegExp(r'@(\w*)');
  //   final matches = regex.allMatches(texto);
  //   if (matches.isNotEmpty) {
  //     // Mostrar overlay com sugestões de usuários
  //   }
  // }

  // ========== WIDGETS DE EXIBIÇÃO ==========

  Widget _buildMensagemRespondida(Mensagem mensagem) {
    Mensagem? msgRespondida = mensagem.mensagemRespondida;

    // Se não temos a mensagem completa, buscar pelo ID
    if (msgRespondida == null && mensagem.mensagemRespondidaId != null) {
      msgRespondida = _mensagens.firstWhere(
        (m) => m.id == mensagem.mensagemRespondidaId,
        orElse: () => Mensagem(
          grupoId: mensagem.grupoId,
          usuarioId: 'unknown',
          conteudo: 'Mensagem não encontrada',
          createdAt: DateTime.now(),
        ),
      );
    }

    if (msgRespondida == null) return const SizedBox.shrink();

    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.all(8),
      decoration: BoxDecoration(
        color: Colors.grey[200],
        borderRadius: BorderRadius.circular(4),
        border: Border(left: BorderSide(color: Colors.blue[700]!, width: 3)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            msgRespondida.usuarioNome ?? 'Usuário',
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.bold,
              color: Colors.blue[700],
            ),
          ),
          const SizedBox(height: 2),
          Text(
            msgRespondida.conteudo.isNotEmpty
                ? msgRespondida.conteudo
                : (msgRespondida.tipo == 'imagem'
                      ? '📷 Imagem'
                      : msgRespondida.tipo == 'video'
                      ? '🎥 Vídeo'
                      : msgRespondida.tipo == 'audio'
                      ? '🎤 Áudio'
                      : msgRespondida.tipo == 'localizacao'
                      ? '📍 Localização'
                      : 'Arquivo'),
            style: TextStyle(fontSize: 12, color: Colors.grey[700]),
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
          ),
        ],
      ),
    );
  }

  Widget _buildLocalizacaoWidget(Mensagem mensagem) {
    final localizacao = mensagem.localizacao;
    if (localizacao == null) return const SizedBox.shrink();

    final lat = localizacao['lat'] as double?;
    final lng = localizacao['lng'] as double?;
    final endereco = localizacao['endereco'] as String?;

    if (lat == null || lng == null) return const SizedBox.shrink();

    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.grey[100],
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: Colors.grey[300]!),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.location_on, color: Colors.red[700], size: 20),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  endereco ??
                      '${lat.toStringAsFixed(6)}, ${lng.toStringAsFixed(6)}',
                  style: const TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          GestureDetector(
            onTap: () async {
              // Abrir no Google Maps ou Apple Maps
              final url = Uri.parse(
                'https://www.google.com/maps/search/?api=1&query=$lat,$lng',
              );
              if (await canLaunchUrl(url)) {
                await launchUrl(url, mode: LaunchMode.externalApplication);
              }
            },
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
              decoration: BoxDecoration(
                color: Colors.blue[700],
                borderRadius: BorderRadius.circular(4),
              ),
              child: const Text(
                'Abrir no mapa',
                style: TextStyle(
                  color: Colors.white,
                  fontSize: 12,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildConteudoComMencoes(Mensagem mensagem) {
    final conteudo = mensagem.conteudo;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final textColor = isDark ? Colors.white : Colors.black87;

    // Destacar menções e links no texto
    final spans = <TextSpan>[];
    final regex = RegExp(r'(@\w+)|(https?:\/\/[^\s]+|www\.[^\s]+)');
    int lastIndex = 0;

    for (final match in regex.allMatches(conteudo)) {
      // Texto antes da menção/link
      if (match.start > lastIndex) {
        spans.add(
          TextSpan(
            text: conteudo.substring(lastIndex, match.start),
            style: TextStyle(fontSize: 14, color: textColor),
          ),
        );
      }

      final textOrig = match.group(0)!;
      if (textOrig.startsWith('@')) {
        // Menção destacada
        spans.add(
          TextSpan(
            text: textOrig,
            style: const TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.bold,
              color: Colors.blue,
            ),
          ),
        );
      } else {
        // Link destacado
        spans.add(
          TextSpan(
            text: textOrig,
            style: const TextStyle(
              fontSize: 14,
              color: Colors.blue,
              decoration: TextDecoration.underline,
            ),
            recognizer: TapGestureRecognizer()
              ..onTap = () async {
                String url = textOrig;
                if (!url.startsWith('http')) {
                  url = 'https://$url';
                }
                final uri = Uri.parse(url);
                if (await canLaunchUrl(uri)) {
                  await launchUrl(uri, mode: LaunchMode.externalApplication);
                }
              },
          ),
        );
      }

      lastIndex = match.end;
    }

    // Texto restante
    if (lastIndex < conteudo.length) {
      spans.add(
        TextSpan(
          text: conteudo.substring(lastIndex),
          style: TextStyle(fontSize: 14, color: textColor),
        ),
      );
    }

    if (spans.isEmpty) {
      return Text(conteudo, style: TextStyle(fontSize: 14, color: textColor));
    }

    return SelectableText.rich(TextSpan(children: spans));
  }

  String _obterUrlPublicaDireto(String urlOriginal) {
    if (urlOriginal.isEmpty) return urlOriginal;

    try {
      final uri = Uri.parse(urlOriginal);
      final segments = uri.pathSegments;
      // Suporta qualquer bucket após /object/public/<bucket>/... ou /object/sign/<bucket>/...
      final objIdx = segments.indexOf('object');
      if (objIdx != -1 && objIdx + 2 < segments.length) {
        final mode = segments[objIdx + 1];
        if (mode == 'public' || mode == 'sign') {
          final bucketName = segments[objIdx + 2];
          if (objIdx + 3 < segments.length) {
            final caminhoArquivo = segments.sublist(objIdx + 3).join('/');
            return SupabaseConfig.client.storage
                .from(bucketName)
                .getPublicUrl(caminhoArquivo);
          }
        }
      }

      // Fallback legado para bucket 'anexos-tarefas'
      const bucketName = 'anexos-tarefas';
      final idx = segments.indexOf(bucketName);
      if (idx != -1 && idx < segments.length - 1) {
        final caminhoArquivo = segments.sublist(idx + 1).join('/');
        return SupabaseConfig.client.storage
            .from(bucketName)
            .getPublicUrl(caminhoArquivo);
      }
    } catch (_) {}

    return urlOriginal;
  }

  Widget _buildAnexoWidget(Mensagem mensagem) {
    final tipo = mensagem.tipo ?? 'arquivo';
    final urlOriginal = mensagem.arquivoUrl ?? '';
    final nomeArquivo = mensagem.conteudo;

    final urlPublica = _obterUrlPublicaDireto(urlOriginal);

    return _buildAnexoWidgetWithUrl(
      mensagem,
      urlPublica,
      tipo,
      nomeArquivo,
      fallbackUrl: urlOriginal != urlPublica ? urlOriginal : null,
    );
  }

  Widget _buildImageErrorFallback(String urlToOpen) {
    return Container(
      width: 350,
      height: 200,
      color: Colors.grey[200],
      padding: const EdgeInsets.all(12),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(Icons.broken_image_outlined, color: Colors.grey[600], size: 32),
          const SizedBox(height: 8),
          Text(
            'Não foi possível exibir a imagem',
            style: TextStyle(color: Colors.grey[700], fontSize: 12),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 8),
          TextButton.icon(
            onPressed: () async {
              final uri = Uri.tryParse(urlToOpen);
              if (uri != null && await canLaunchUrl(uri)) {
                await launchUrl(uri, mode: LaunchMode.externalApplication);
              }
            },
            icon: const Icon(Icons.open_in_new, size: 15),
            label: const Text('Abrir no navegador', style: TextStyle(fontSize: 12)),
          ),
        ],
      ),
    );
  }

  Widget _buildNetworkImageWithFallback(String primaryUrl, {String? fallbackUrl}) {
    if (kIsWeb) {
      return Image.network(
        primaryUrl,
        fit: BoxFit.cover,
        loadingBuilder: (context, child, loadingProgress) {
          if (loadingProgress == null) return child;
          return Container(
            width: 350,
            height: 220,
            color: Colors.grey[200],
            child: const Center(child: CircularProgressIndicator()),
          );
        },
        errorBuilder: (context, error, stackTrace) {
          if (fallbackUrl != null && fallbackUrl.isNotEmpty) {
            return Image.network(
              fallbackUrl,
              fit: BoxFit.cover,
              errorBuilder: (context, err2, st2) => _buildImageErrorFallback(primaryUrl),
            );
          }
          return _buildImageErrorFallback(primaryUrl);
        },
      );
    }

    return CachedNetworkImage(
      imageUrl: primaryUrl,
      fit: BoxFit.cover,
      placeholder: (context, url) => Container(
        width: 350,
        height: 220,
        color: Colors.grey[200],
        child: const Center(child: CircularProgressIndicator()),
      ),
      errorWidget: (context, url, error) {
        if (fallbackUrl != null && fallbackUrl.isNotEmpty) {
          return CachedNetworkImage(
            imageUrl: fallbackUrl,
            fit: BoxFit.cover,
            errorWidget: (context, u2, e2) => _buildImageErrorFallback(primaryUrl),
          );
        }
        return _buildImageErrorFallback(primaryUrl);
      },
    );
  }

  Widget _buildAnexoWidgetWithUrl(
    Mensagem mensagem,
    String url,
    String tipo,
    String nomeArquivo, {
    String? fallbackUrl,
  }) {
    // Para imagens: exibir diretamente com fallback resiliente
    if (tipo == 'imagem' && url.isNotEmpty) {
      return GestureDetector(
        onTap: () {
          _mostrarImagemFullScreen(url);
        },
        child: Container(
          margin: const EdgeInsets.only(bottom: 8),
          constraints: const BoxConstraints(maxWidth: 350, maxHeight: 400),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(8),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withOpacity(0.1),
                blurRadius: 4,
                offset: const Offset(0, 2),
              ),
            ],
          ),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(8),
            child: _buildNetworkImageWithFallback(url, fallbackUrl: fallbackUrl),
          ),
        ),
      );
    }

    // Para vídeos: exibir preview com botão de play
    if (tipo == 'video' && url.isNotEmpty) {
      return GestureDetector(
        onTap: () async {
          final uri = Uri.parse(url);
          if (await canLaunchUrl(uri)) {
            await launchUrl(uri, mode: LaunchMode.externalApplication);
          } else {
            if (mounted) {
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(
                  content: Text('Não foi possível abrir o vídeo'),
                  backgroundColor: Colors.orange,
                ),
              );
            }
          }
        },
        child: Container(
          margin: const EdgeInsets.only(bottom: 8),
          constraints: const BoxConstraints(maxWidth: 350, maxHeight: 250),
          decoration: BoxDecoration(
            color: Colors.black87,
            borderRadius: BorderRadius.circular(8),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withOpacity(0.2),
                blurRadius: 4,
                offset: const Offset(0, 2),
              ),
            ],
          ),
          child: Stack(
            alignment: Alignment.center,
            children: [
              // Preview do vídeo (pode ser uma imagem de preview ou cor sólida)
              Container(
                width: 350,
                height: 250,
                decoration: BoxDecoration(
                  color: Colors.black,
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Icon(
                  Icons.videocam,
                  size: 64,
                  color: Colors.white.withOpacity(0.7),
                ),
              ),
              // Botão de play
              Container(
                decoration: BoxDecoration(
                  color: Colors.white.withOpacity(0.9),
                  shape: BoxShape.circle,
                ),
                padding: const EdgeInsets.all(12),
                child: const Icon(
                  Icons.play_arrow,
                  size: 32,
                  color: Color(0xFF075E54),
                ),
              ),
              // Nome do arquivo no canto inferior
              Positioned(
                bottom: 8,
                left: 8,
                right: 8,
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: Colors.black.withOpacity(0.6),
                    borderRadius: BorderRadius.circular(4),
                  ),
                  child: Text(
                    nomeArquivo,
                    style: const TextStyle(color: Colors.white, fontSize: 12),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ),
            ],
          ),
        ),
      );
    }

    // Para áudio: exibir player
    if (tipo == 'audio' && url.isNotEmpty) {
      return Container(
        margin: const EdgeInsets.only(bottom: 8),
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: Colors.orange[50],
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: Colors.orange[200]!),
        ),
        child: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: Colors.orange[700],
                borderRadius: BorderRadius.circular(20),
              ),
              child: const Icon(
                Icons.play_arrow,
                color: Colors.white,
                size: 24,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Áudio',
                    style: TextStyle(fontSize: 14, fontWeight: FontWeight.w500),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    'Toque para reproduzir',
                    style: TextStyle(fontSize: 12, color: Colors.grey[600]),
                  ),
                ],
              ),
            ),
            IconButton(
              icon: const Icon(Icons.download),
              onPressed: () async {
                final uri = Uri.parse(url);
                if (await canLaunchUrl(uri)) {
                  await launchUrl(uri, mode: LaunchMode.externalApplication);
                }
              },
            ),
          ],
        ),
      );
    }

    // Para outros tipos: exibir como antes (documentos, etc)
    return GestureDetector(
      onTap: () async {
        if (url.isNotEmpty) {
          final uri = Uri.parse(url);
          if (await canLaunchUrl(uri)) {
            await launchUrl(uri, mode: LaunchMode.externalApplication);
          } else {
            if (mounted) {
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(
                  content: Text('Não foi possível abrir o arquivo'),
                  backgroundColor: Colors.orange,
                ),
              );
            }
          }
        }
      },
      child: Container(
        margin: const EdgeInsets.only(bottom: 8),
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: Colors.grey[200],
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: Colors.grey[300]!),
        ),
        child: Row(
          children: [
            Icon(
              _getIconForTipo(tipo),
              size: 32,
              color: _getColorForTipo(tipo),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    nomeArquivo,
                    style: const TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w500,
                    ),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  ),
                  const SizedBox(height: 4),
                  Text(
                    _getTipoLabel(tipo),
                    style: TextStyle(fontSize: 12, color: Colors.grey[600]),
                  ),
                ],
              ),
            ),
            Icon(Icons.download, size: 20, color: Colors.grey[600]),
          ],
        ),
      ),
    );
  }

  bool _isAgrupavelComoMidia(Mensagem m) {
    final tipo = m.tipo ?? '';
    final url = m.arquivoUrl ?? '';
    return (tipo == 'imagem' || tipo == 'video') &&
        url.isNotEmpty &&
        _mensagemEditandoId != m.id;
  }

  List<List<Mensagem>> _agruparMensagensParaExibicao(
    List<Mensagem> mensagens,
  ) {
    final grupos = <List<Mensagem>>[];
    for (final msg in mensagens) {
      if (grupos.isNotEmpty && _isAgrupavelComoMidia(msg)) {
        final ultimoGrupo = grupos.last;
        final prev = ultimoGrupo.last;
        final podeAgrupar = _isAgrupavelComoMidia(prev) &&
            msg.usuarioId == prev.usuarioId &&
            _isMesmoDia(msg.createdAt, prev.createdAt) &&
            msg.createdAt.difference(prev.createdAt).abs() <=
                const Duration(minutes: 2) &&
            msg.mensagemRespondidaId == null &&
            msg.mensagemRespondida == null &&
            msg.structuredPayload == null;
        if (podeAgrupar) {
          ultimoGrupo.add(msg);
          continue;
        }
      }
      grupos.add([msg]);
    }
    return grupos;
  }

  void _mostrarCarrosselFullScreen(
    List<String> imageUrls, {
    int initialIndex = 0,
  }) {
    if (imageUrls.isEmpty) return;
    final pageController = PageController(initialPage: initialIndex);
    var currentIndex = initialIndex;

    showDialog(
      context: context,
      barrierColor: Colors.black87,
      builder: (dialogContext) => StatefulBuilder(
        builder: (context, setDialogState) => Dialog(
          backgroundColor: Colors.transparent,
          insetPadding: EdgeInsets.zero,
          child: Stack(
            children: [
              Positioned.fill(
                child: PageView.builder(
                  controller: pageController,
                  itemCount: imageUrls.length,
                  onPageChanged: (idx) {
                    setDialogState(() => currentIndex = idx);
                  },
                  itemBuilder: (context, idx) {
                    return InteractiveViewer(
                      minScale: 0.5,
                      maxScale: 5.0,
                      child: Image.network(
                        imageUrls[idx],
                        fit: BoxFit.contain,
                        loadingBuilder: (context, child, loadingProgress) {
                          if (loadingProgress == null) return child;
                          return Container(
                            color: Colors.black,
                            child: const Center(
                              child: CircularProgressIndicator(),
                            ),
                          );
                        },
                        errorBuilder: (context, error, stackTrace) =>
                            const Center(
                          child: Icon(
                            Icons.broken_image_outlined,
                            color: Colors.white70,
                            size: 48,
                          ),
                        ),
                      ),
                    );
                  },
                ),
              ),
              if (imageUrls.length > 1 && currentIndex > 0)
                Positioned(
                  left: 16,
                  top: 0,
                  bottom: 0,
                  child: Center(
                    child: IconButton(
                      icon: const Icon(
                        Icons.chevron_left,
                        color: Colors.white,
                        size: 36,
                      ),
                      style: IconButton.styleFrom(
                        backgroundColor: Colors.black54,
                      ),
                      onPressed: () {
                        pageController.previousPage(
                          duration: const Duration(milliseconds: 200),
                          curve: Curves.easeOut,
                        );
                      },
                    ),
                  ),
                ),
              if (imageUrls.length > 1 && currentIndex < imageUrls.length - 1)
                Positioned(
                  right: 16,
                  top: 0,
                  bottom: 0,
                  child: Center(
                    child: IconButton(
                      icon: const Icon(
                        Icons.chevron_right,
                        color: Colors.white,
                        size: 36,
                      ),
                      style: IconButton.styleFrom(
                        backgroundColor: Colors.black54,
                      ),
                      onPressed: () {
                        pageController.nextPage(
                          duration: const Duration(milliseconds: 200),
                          curve: Curves.easeOut,
                        );
                      },
                    ),
                  ),
                ),
              Positioned(
                top: 16,
                left: 16,
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 6,
                  ),
                  decoration: BoxDecoration(
                    color: Colors.black54,
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: Text(
                    '${currentIndex + 1} / ${imageUrls.length}',
                    style: const TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ),
              Positioned(
                top: 16,
                right: 16,
                child: IconButton(
                  icon: const Icon(Icons.close, color: Colors.white, size: 28),
                  style: IconButton.styleFrom(backgroundColor: Colors.black54),
                  onPressed: () => Navigator.of(dialogContext).pop(),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _mostrarImagemFullScreen(String imageUrl) {
    showDialog(
      context: context,
      barrierColor: Colors.black87,
      builder: (context) => Dialog(
        backgroundColor: Colors.transparent,
        insetPadding: EdgeInsets.zero,
        child: Stack(
          children: [
            Positioned.fill(
              child: InteractiveViewer(
                minScale: 0.5,
                maxScale: 5.0,
                child: Image.network(
                  imageUrl,
                  fit: BoxFit.contain,
                  loadingBuilder: (context, child, loadingProgress) {
                    if (loadingProgress == null) return child;
                    return Container(
                      width: 300,
                      height: 300,
                      color: Colors.black,
                      child: Center(
                        child: CircularProgressIndicator(
                          value: loadingProgress.expectedTotalBytes != null
                              ? loadingProgress.cumulativeBytesLoaded /
                                    loadingProgress.expectedTotalBytes!
                              : null,
                          color: Colors.white,
                        ),
                      ),
                    );
                  },
                  errorBuilder: (context, error, stackTrace) {
                    return Container(
                      width: 300,
                      height: 300,
                      color: Colors.black,
                      child: const Center(
                        child: Icon(
                          Icons.error_outline,
                          color: Colors.white,
                          size: 48,
                        ),
                      ),
                    );
                  },
                ),
              ),
            ),
            Positioned(
              top: 40,
              right: 20,
              child: IconButton(
                icon: const Icon(Icons.close, color: Colors.white, size: 32),
                onPressed: () => Navigator.of(context).pop(),
              ),
            ),
          ],
        ),
      ),
    );
  }

  IconData _getIconForTipo(String tipo) {
    switch (tipo) {
      case 'imagem':
        return Icons.image;
      case 'video':
        return Icons.videocam;
      case 'audio':
        return Icons.audiotrack;
      case 'documento':
        return Icons.description;
      default:
        return Icons.attach_file;
    }
  }

  Color _getColorForTipo(String tipo) {
    switch (tipo) {
      case 'imagem':
        return Colors.purple;
      case 'video':
        return Colors.red;
      case 'audio':
        return Colors.orange;
      case 'documento':
        return Colors.blue;
      default:
        return Colors.grey;
    }
  }

  String _getTipoLabel(String tipo) {
    switch (tipo) {
      case 'imagem':
        return 'Imagem';
      case 'video':
        return 'Vídeo';
      case 'audio':
        return 'Áudio';
      case 'documento':
        return 'Documento';
      default:
        return 'Arquivo';
    }
  }

  void _iniciarEdicao(Mensagem mensagem) {
    setState(() {
      _mensagemEditandoId = mensagem.id;
      _editController.text = mensagem.conteudo;
    });
  }

  void _cancelarEdicao() {
    setState(() {
      _mensagemEditandoId = null;
      _editController.clear();
    });
  }

  Future<void> _salvarEdicao(Mensagem mensagem) async {
    final novoConteudo = _editController.text.trim();
    if (novoConteudo.isEmpty) {
      _cancelarEdicao();
      return;
    }

    if (novoConteudo == mensagem.conteudo) {
      _cancelarEdicao();
      return;
    }

    try {
      final mensagemEditada = await _chatService.editarMensagem(
        mensagem.id!,
        novoConteudo,
      );

      setState(() {
        final index = _mensagens.indexWhere((m) => m.id == mensagem.id);
        if (index != -1) {
          _mensagens[index] = mensagemEditada;
        }
        _mensagemEditandoId = null;
        _editController.clear();
      });
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Erro ao editar mensagem: $e'),
            backgroundColor: Colors.red,
          ),
        );
      }
    }
  }

  void _mostrarMenuMensagem(BuildContext context, Mensagem mensagem) {
    final isMinhaMensagem =
        mensagem.usuarioId == (_chatService.currentUserId ?? 'anonymous');

    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (context) => Container(
        decoration: const BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
        ),
        child: SafeArea(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              ListTile(
                leading: const Icon(Icons.reply),
                title: const Text('Responder'),
                onTap: () {
                  Navigator.pop(context);
                  _responderMensagem(mensagem);
                },
              ),
              // Opção para vincular mensagem a Nota/Ordem
              ListTile(
                leading: Icon(
                  mensagem.refType != null && mensagem.refType != 'GERAL'
                      ? Icons.label
                      : Icons.label_outline,
                  color: mensagem.refType == 'NOTA'
                      ? Colors.blue
                      : mensagem.refType == 'ORDEM'
                      ? Colors.green
                      : Colors.grey,
                ),
                title: Text(
                  mensagem.refType != null && mensagem.refType != 'GERAL'
                      ? 'Alterar vínculo'
                      : 'Vincular a Nota/Ordem',
                ),
                subtitle:
                    mensagem.refType != null && mensagem.refType != 'GERAL'
                    ? Text(
                        mensagem.refLabel ?? mensagem.refType!,
                        style: TextStyle(
                          fontSize: 12,
                          color: mensagem.refType == 'NOTA'
                              ? Colors.blue
                              : Colors.green,
                        ),
                      )
                    : null,
                onTap: () {
                  Navigator.pop(context);
                  _vincularMensagem(mensagem);
                },
              ),
              if (isMinhaMensagem && mensagem.tipo == 'texto')
                ListTile(
                  leading: const Icon(Icons.edit),
                  title: const Text('Editar'),
                  onTap: () {
                    Navigator.pop(context);
                    _iniciarEdicao(mensagem);
                  },
                ),
              ListTile(
                leading: const Icon(Icons.share),
                title: const Text('Compartilhar'),
                onTap: () {
                  Navigator.pop(context);
                  _compartilharMensagem(mensagem);
                },
              ),
              ListTile(
                leading: const Icon(Icons.forward),
                title: const Text('Encaminhar'),
                onTap: () {
                  Navigator.pop(context);
                  _encaminharMensagem(mensagem);
                },
              ),
              if (isMinhaMensagem)
                ListTile(
                  leading: const Icon(Icons.delete, color: Colors.red),
                  title: const Text(
                    'Excluir',
                    style: TextStyle(color: Colors.red),
                  ),
                  onTap: () {
                    Navigator.pop(context);
                    _confirmarExclusao(mensagem);
                  },
                ),
              const SizedBox(height: 8),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _compartilharMensagem(Mensagem mensagem) async {
    try {
      String textoCompartilhar = mensagem.conteudo;

      if (mensagem.arquivoUrl != null && mensagem.arquivoUrl!.isNotEmpty) {
        textoCompartilhar += '\n\nAnexo: ${mensagem.arquivoUrl}';
      }

      if (mensagem.usuarioNome != null) {
        textoCompartilhar = '${mensagem.usuarioNome}: $textoCompartilhar';
      }

      await Share.share(textoCompartilhar, subject: 'Mensagem do chat');
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Erro ao compartilhar: $e'),
            backgroundColor: Colors.red,
          ),
        );
      }
    }
  }

  Future<void> _vincularMensagem(Mensagem mensagem) async {
    if (_taskId == null) return;

    // Abrir dialog de seleção de tags
    final result = await showDialog<Map<String, dynamic>>(
      context: context,
      builder: (context) => ChatFeedbackItemPicker(
        taskId: _taskId!,
        initialIsGeralSelected: mensagem.refType == 'GERAL' || mensagem.refType == null,
        initialSelectedNotaIds: mensagem.refType == 'NOTA' && mensagem.refId != null ? {mensagem.refId!} : {},
        initialSelectedOrdemIds: mensagem.refType == 'ORDEM' && mensagem.refId != null ? {mensagem.refId!} : {},
      ),
    );

    if (result != null) {
      try {
        final bool isGeral = result['isGeral'];
        final List<String> selNotas = List<String>.from(result['selectedNotaIds']);
        final List<String> selOrdens = List<String>.from(result['selectedOrdemIds']);
        final List<Map<String, dynamic>> selNotasInfo = List<Map<String, dynamic>>.from(result['selectedNotasInfo']);
        final List<Map<String, dynamic>> selOrdensInfo = List<Map<String, dynamic>>.from(result['selectedOrdensInfo']);

        String newRefType = 'GERAL';
        String? newRefId;
        String? newRefLabel;

        if (isGeral) {
          newRefType = 'GERAL';
        } else if (selNotas.isNotEmpty && selOrdens.isEmpty && selNotas.length == 1) {
          newRefType = 'NOTA';
          newRefId = selNotas.first;
          newRefLabel = 'NOTA ${selNotasInfo.first['nota']}';
        } else if (selOrdens.isNotEmpty && selNotas.isEmpty && selOrdens.length == 1) {
          newRefType = 'ORDEM';
          newRefId = selOrdens.first;
          newRefLabel = 'ORDEM ${selOrdensInfo.first['ordem']}';
        } else {
          newRefType = 'GERAL';
        }

        // Atualizar tags da mensagem
        await _chatService.atualizarTagsMensagem(
          mensagem.id!,
          refType: newRefType,
          refId: newRefId,
          refLabel: newRefLabel,
        );

        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(
                newRefType == 'GERAL'
                    ? 'Mensagem desvinculada (Geral)'
                    : 'Mensagem vinculada a $newRefLabel',
              ),
            ),
          );
        }
      } catch (e) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('Erro ao atualizar: $e'),
              backgroundColor: Colors.red,
            ),
          );
        }
      }
    }
  }

  Future<void> _encaminharMensagem(Mensagem mensagem) async {
    try {
      // Carregar todos os grupos disponíveis
      final todasComunidades = await _chatService.listarComunidades();
      final todosGrupos = <String, List<GrupoChat>>{};

      for (var comunidade in todasComunidades) {
        final grupos = await _chatService.listarGruposPorComunidade(
          comunidade.id ?? '',
        );
        todosGrupos[comunidade.id ?? ''] = grupos;
      }

      // Mostrar dialog para selecionar grupo de destino
      final grupoSelecionado = await showDialog<String>(
        context: context,
        builder: (context) => Dialog(
          child: Container(
            width: MediaQuery.of(context).size.width * 0.8,
            constraints: const BoxConstraints(maxHeight: 500),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Padding(
                  padding: EdgeInsets.all(16),
                  child: Text(
                    'Encaminhar para',
                    style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                  ),
                ),
                Expanded(
                  child: ListView.builder(
                    shrinkWrap: true,
                    itemCount: todasComunidades.length,
                    itemBuilder: (context, indexComunidade) {
                      final comunidade = todasComunidades[indexComunidade];
                      final grupos = todosGrupos[comunidade.id ?? ''] ?? [];

                      return ExpansionTile(
                        title: Text(
                          '${comunidade.divisaoNome} - ${comunidade.segmentoNome}',
                        ),
                        children: grupos
                            .where(
                              (g) => (g.id ?? g.tarefaId) != widget.grupoId,
                            ) // Excluir grupo atual
                            .map(
                              (grupo) => ListTile(
                                leading: CircleAvatar(
                                  backgroundColor: const Color(0xFF075E54),
                                  child: Text(
                                    (grupo.tarefaNome.isNotEmpty)
                                        ? grupo.tarefaNome[0].toUpperCase()
                                        : 'G',
                                    style: const TextStyle(
                                      color: Colors.white,
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                                ),
                                title: Text(grupo.tarefaNome),
                                onTap: () {
                                  Navigator.of(
                                    context,
                                  ).pop(grupo.id ?? grupo.tarefaId);
                                },
                              ),
                            )
                            .toList(),
                      );
                    },
                  ),
                ),
                TextButton(
                  onPressed: () => Navigator.of(context).pop(),
                  child: const Text('Cancelar'),
                ),
              ],
            ),
          ),
        ),
      );

      if (grupoSelecionado != null && grupoSelecionado.isNotEmpty) {
        // Obter nome do usuário atual
        final authService = AuthServiceSimples();
        final nomeUsuario = authService.getUserName() ?? 'Você';

        // Criar mensagem encaminhada
        String conteudoEncaminhado = mensagem.conteudo;
        if (mensagem.arquivoUrl != null && mensagem.arquivoUrl!.isNotEmpty) {
          conteudoEncaminhado = '📎 ${mensagem.conteudo}';
        }

        // Enviar mensagem encaminhada
        await _chatService.enviarMensagem(
          grupoSelecionado,
          conteudoEncaminhado,
          tipo: mensagem.tipo,
          arquivoUrl: mensagem.arquivoUrl,
          usuarioNome: nomeUsuario,
        );

        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Mensagem encaminhada com sucesso!'),
              backgroundColor: Colors.green,
            ),
          );
        }
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Erro ao encaminhar mensagem: $e'),
            backgroundColor: Colors.red,
          ),
        );
      }
    }
  }

  Future<void> _confirmarExclusao(Mensagem mensagem) async {
    final confirmar = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Excluir mensagem'),
        content: const Text('Tem certeza que deseja excluir esta mensagem?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Cancelar'),
          ),
          TextButton(
            onPressed: () => Navigator.of(context).pop(true),
            style: TextButton.styleFrom(foregroundColor: Colors.red),
            child: const Text('Excluir'),
          ),
        ],
      ),
    );

    if (confirmar == true) {
      try {
        // Remover da UI primeiro para feedback imediato
        setState(() {
          _mensagens.removeWhere((m) => m.id == mensagem.id);
        });

        // Deletar no backend (Node.js fará soft delete no Supabase)
        await _chatService.excluirMensagem(mensagem.id!);

        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Mensagem excluída'),
              backgroundColor: Colors.green,
            ),
          );
        }
      } catch (e) {
        // Se falhar, adicionar de volta à lista
        if (mounted) {
          setState(() {
            // Recarregar mensagens do servidor para garantir sincronização
            _setupRealtimeSubscription();
          });

          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('Erro ao excluir mensagem: $e'),
              backgroundColor: Colors.red,
            ),
          );
        }
      }
    }
  }

  Widget _buildCampoEdicao(Mensagem mensagem) {
    return Row(
      children: [
        Expanded(
          child: TextField(
            controller: _editController,
            autofocus: true,
            style: const TextStyle(fontSize: 14),
            decoration: InputDecoration(
              isDense: true,
              contentPadding: const EdgeInsets.symmetric(
                horizontal: 8,
                vertical: 8,
              ),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(4),
                borderSide: BorderSide(color: Colors.grey[400]!),
              ),
              focusedBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(4),
                borderSide: const BorderSide(
                  color: Color(0xFF075E54),
                  width: 2,
                ),
              ),
            ),
            onSubmitted: (_) => _salvarEdicao(mensagem),
          ),
        ),
        const SizedBox(width: 8),
        IconButton(
          icon: const Icon(Icons.check, color: Colors.green),
          onPressed: () => _salvarEdicao(mensagem),
          padding: EdgeInsets.zero,
          constraints: const BoxConstraints(),
        ),
        IconButton(
          icon: const Icon(Icons.close, color: Colors.red),
          onPressed: _cancelarEdicao,
          padding: EdgeInsets.zero,
          constraints: const BoxConstraints(),
        ),
      ],
    );
  }

  String _formatarHora(DateTime date) {
    return '${date.hour.toString().padLeft(2, '0')}:${date.minute.toString().padLeft(2, '0')}';
  }

  bool _isMesmoDia(DateTime date1, DateTime date2) {
    return date1.year == date2.year &&
        date1.month == date2.month &&
        date1.day == date2.day;
  }

  String _formatarData(DateTime date) {
    final now = DateTime.now();
    if (_isMesmoDia(date, now)) {
      return 'Hoje';
    } else if (_isMesmoDia(date, now.subtract(const Duration(days: 1)))) {
      return 'Ontem';
    } else {
      return '${date.day}/${date.month}/${date.year}';
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final backgroundColor = isDark ? const Color(0xFF0B141A) : const Color(0xFFECE5DD);
    return DropTarget(
      onDragDone: (details) async {
        for (final file in details.files) {
          if (_isImageFile(file)) {
            await _processarImagem(file);
          }
        }
      },
      child: Scaffold(
        appBar: AppBar(
          title: Text(_grupoNome ?? 'Chat'),
          backgroundColor: const Color(0xFF075E54),
          foregroundColor: Colors.white,
          leading: widget.isEmbedded
              ? null
              : IconButton(
                  icon: const Icon(Icons.arrow_back),
                  onPressed: widget.onBack,
                ),
          actions: [
            IconButton(
              icon: const Icon(Icons.telegram),
              tooltip: 'Configurar Telegram',
              onPressed: () {
                showDialog(
                  context: context,
                  builder: (context) => TelegramConfigDialog(
                    grupoId: widget.grupoId,
                    grupoNome: _grupoNome ?? 'Grupo',
                  ),
                );
              },
            ),
            if (_taskId != null)
              IconButton(
                icon: Badge(
                  isLabelVisible: _anexosTarefa.isNotEmpty,
                  label: Text('${_anexosTarefa.length}'),
                  child: const Icon(Icons.assignment_outlined),
                ),
                tooltip: 'Observações & Anexos da Atividade',
                onPressed: () => _mostrarBottomSheetContextoTarefa(context),
              ),
            IconButton(
              icon: const Icon(Icons.more_vert),
              onPressed: () {
                // Menu de opções do grupo
              },
            ),
          ],
        ),
        body: Column(
          children: [
            // Contexto da Atividade (Observações e Anexos)
            if (_taskId != null)
              _buildActivityContextBanner(context),
            // Lista de mensagens
            Expanded(
              child: Container(
                color: backgroundColor,
                child: _isLoading
                  ? const Center(child: CircularProgressIndicator())
                  : _mensagens.isEmpty
                  ? Center(
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(
                            Icons.chat_bubble_outline,
                            size: 64,
                            color: Colors.grey[400],
                          ),
                          const SizedBox(height: 16),
                          Text(
                            'Nenhuma mensagem ainda',
                            style: TextStyle(
                              fontSize: 16,
                              color: Colors.grey[600],
                            ),
                          ),
                          const SizedBox(height: 8),
                          Text(
                            'Envie a primeira mensagem!',
                            style: TextStyle(
                              fontSize: 14,
                              color: Colors.grey[500],
                            ),
                          ),
                        ],
                      ),
                    )
                  : Builder(
                      builder: (context) {
                        final grupos = _agruparMensagensParaExibicao(_mensagens);
                        return ListView.builder(
                          controller: _scrollController,
                          padding: const EdgeInsets.symmetric(vertical: 8),
                          itemCount: grupos.length,
                          itemBuilder: (context, index) {
                            final grupo = grupos[index];
                            final mensagem = grupo.first;
                            final isCarousel = grupo.length > 1;
                            final ultimaMensagem = grupo.last;
                            final isMinhaMensagem =
                                mensagem.usuarioId ==
                                (_chatService.currentUserId ?? 'anonymous');

                            // Verificar se precisa mostrar data
                            final mostrarData =
                                index == 0 ||
                                !_isMesmoDia(
                                  mensagem.createdAt,
                                  grupos[index - 1].first.createdAt,
                                );

                            return Column(
                              children: [
                                if (mostrarData)
                                  Container(
                                    margin: const EdgeInsets.symmetric(vertical: 8),
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 12,
                                      vertical: 4,
                                    ),
                                    decoration: BoxDecoration(
                                      color: Colors.grey[300],
                                      borderRadius: BorderRadius.circular(12),
                                    ),
                                    child: Text(
                                      _formatarData(mensagem.createdAt),
                                      style: TextStyle(
                                        fontSize: 12,
                                        color: Colors.grey[700],
                                      ),
                                    ),
                                  ),
                                Align(
                                  alignment: isMinhaMensagem
                                      ? Alignment.centerRight
                                      : Alignment.centerLeft,
                                  child: GestureDetector(
                                    onLongPress: isCarousel
                                        ? null
                                        : () => _mostrarMenuMensagem(context, mensagem),
                                    child: Container(
                                      margin: EdgeInsets.only(
                                        left: isMinhaMensagem ? 60 : 8,
                                        right: isMinhaMensagem ? 8 : 60,
                                        bottom: 4,
                                      ),
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 12,
                                        vertical: 8,
                                      ),
                                      decoration: BoxDecoration(
                                        color: isMinhaMensagem
                                            ? (isDark ? const Color(0xFF005C4B) : const Color(0xFFD9FDD3))
                                            : (isDark ? const Color(0xFF202C33) : Colors.white),
                                        borderRadius: BorderRadius.only(
                                          topLeft: const Radius.circular(12),
                                          topRight: const Radius.circular(12),
                                          bottomLeft: Radius.circular(isMinhaMensagem ? 12 : 0),
                                          bottomRight: Radius.circular(isMinhaMensagem ? 0 : 12),
                                        ),
                                        boxShadow: [
                                          BoxShadow(
                                            color: Colors.black.withOpacity(isDark ? 0.2 : 0.06),
                                            blurRadius: 1.5,
                                            offset: const Offset(0, 1),
                                          ),
                                        ],
                                      ),
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          if (!isMinhaMensagem)
                                            Padding(
                                              padding: const EdgeInsets.only(
                                                bottom: 4,
                                              ),
                                              child: Text(
                                                mensagem.usuarioNome ?? 'Usuário',
                                                style: TextStyle(
                                                  fontSize: 12,
                                                  fontWeight: FontWeight.bold,
                                                  color: Colors.blue[700],
                                                ),
                                              ),
                                            ),
                                          // Exibir payload de feedback estruturado (novo)
                                          if (mensagem.structuredPayload != null &&
                                              mensagem.structuredPayload!['items'] != null)
                                            _buildFeedbackCard(mensagem)
                                          // Exibir badge de tag legado se houver
                                          else if (mensagem.refType != null &&
                                              mensagem.refType != 'GERAL')
                                            Padding(
                                              padding: const EdgeInsets.only(
                                                bottom: 4,
                                              ),
                                              child: Container(
                                                padding: EdgeInsets.symmetric(
                                                  horizontal: 8,
                                                  vertical: 4,
                                                ),
                                                decoration: BoxDecoration(
                                                  color: mensagem.refType == 'NOTA'
                                                      ? Colors.blue
                                                      : Colors.green,
                                                  borderRadius:
                                                      BorderRadius.circular(12),
                                                ),
                                                child: Text(
                                                  mensagem.refLabel ??
                                                      mensagem.refType!,
                                                  style: TextStyle(
                                                    color: Colors.white,
                                                    fontSize: 10,
                                                    fontWeight: FontWeight.w500,
                                                  ),
                                                ),
                                              ),
                                            ),
                                          // Exibir mensagem respondida se houver
                                          if (mensagem.mensagemRespondidaId !=
                                                  null ||
                                              mensagem.mensagemRespondida != null)
                                            _buildMensagemRespondida(mensagem),
                                          if (isCarousel)
                                            _ChatMediaCarousel(
                                              mensagens: grupo,
                                              resolvePublicUrl: _obterUrlPublicaDireto,
                                              imageBuilder: (url, fallbackUrl) =>
                                                  _buildNetworkImageWithFallback(
                                                url,
                                                fallbackUrl: fallbackUrl,
                                              ),
                                              onOpenImageCarousel: (urls, idx) =>
                                                  _mostrarCarrosselFullScreen(
                                                urls,
                                                initialIndex: idx,
                                              ),
                                              onLongPressMessage: (m) =>
                                                  _mostrarMenuMensagem(context, m),
                                            )
                                          else ...[
                                            // Exibir localização se houver
                                            if (mensagem.tipo == 'localizacao' &&
                                                mensagem.localizacao != null)
                                              _buildLocalizacaoWidget(mensagem),
                                            // Exibir anexo se houver
                                            if (mensagem.arquivoUrl != null &&
                                                mensagem.arquivoUrl!.isNotEmpty)
                                              _buildAnexoWidget(mensagem),
                                            // Exibir conteúdo da mensagem (ou campo de edição)
                                            if (_mensagemEditandoId == mensagem.id)
                                              _buildCampoEdicao(mensagem)
                                            else if (mensagem.conteudo.isNotEmpty)
                                              _buildConteudoComMencoes(mensagem),
                                          ],
                                          const SizedBox(height: 4),
                                          // Hora da mensagem e indicador de edição
                                          Row(
                                            mainAxisSize: MainAxisSize.min,
                                            mainAxisAlignment:
                                                MainAxisAlignment.end,
                                            children: [
                                              if (!isCarousel &&
                                                  mensagem.updatedAt != null &&
                                                  mensagem.updatedAt!.isAfter(
                                                    mensagem.createdAt,
                                                  ))
                                                Padding(
                                                  padding: const EdgeInsets.only(
                                                    right: 4,
                                                  ),
                                                  child: Text(
                                                    'editado',
                                                    style: TextStyle(
                                                      fontSize: 10,
                                                      fontStyle: FontStyle.italic,
                                                      color: Colors.grey[500],
                                                    ),
                                                  ),
                                                ),
                                              Text(
                                                _formatarHora(ultimaMensagem.createdAt),
                                                style: TextStyle(
                                                  fontSize: 11,
                                                  color: Colors.grey[600],
                                                ),
                                              ),
                                            ],
                                          ),
                                        ],
                                      ),
                                    ),
                                  ),
                                ),
                              ],
                            );
                          },
                        );
                      },
                    ),
              ),
            ),
            // Preview da resposta (se houver)
            if (_mensagemRespondendo != null)
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 8,
                ),
                decoration: BoxDecoration(
                  color: Colors.grey[100],
                  border: Border(top: BorderSide(color: Colors.grey[300]!)),
                ),
                child: Row(
                  children: [
                    Container(width: 3, height: 40, color: Colors.blue[700]),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            _mensagemRespondendo!.usuarioNome ?? 'Usuário',
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.bold,
                              color: Colors.blue[700],
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            _mensagemRespondendo!.conteudo.isNotEmpty
                                ? _mensagemRespondendo!.conteudo
                                : (_mensagemRespondendo!.tipo == 'imagem'
                                      ? '📷 Imagem'
                                      : _mensagemRespondendo!.tipo == 'video'
                                      ? '🎥 Vídeo'
                                      : _mensagemRespondendo!.tipo == 'audio'
                                      ? '🎤 Áudio'
                                      : _mensagemRespondendo!.tipo ==
                                            'localizacao'
                                      ? '📍 Localização'
                                      : 'Arquivo'),
                            style: TextStyle(
                              fontSize: 12,
                              color: Colors.grey[700],
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ],
                      ),
                    ),
                    IconButton(
                      icon: const Icon(Icons.close, size: 20),
                      onPressed: _cancelarResposta,
                      padding: EdgeInsets.zero,
                      constraints: const BoxConstraints(),
                    ),
                  ],
                ),
              ),
            // Campo de input
            Container(
              decoration: BoxDecoration(
                color: Colors.white,
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withOpacity(0.1),
                    blurRadius: 4,
                    offset: const Offset(0, -2),
                  ),
                ],
              ),
              child: SafeArea(
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 8,
                  ),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      // Seletor de tag (badge)
                      if (_taskId != null) _buildCurrentTagIndicator(),
                      _isRecording
                          ? Row(
                              children: [
                                const SizedBox(width: 12),
                                const _PulsingRecordIcon(),
                                const SizedBox(width: 8),
                                Text(
                                  'Gravando... ${_formatarDuracao(_recordingDuration)}',
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w600,
                                    color: Colors.red,
                                    fontSize: 15,
                                  ),
                                ),
                                const Spacer(),
                                IconButton(
                                  icon: const Icon(Icons.delete, color: Colors.red),
                                  onPressed: _cancelarGravacao,
                                  tooltip: 'Cancelar gravação',
                                ),
                                const SizedBox(width: 8),
                                Container(
                                  margin: const EdgeInsets.only(right: 4),
                                  decoration: const BoxDecoration(
                                    color: Color(0xFF075E54),
                                    shape: BoxShape.circle,
                                  ),
                                  child: IconButton(
                                    icon: const Icon(Icons.send, color: Colors.white, size: 20),
                                    onPressed: _pararGravacao,
                                    tooltip: 'Enviar áudio',
                                  ),
                                ),
                              ],
                            )
                          : Row(
                              children: [
                                IconButton(
                                  icon: const Icon(Icons.attach_file),
                                  onPressed: _mostrarOpcoesAnexo,
                                ),
                                Expanded(
                                  child: Focus(
                                    onKeyEvent: (node, event) {
                                      // Detectar Enter pressionado sem Shift
                                      if (event is KeyDownEvent &&
                                          event.logicalKey ==
                                              LogicalKeyboardKey.enter) {
                                        // Verificar se Shift não está pressionado
                                        final isShiftPressed =
                                            HardwareKeyboard.instance.isShiftPressed;
                                        if (!isShiftPressed &&
                                            _messageController.text
                                                .trim()
                                                .isNotEmpty) {
                                          // Enviar mensagem
                                          _enviarMensagem();
                                          return KeyEventResult.handled;
                                        }
                                      }
                                      return KeyEventResult.ignored;
                                    },
                                    child: TextField(
                                      controller: _messageController,
                                      focusNode: _focusNode,
                                      onTap: () {
                                        // Fechar emoji picker quando focar no campo de texto
                                        if (_mostrarEmojiPicker) {
                                          setState(() {
                                            _mostrarEmojiPicker = false;
                                          });
                                        }
                                      },
                                      decoration: InputDecoration(
                                        hintText: _mensagemRespondendo != null
                                            ? 'Digite sua resposta...'
                                            : 'Digite uma mensagem...',
                                        border: OutlineInputBorder(
                                          borderRadius: BorderRadius.circular(24),
                                          borderSide: BorderSide.none,
                                        ),
                                        filled: true,
                                        fillColor: Colors.grey[200],
                                        contentPadding: const EdgeInsets.symmetric(
                                          horizontal: 16,
                                          vertical: 10,
                                        ),
                                      ),
                                      maxLines: null,
                                      minLines: 1,
                                      textCapitalization:
                                          TextCapitalization.sentences,
                                      textInputAction: TextInputAction.newline,
                                    ),
                                  ),
                                ),
                                IconButton(
                                  icon: Icon(
                                    _mostrarEmojiPicker
                                        ? Icons.keyboard
                                        : Icons.emoji_emotions,
                                    color: _mostrarEmojiPicker
                                        ? Colors.blue
                                        : Colors.grey[600],
                                  ),
                                  onPressed: () {
                                    setState(() {
                                      _mostrarEmojiPicker = !_mostrarEmojiPicker;
                                    });
                                    if (_mostrarEmojiPicker) {
                                      _focusNode.unfocus();
                                    } else {
                                      _focusNode.requestFocus();
                                    }
                                  },
                                ),
                                ValueListenableBuilder<TextEditingValue>(
                                  valueListenable: _messageController,
                                  builder: (context, value, child) {
                                    final temTexto = value.text.trim().isNotEmpty;
                                    return IconButton(
                                      icon: Icon(
                                        temTexto ? Icons.send : Icons.mic,
                                        color: const Color(0xFF075E54),
                                      ),
                                      onPressed: temTexto ? _enviarMensagem : _iniciarGravacaoAudio,
                                    );
                                  },
                                ),
                              ],
                            ),
                      // Emoji picker
                      if (_mostrarEmojiPicker)
                        SizedBox(
                          height: 250,
                          child: EmojiPicker(
                            onEmojiSelected: (category, emoji) {
                              // Inserir emoji no campo de texto
                              final text = _messageController.text;
                              final selection = _messageController.selection;
                              final newText = text.replaceRange(
                                selection.start,
                                selection.end,
                                emoji.emoji,
                              );
                              _messageController.value = TextEditingValue(
                                text: newText,
                                selection: TextSelection.collapsed(
                                  offset: selection.start + emoji.emoji.length,
                                ),
                              );
                            },
                            config: Config(
                              height: 256,
                              checkPlatformCompatibility: true,
                              emojiViewConfig: EmojiViewConfig(
                                emojiSizeMax:
                                    28 *
                                    (kIsWeb
                                        ? 1.0
                                        : (Platform.isIOS ? 1.20 : 1.0)),
                                backgroundColor: Colors.white,
                              ),
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
  Widget _buildFeedbackCard(Mensagem mensagem) {
    final items = mensagem.structuredPayload!['items'] as List;
    if (items.isEmpty) return const SizedBox.shrink();

    final isDark = Theme.of(context).brightness == Brightness.dark;
    
    return Container(
      margin: const EdgeInsets.only(bottom: 8, top: 4),
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF1E293B) : const Color(0xFFF1F5F9),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: isDark ? const Color(0xFF334155) : const Color(0xFFE2E8F0),
          width: 1,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            child: Row(
              children: [
                Icon(Icons.assignment_turned_in, size: 16, color: isDark ? Colors.blue[300] : Colors.blue[700]),
                const SizedBox(width: 6),
                Text(
                  'Feedbacks de Execução',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.bold,
                    color: isDark ? Colors.blue[300] : Colors.blue[700],
                  ),
                ),
              ],
            ),
          ),
          const Divider(height: 1, thickness: 1),
          ...items.map((item) {
            final tipo = item['tipo'] ?? '';
            final numero = item['numero'] ?? '';
            final status = item['status'] ?? 'pendente';
            
            Color statusColor;
            IconData statusIcon;
            String statusText;
            
            switch (status) {
              case 'executado':
                statusColor = Colors.green;
                statusIcon = Icons.check_circle;
                statusText = 'Executado';
                break;
              case 'parcial':
                statusColor = Colors.orange;
                statusIcon = Icons.timelapse;
                statusText = 'Parcial';
                break;
              case 'nao_executado':
                statusColor = Colors.red;
                statusIcon = Icons.cancel;
                statusText = 'Não Executado';
                break;
              case 'nao_aplicavel':
                statusColor = Colors.grey;
                statusIcon = Icons.block;
                statusText = 'Não Aplicável';
                break;
              default:
                statusColor = Colors.blueGrey;
                statusIcon = Icons.pending;
                statusText = 'Pendente';
            }

            return Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Row(
                        children: [
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                            decoration: BoxDecoration(
                              color: (tipo == 'NOTA' ? Colors.blue : Colors.teal).withOpacity(0.1),
                              borderRadius: BorderRadius.circular(4),
                              border: Border.all(
                                color: (tipo == 'NOTA' ? Colors.blue : Colors.teal).withOpacity(0.3),
                              ),
                            ),
                            child: Text(
                              '$tipo $numero',
                              style: TextStyle(
                                fontSize: 10,
                                fontWeight: FontWeight.bold,
                                color: tipo == 'NOTA' ? Colors.blue : Colors.teal,
                              ),
                            ),
                          ),
                        ],
                      ),
                      Row(
                        children: [
                          Icon(statusIcon, size: 14, color: statusColor),
                          const SizedBox(width: 4),
                          Text(
                            statusText,
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w600,
                              color: statusColor,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                  if (item['comentario'] != null && item['comentario'].toString().isNotEmpty)
                    Padding(
                      padding: const EdgeInsets.only(top: 4),
                      child: Text(
                        '"${item['comentario']}"',
                        style: TextStyle(
                          fontSize: 12,
                          fontStyle: FontStyle.italic,
                          color: isDark ? Colors.grey[400] : Colors.grey[700],
                        ),
                      ),
                    ),
                ],
              ),
            );
          }),
        ],
      ),
    );
  }
}

class _PulsingRecordIcon extends StatefulWidget {
  const _PulsingRecordIcon();

  @override
  State<_PulsingRecordIcon> createState() => _PulsingRecordIconState();
}

class _PulsingRecordIconState extends State<_PulsingRecordIcon>
    with SingleTickerProviderStateMixin {
  late AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1000),
    )..repeat(reverse: true);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return FadeTransition(
      opacity: Tween<double>(begin: 0.2, end: 1.0).animate(_controller),
      child: const Icon(Icons.fiber_manual_record, color: Colors.red, size: 20),
    );
  }
}

class _ChatMediaCarousel extends StatefulWidget {
  final List<Mensagem> mensagens;
  final String Function(String url) resolvePublicUrl;
  final Widget Function(String url, String? fallbackUrl) imageBuilder;
  final void Function(List<String> imageUrls, int initialIndex)
      onOpenImageCarousel;
  final void Function(Mensagem mensagem) onLongPressMessage;

  const _ChatMediaCarousel({
    required this.mensagens,
    required this.resolvePublicUrl,
    required this.imageBuilder,
    required this.onOpenImageCarousel,
    required this.onLongPressMessage,
  });

  @override
  State<_ChatMediaCarousel> createState() => _ChatMediaCarouselState();
}

class _ChatMediaCarouselState extends State<_ChatMediaCarousel> {
  late final PageController _pageController;
  int _currentIndex = 0;

  @override
  void initState() {
    super.initState();
    _pageController = PageController();
  }

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  Future<void> _abrirVideo(BuildContext context, String url) async {
    final uri = Uri.parse(url);
    if (await canLaunchUrl(uri)) {
      await launchUrl(uri, mode: LaunchMode.externalApplication);
    } else if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Não foi possível abrir o vídeo'),
          backgroundColor: Colors.orange,
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final total = widget.mensagens.length;
    final currentMsg = widget.mensagens[_currentIndex.clamp(0, total - 1)];
    final imageUrls = widget.mensagens
        .where((m) => m.tipo == 'imagem' && (m.arquivoUrl ?? '').isNotEmpty)
        .map((m) => widget.resolvePublicUrl(m.arquivoUrl!))
        .toList();

    final legendas = widget.mensagens
        .map((m) => m.conteudo.trim())
        .where((c) => c.isNotEmpty)
        .toSet()
        .toList();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        GestureDetector(
          onLongPress: () => widget.onLongPressMessage(currentMsg),
          child: SizedBox(
            width: 320,
            height: 250,
            child: ClipRRect(
              borderRadius: BorderRadius.circular(10),
              child: Stack(
                children: [
                  PageView.builder(
                    controller: _pageController,
                    itemCount: total,
                    onPageChanged: (idx) {
                      setState(() => _currentIndex = idx);
                    },
                    itemBuilder: (context, idx) {
                      final msg = widget.mensagens[idx];
                      final urlOriginal = msg.arquivoUrl ?? '';
                      final urlPublica = widget.resolvePublicUrl(urlOriginal);
                      final fallback =
                          urlOriginal != urlPublica ? urlOriginal : null;

                      if (msg.tipo == 'video') {
                        return InkWell(
                          onTap: () => _abrirVideo(context, urlPublica),
                          child: Container(
                            color: Colors.black87,
                            child: Stack(
                              alignment: Alignment.center,
                              children: [
                                Container(
                                  padding: const EdgeInsets.all(14),
                                  decoration: const BoxDecoration(
                                    color: Colors.black54,
                                    shape: BoxShape.circle,
                                  ),
                                  child: const Icon(
                                    Icons.play_arrow,
                                    color: Colors.white,
                                    size: 40,
                                  ),
                                ),
                                Positioned(
                                  bottom: 8,
                                  left: 10,
                                  right: 10,
                                  child: Text(
                                    msg.conteudo.isNotEmpty
                                        ? msg.conteudo
                                        : 'Vídeo',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                      color: Colors.white,
                                      fontSize: 12,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        );
                      }

                      return InkWell(
                        onTap: () {
                          final imgIdx = imageUrls.indexOf(urlPublica);
                          widget.onOpenImageCarousel(
                            imageUrls,
                            imgIdx >= 0 ? imgIdx : 0,
                          );
                        },
                        child: widget.imageBuilder(urlPublica, fallback),
                      );
                    },
                  ),
                  // Contador no canto superior direito
                  Positioned(
                    top: 8,
                    right: 8,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 3,
                      ),
                      decoration: BoxDecoration(
                        color: Colors.black54,
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Text(
                        '${_currentIndex + 1} / $total',
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ),
                  // Seta esquerda
                  if (_currentIndex > 0)
                    Positioned(
                      left: 6,
                      top: 0,
                      bottom: 0,
                      child: Center(
                        child: InkWell(
                          onTap: () {
                            _pageController.previousPage(
                              duration: const Duration(milliseconds: 200),
                              curve: Curves.easeOut,
                            );
                          },
                          borderRadius: BorderRadius.circular(16),
                          child: Container(
                            width: 28,
                            height: 28,
                            decoration: const BoxDecoration(
                              color: Colors.black45,
                              shape: BoxShape.circle,
                            ),
                            child: const Icon(
                              Icons.chevron_left,
                              color: Colors.white,
                              size: 20,
                            ),
                          ),
                        ),
                      ),
                    ),
                  // Seta direita
                  if (_currentIndex < total - 1)
                    Positioned(
                      right: 6,
                      top: 0,
                      bottom: 0,
                      child: Center(
                        child: InkWell(
                          onTap: () {
                            _pageController.nextPage(
                              duration: const Duration(milliseconds: 200),
                              curve: Curves.easeOut,
                            );
                          },
                          borderRadius: BorderRadius.circular(16),
                          child: Container(
                            width: 28,
                            height: 28,
                            decoration: const BoxDecoration(
                              color: Colors.black45,
                              shape: BoxShape.circle,
                            ),
                            child: const Icon(
                              Icons.chevron_right,
                              color: Colors.white,
                              size: 20,
                            ),
                          ),
                        ),
                      ),
                    ),
                  // Indicadores de página (bolinhas)
                  Positioned(
                    bottom: 8,
                    left: 0,
                    right: 0,
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: List.generate(total, (idx) {
                        final ativo = idx == _currentIndex;
                        return Container(
                          width: ativo ? 8 : 6,
                          height: ativo ? 8 : 6,
                          margin: const EdgeInsets.symmetric(horizontal: 2.5),
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: ativo ? Colors.white : Colors.white54,
                          ),
                        );
                      }),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
        if (legendas.isNotEmpty) ...[
          const SizedBox(height: 6),
          Text(
            legendas.join('\n'),
            style: const TextStyle(fontSize: 14),
          ),
        ],
      ],
    );
  }
}
