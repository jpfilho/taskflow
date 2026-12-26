import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'package:uuid/uuid.dart';
import '../design_system/taskflow_design_system.dart';
import 'common/activity_table_style.dart';
import 'common/sap_table_style.dart';
import '../models/task.dart';
import '../services/nota_sap_service.dart';
import '../services/nota_sap_pdf_export_service.dart';
import '../services/pdf_share_service.dart';
import '../services/ordem_service.dart';
import '../services/at_service.dart';
import '../services/si_service.dart';
import '../services/auth_service_simples.dart';
import '../models/nota_sap.dart';
import '../models/ordem.dart';
import '../models/at.dart';
import '../models/si.dart';
import 'anexos_section.dart';
import 'pex_apr_crc_view.dart';
import 'task_form_dialog.dart';
import '../services/task_service.dart';
import '../services/executor_service.dart';
import '../services/chat_service.dart';
import '../models/grupo_chat.dart';
import '../utils/clipboard_helper.dart';
import '../utils/file_export_helper.dart';
import 'chat_screen.dart';
import 'common/pdf_share_dialog.dart';
import 'nota_workspace/nota_workspace_pdf_export_controls.dart';
import 'task/task_sap_notes_section.dart';
import '../features/apoios_operacionais/domain/enums/task_apoio_enums.dart';
import '../features/apoios_operacionais/domain/models/task_apoio_solicitacao.dart';
import '../features/apoios_operacionais/presentation/task_apoio_ui_controller.dart';
import '../features/apoios_operacionais/presentation/utils/task_apoio_formatters.dart';
import '../features/apoios_operacionais/presentation/widgets/gantt_integrado_apoios_widget.dart';
import '../features/apoios_operacionais/presentation/widgets/task_apoio_view_section.dart';
import '../features/apoios_operacionais/presentation/widgets/task_apoio_vincular_dialog.dart';
import 'notas_sap_vinculadas_dialog.dart';

class TaskViewDialog extends StatefulWidget {
  final Task task;
  final Function(Task)? onEdit;
  final Function(Task)? onDuplicate;
  final Function(Task)? onUpdated;
  final TaskApoioUiController? apoioController;
  final Future<List<NotaSAP>> Function(String taskId)? notasLoader;
  final Future<List<Ordem>> Function(String taskId)? ordensLoader;
  final Future<List<AT>> Function(String taskId)? atsLoader;
  final Future<List<SI>> Function(String taskId)? sisLoader;
  final Future<GrupoChat?> Function(String taskId)? chatGrupoLoader;
  final Future<bool> Function(String email)? editPermissionChecker;
  final Future<Task?> Function(String taskId)? taskFetcher;
  final Future<Task> Function(Task task)? taskDuplicator;
  final TaskPdfExportService? pdfExportService;
  final PdfShareService? pdfShareService;
  final Future<ExportResult> Function({
    required Uint8List bytes,
    required String filename,
    required String mimeType,
    String? subject,
  })? exportBytesFn;

  const TaskViewDialog({
    super.key,
    required this.task,
    this.onEdit,
    this.onDuplicate,
    this.onUpdated,
    this.apoioController,
    this.notasLoader,
    this.ordensLoader,
    this.atsLoader,
    this.sisLoader,
    this.chatGrupoLoader,
    this.editPermissionChecker,
    this.taskFetcher,
    this.taskDuplicator,
    this.pdfExportService,
    this.pdfShareService,
    this.exportBytesFn,
  });

  /// Gera uma cópia normalizada pronta para criação de tarefa duplicada.
  static Task prepararTarefaDuplicada(Task task) {
    final normalizedSegments = task.ganttSegments.map((segment) {
      return segment.copyWith(
        dataInicio: DateTime(
          segment.dataInicio.year,
          segment.dataInicio.month,
          segment.dataInicio.day,
        ),
        dataFim: DateTime(
          segment.dataFim.year,
          segment.dataFim.month,
          segment.dataFim.day,
        ),
      );
    }).toList();

    final agora = DateTime.now();
    return task.copyWith(
      id: agora.millisecondsSinceEpoch.toString(),
      tarefa: task.tarefa,
      dataCriacao: agora,
      dataAtualizacao: agora,
      ganttSegments: normalizedSegments,
      dataInicio: DateTime(
        task.dataInicio.year,
        task.dataInicio.month,
        task.dataInicio.day,
      ),
      dataFim: DateTime(
        task.dataFim.year,
        task.dataFim.month,
        task.dataFim.day,
      ),
      clearObservacoes: true,
    );
  }

  @override
  State<TaskViewDialog> createState() => _TaskViewDialogState();
}

class _TaskViewDialogState extends State<TaskViewDialog> {
  static final ThemeData _lightThemeRef = TaskFlowTheme.light();

  final NotaSAPService _notaSAPService = NotaSAPService();
  final OrdemService _ordemService = OrdemService();
  final ATService _atService = ATService();
  final SIService _siService = SIService();
  late final TaskApoioUiController _apoioController =
      widget.apoioController ?? TaskApoioUiController();
  final AuthServiceSimples _authService = AuthServiceSimples();
  final TaskService _taskService = TaskService();
  final ExecutorService _executorService = ExecutorService();
  final ChatService _chatService = ChatService();
  final ScrollController _detailsScrollController = ScrollController();
  
  List<NotaSAP> _notasSAP = [];
  List<Ordem> _ordens = [];
  List<AT> _ats = [];
  List<SI> _sis = [];
  List<String> _sapFailedSources = const [];
  int _sapLoadSeq = 0;
  bool _loadingSAP = true;
  bool _canEdit = false;
  bool _openingEdit = false;
  bool _duplicating = false;
  bool _exportandoPdf = false;
  bool _exportacaoZip = false;
  bool _exportacaoCompartilhar = false;
  String? _progressoExportacaoPdf;
  String? _erroExportacaoPdf;
  int _exportSeq = 0;

  GrupoChat? _grupoChat;
  String? _chatLoadError;
  int _chatLoadSeq = 0;
  bool _loadingChat = true;
  bool _creatingChat = false;
  bool _chatVisible = true;
  bool _chatExpanded = false;

  @override
  void initState() {
    super.initState();
    _loadSAPData();
    _checkEditPermission();
    _loadChatGrupo();
  }

  @override
  void didUpdateWidget(covariant TaskViewDialog oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.task.id != widget.task.id) {
      _exportSeq++;
      _exportandoPdf = false;
      _exportacaoZip = false;
      _progressoExportacaoPdf = null;
      _erroExportacaoPdf = null;
      _loadSAPData();
      _loadChatGrupo();
    }
    if (oldWidget.editPermissionChecker != widget.editPermissionChecker) {
      _checkEditPermission();
    }
  }

  @override
  void dispose() {
    _detailsScrollController.dispose();
    super.dispose();
  }

  Future<void> _loadChatGrupo() async {
    final mySeq = ++_chatLoadSeq;
    if ((!_loadingChat || _chatLoadError != null) && mounted) {
      setState(() {
        _loadingChat = true;
        _chatLoadError = null;
      });
    }
    try {
      final loader =
          widget.chatGrupoLoader ?? _chatService.obterGrupoPorTarefaId;
      final grupo = await loader(widget.task.id);
      if (!mounted || mySeq != _chatLoadSeq) return;
      setState(() {
        _grupoChat = grupo;
        _chatLoadError = null;
        _loadingChat = false;
      });
    } catch (_) {
      if (!mounted || mySeq != _chatLoadSeq) return;
      setState(() {
        _chatLoadError = 'Não foi possível carregar o chat da atividade.';
        _loadingChat = false;
      });
    }
  }

  Future<void> _iniciarOuAbrirChat() async {
    if (_creatingChat) return;
    setState(() => _creatingChat = true);
    try {
      GrupoChat? grupo = await _chatService.obterGrupoPorTarefaId(widget.task.id);
      if (grupo == null) {
        final task = widget.task;
        if (task.divisaoId != null && task.segmentoId != null) {
          final divisaoNome = task.divisao.isNotEmpty ? task.divisao : 'Divisão';
          final segmentoNome = task.segmento.isNotEmpty ? task.segmento : 'Segmento';
          final comunidade = await _chatService.criarOuObterComunidade(
            task.regionalId ?? '',
            task.regional,
            task.divisaoId!,
            divisaoNome,
            task.segmentoId!,
            segmentoNome,
          );
          if (comunidade.id != null) {
            grupo = await _chatService.criarOuObterGrupo(
              task.id,
              task.tarefa,
              comunidade.id!,
            );
          }
        } else if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Não é possível criar chat: tarefa precisa ter divisão e segmento configurados.'),
              backgroundColor: Colors.orange,
            ),
          );
        }
      }
      if (mounted) {
        setState(() {
          _grupoChat = grupo;
          _creatingChat = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() => _creatingChat = false);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Erro ao iniciar chat: $e')),
        );
      }
    }
  }

  Future<void> _checkEditPermission() async {
    try {
      final usuario = _authService.currentUser;
      if (usuario != null && usuario.isRoot) {
        if (!mounted) return;
        setState(() {
          _canEdit = true;
        });
        return;
      }

      if (widget.editPermissionChecker != null) {
        final permitido = await widget.editPermissionChecker!(usuario?.email ?? '');
        if (!mounted) return;
        setState(() {
          _canEdit = permitido;
        });
        return;
      }

      if (usuario == null) {
        if (!mounted) return;
        setState(() {
          _canEdit = false;
        });
        return;
      }

      final email = usuario.email;
      if (email.isEmpty) {
        if (!mounted) return;
        setState(() {
          _canEdit = false;
        });
        return;
      }

      final permitido = await _executorService.isCoordenadorOuGerentePorLogin(email);
      if (!mounted) return;
      setState(() {
        _canEdit = permitido;
      });
    } catch (e) {
      print('⚠️ Erro ao verificar permissão de edição: $e');
      if (!mounted) return;
      setState(() {
        _canEdit = false;
      });
    }
  }

  Future<void> _exportarRelatorio({
    required bool zip,
    bool compartilhar = false,
  }) async {
    if (_loadingSAP || _exportandoPdf) return;
    final tarefa = widget.task;
    final pedido = ++_exportSeq;
    bool vigente() => mounted && pedido == _exportSeq && widget.task.id == tarefa.id;

    setState(() {
      _exportandoPdf = true;
      _exportacaoZip = zip;
      _exportacaoCompartilhar = compartilhar;
      _progressoExportacaoPdf = null;
      _erroExportacaoPdf = null;
    });

    try {
      final apoiosResumo = <TaskPdfApoioResumoItem>[];
      if (!_apoioController.isBackendProtegido) {
        try {
          final (sols, _) = await _apoioController
              .carregarDetalhesParaTask(tarefa.id)
              .timeout(const Duration(seconds: 8));
          final tiposPorId = {
            for (final t in _apoioController.tiposAtivos) t.id: t.nome,
          };
          final nomesUnid = _apoioController.nomesUnidades;
          final df = DateFormat('dd/MM/yyyy');
          for (final s in sols.where((item) => item.ativo)) {
            final isSolicitante = s.taskSolicitanteId == tarefa.id;
            final divId =
                isSolicitante ? s.divisaoDestinoId : s.divisaoSolicitanteId;
            final unidNome = nomesUnid[divId] ?? divId;
            final dtIni = s.dataInicioAcordada ?? s.dataInicioSolicitada;
            final dtFim = s.dataFimAcordada ?? s.dataFimSolicitada;
            apoiosResumo.add((
              tipo: tiposPorId[s.tipoApoioId] ?? s.tipoApoioId,
              direcao: isSolicitante ? 'Solicitado para' : 'Prestado para',
              unidade: unidNome,
              criticidade: s.criticidade.label,
              status: s.status.label,
              periodo: '${df.format(dtIni)} a ${df.format(dtFim)}',
            ));
          }
        } catch (_) {}
      }
      if (!vigente()) return;

      final vinculos = TaskPdfVinculos(
        notas: List.unmodifiable(_notasSAP),
        ordens: List.unmodifiable(_ordens),
        ats: List.unmodifiable(_ats),
        sis: List.unmodifiable(_sis),
        apoios: List.unmodifiable(apoiosResumo),
        fontesIndisponiveis: List.unmodifiable(_sapFailedSources),
      );

      final agora = DateTime.now();
      final slug = tarefa.tarefa
          .trim()
          .replaceAll(RegExp(r'[^A-Za-z0-9_-]+'), '_')
          .replaceAll(RegExp(r'^_+|_+$'), '');
      final prefixo = slug.isEmpty
          ? tarefa.id.replaceAll(RegExp(r'[^A-Za-z0-9_-]'), '_')
          : (slug.length > 40 ? slug.substring(0, 40) : slug);
      final baseNome =
          'tarefa_${prefixo}_${DateFormat('yyyyMMdd_HHmm').format(agora)}';
      final gerador = widget.pdfExportService ??
          TaskPdfExportService(
            modoCompartilhamento: compartilhar && !zip,
            onProgresso: (etapa) {
              if (vigente()) {
                setState(() => _progressoExportacaoPdf = etapa);
              }
            },
          );
      final bytes = await gerador.exportar(
        tarefa: tarefa,
        vinculos: vinculos,
        nomePdf: '$baseNome.pdf',
        zip: zip,
      );
      if (!vigente()) return;

      final sharePayload = !zip
          ? PdfSharePayload(
              bytes: bytes,
              filename: '$baseNome.pdf',
              title: tarefa.tarefa,
              subject: 'Relatório PDF - Tarefa: ${tarefa.tarefa}',
              summary: PdfShareService.buildTaskSummary(
                task: tarefa,
                filename: '$baseNome.pdf',
                notasCount: _notasSAP.length,
                ordensCount: _ordens.length,
                atsCount: _ats.length,
                sisCount: _sis.length,
              ),
            )
          : null;

      final shareService = widget.pdfShareService ??
          PdfShareService(exportBytesFn: widget.exportBytesFn);
      if (compartilhar && sharePayload != null) {
        setState(() => _exportandoPdf = false);
        if (!mounted) return;
        await PdfShareDialog.show(
          context,
          payload: sharePayload,
          service: shareService,
        );
        return;
      }

      final resultado =
          await (widget.exportBytesFn ?? FileExportHelper.exportBytes)(
        bytes: bytes,
        filename: '$baseNome.${zip ? 'zip' : 'pdf'}',
        mimeType: zip ? 'application/zip' : 'application/pdf',
        subject: 'Relatório da tarefa ${tarefa.tarefa}',
      );
      if (!vigente()) return;
      if (!resultado.success) {
        setState(() {
          _erroExportacaoPdf = resultado.errorMessage ??
              'Não foi possível exportar o arquivo da tarefa.';
        });
        return;
      }
      setState(() => _exportandoPdf = false);
      if (!mounted) return;
      await FileExportHelper.showExportSuccessDialog(
        context,
        resultado,
        pdfSharePayload: sharePayload,
        pdfShareService: shareService,
      );
    } catch (erro) {
      if (vigente()) {
        debugPrint('Exportação da tarefa: ${erro.runtimeType}');
        setState(() {
          _erroExportacaoPdf =
              'Não foi possível gerar o relatório da tarefa. Tente novamente.';
        });
      }
    } finally {
      if (vigente() && (_exportandoPdf || _progressoExportacaoPdf != null)) {
        setState(() {
          _exportandoPdf = false;
          _progressoExportacaoPdf = null;
        });
      }
    }
  }

  Future<void> _duplicarTarefa() async {
    if (_duplicating || _openingEdit) return;
    if (!_canEdit) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Você não tem permissão para duplicar tarefas'),
            backgroundColor: Colors.orange,
          ),
        );
      }
      return;
    }

    if (widget.onDuplicate != null) {
      _duplicating = true;
      Navigator.of(context).pop();
      widget.onDuplicate!(widget.task);
      return;
    }

    final messenger =
        ScaffoldMessenger.maybeOf(Navigator.of(context, rootNavigator: true).context) ??
        ScaffoldMessenger.maybeOf(context);

    setState(() => _duplicating = true);
    try {
      final fetcher = widget.taskFetcher ?? _taskService.getTaskById;
      final taskAtualizada = await fetcher(widget.task.id);
      final taskBase = taskAtualizada ?? widget.task;
      final duplicatedTask = TaskViewDialog.prepararTarefaDuplicada(taskBase);
      final duplicator = widget.taskDuplicator ?? _taskService.createTask;
      final createdTask = await duplicator(duplicatedTask);

      widget.onUpdated?.call(createdTask);

      if (mounted) {
        Navigator.of(context).pop();
      }
      messenger?.showSnackBar(
        const SnackBar(
          content: Text('Tarefa duplicada com sucesso!'),
          backgroundColor: Colors.green,
        ),
      );
    } catch (e) {
      debugPrint('⚠️ Erro ao duplicar tarefa no modal de detalhes: $e');
      if (mounted) {
        ScaffoldMessenger.maybeOf(context)?.showSnackBar(
          const SnackBar(
            content: Text('Não foi possível duplicar a tarefa. Tente novamente.'),
            backgroundColor: Colors.red,
          ),
        );
      }
    } finally {
      if (mounted) {
        setState(() => _duplicating = false);
      } else {
        _duplicating = false;
      }
    }
  }

  Future<void> _editarTarefa() async {
    if (_openingEdit) return;
    if (!_canEdit) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Você não tem permissão para editar tarefas'),
            backgroundColor: Colors.orange,
          ),
        );
      }
      return;
    }

    try {
      // Se há um callback onEdit, usar ele (permite que o widget pai controle a abertura)
      if (widget.onEdit != null) {
        _openingEdit = true;
        Navigator.of(context).pop();
        widget.onEdit!(widget.task);
        return;
      }

      if (mounted) {
        setState(() => _openingEdit = true);
      }

      // Buscar a tarefa atualizada primeiro
      final fetcher = widget.taskFetcher ?? _taskService.getTaskById;
      final taskAtualizada = await fetcher(widget.task.id);

      if (taskAtualizada == null) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Tarefa não encontrada'),
              backgroundColor: Colors.orange,
            ),
          );
        }
        return;
      }

      if (!mounted) return;
      // Capturar o navegador raiz e o contexto antes de fechar este diálogo
      final nav = Navigator.of(context, rootNavigator: true);
      final parentContext = nav.context;

      // Fechar o diálogo de visualização primeiro
      Navigator.of(context).pop();

      // Aguardar um momento para garantir que a rota foi desempilhada
      await Future.delayed(const Duration(milliseconds: 150));
      if (!parentContext.mounted) return;

      final result = await showDialog<Task>(
        context: parentContext,
        builder: (context) => TaskFormDialog(
          task: taskAtualizada,
          startDate: taskAtualizada.dataInicio,
          endDate: taskAtualizada.dataFim,
        ),
      );

      if (result != null) {
        final updated = await _taskService.updateTask(taskAtualizada.id, result);
        if (updated != null) {
          if (widget.onUpdated != null) {
            widget.onUpdated!(updated);
          }
          if (parentContext.mounted) {
            ScaffoldMessenger.of(parentContext).showSnackBar(
              const SnackBar(
                content: Text('Atividade atualizada com sucesso!'),
                backgroundColor: Colors.green,
              ),
            );
          }
        } else if (parentContext.mounted) {
          ScaffoldMessenger.of(parentContext).showSnackBar(
            const SnackBar(
              content: Text('Não foi possível salvar as alterações da atividade.'),
              backgroundColor: Colors.red,
            ),
          );
        }
      }
    } catch (e) {
      print('⚠️ Erro ao abrir edição de tarefa: $e');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Erro ao abrir edição: $e'),
            backgroundColor: Colors.red,
          ),
        );
      }
    } finally {
      if (mounted && _openingEdit) {
        setState(() => _openingEdit = false);
      }
    }
  }

  Future<(List<T>, bool)> _carregarFonteSAP<T>(
    Future<List<T>> Function() loader,
  ) async {
    try {
      final result = await loader();
      return (result, false);
    } catch (_) {
      return (<T>[], true);
    }
  }

  Future<void> _loadSAPData() async {
    final mySeq = ++_sapLoadSeq;
    if ((!_loadingSAP || _sapFailedSources.isNotEmpty) && mounted) {
      setState(() {
        _loadingSAP = true;
        _sapFailedSources = const [];
      });
    }

    final notasLoader = widget.notasLoader ?? _notaSAPService.getNotasPorTarefa;
    final ordensLoader = widget.ordensLoader ?? _ordemService.getOrdensPorTarefa;
    final atsLoader = widget.atsLoader ?? _atService.getATsPorTarefa;
    final sisLoader = widget.sisLoader ?? _siService.getSIsPorTarefa;

    final notasFuture = _carregarFonteSAP(() => notasLoader(widget.task.id));
    final ordensFuture = _carregarFonteSAP(() => ordensLoader(widget.task.id));
    final atsFuture = _carregarFonteSAP(() => atsLoader(widget.task.id));
    final sisFuture = _carregarFonteSAP(() => sisLoader(widget.task.id));

    final notasRes = await notasFuture;
    final ordensRes = await ordensFuture;
    final atsRes = await atsFuture;
    final sisRes = await sisFuture;

    if (!mounted || mySeq != _sapLoadSeq) return;

    final failed = <String>[
      if (notasRes.$2) 'Notas SAP',
      if (ordensRes.$2) 'Ordens',
      if (atsRes.$2) 'ATs',
      if (sisRes.$2) 'SIs',
    ];

    setState(() {
      _notasSAP = notasRes.$1;
      _ordens = ordensRes.$1;
      _ats = atsRes.$1;
      _sis = sisRes.$1;
      _sapFailedSources = failed;
      _loadingSAP = false;
    });
  }

  bool _isLightTheme(BuildContext context) {
    final theme = Theme.of(context);
    return theme.brightness == Brightness.light &&
        theme.colorScheme.primary == _lightThemeRef.colorScheme.primary &&
        theme.colorScheme.surface == _lightThemeRef.colorScheme.surface &&
        theme.scaffoldBackgroundColor == _lightThemeRef.scaffoldBackgroundColor;
  }

  Widget _buildHeaderBadge(
    BuildContext context, {
    required String visibleLabel,
    required String accessibleLabel,
    required TFStatusSeverity severity,
    required IconData icon,
    required bool isLightTheme,
  }) {
    final Widget badge;
    if (isLightTheme) {
      final colors = context.tfColors;
      final typography = context.tfTypography;
      final bool needsLightContrastOverride =
          severity == TFStatusSeverity.warning ||
              severity == TFStatusSeverity.danger;

      final Color bgColor;
      final Color fgColor;
      final Color borderColor;
      if (needsLightContrastOverride) {
        final bool isWarning = severity == TFStatusSeverity.warning;
        final Color accentColor = isWarning
            ? colors.warning
            : Theme.of(context).colorScheme.error;
        bgColor = Color.alphaBlend(
          accentColor.withValues(alpha: isWarning ? 0.16 : 0.12),
          colors.surface,
        );
        fgColor = Color.alphaBlend(
          colors.textPrimary.withValues(alpha: isWarning ? 0.50 : 0.45),
          accentColor,
        );
        borderColor = Color.alphaBlend(
          accentColor.withValues(alpha: 0.38),
          colors.surface,
        );
      } else {
        final (Color rawBg, Color rawFg, Color rawBorder) = switch (severity) {
          TFStatusSeverity.neutral => (
              colors.surfaceSecondary,
              colors.textSecondary,
              colors.borderDefault,
            ),
          TFStatusSeverity.info => (
              colors.infoBackground,
              colors.info,
              colors.info,
            ),
          TFStatusSeverity.success => (
              colors.successBackground,
              colors.success,
              colors.success,
            ),
          TFStatusSeverity.warning => (
              colors.warningBackground,
              colors.warning,
              colors.warning,
            ),
          TFStatusSeverity.danger => (
              colors.dangerBackground,
              colors.danger,
              colors.danger,
            ),
        };
        bgColor = rawBg;
        fgColor = rawFg;
        borderColor = rawBorder.withValues(alpha: 0.35);
      }

      badge = Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
        decoration: BoxDecoration(
          color: bgColor,
          borderRadius: BorderRadius.circular(context.tfRadius.sm),
          border: Border.all(color: borderColor),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            Icon(icon, size: 13, color: fgColor),
            const SizedBox(width: 4),
            Flexible(
              child: Text(
                visibleLabel,
                softWrap: true,
                style: typography.caption.copyWith(
                  color: fgColor,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ],
        ),
      );
    } else {
      badge = TFStatusBadge(
        label: visibleLabel,
        severity: severity,
        icon: icon,
        compact: true,
      );
    }

    return _wrapLightBadge(
      badge,
      accessibleLabel: accessibleLabel,
      visibleLabel: visibleLabel,
      isLightTheme: isLightTheme,
    );
  }

  Widget _wrapLightBadge(
    Widget badge, {
    required String accessibleLabel,
    required String visibleLabel,
    required bool isLightTheme,
  }) {
    if (!isLightTheme) return badge;
    final accessibleBadge = accessibleLabel != visibleLabel
        ? Semantics(
            label: accessibleLabel,
            excludeSemantics: true,
            child: badge,
          )
        : badge;
    return Tooltip(
      message: accessibleLabel,
      child: accessibleBadge,
    );
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.tfColors;
    final typography = context.tfTypography;
    final isLightTheme = _isLightTheme(context);
    final screenSize = MediaQuery.sizeOf(context);
    final task = widget.task;

    return LayoutBuilder(
      builder: (context, outerConstraints) {
        final outerWidth = outerConstraints.maxWidth.isFinite
            ? outerConstraints.maxWidth
            : screenSize.width;
        final useCompactInset =
            isLightTheme ? outerWidth < 600 : screenSize.width < 600;

        return Dialog(
          backgroundColor: colors.surface,
          surfaceTintColor: Colors.transparent,
          insetPadding: EdgeInsets.symmetric(
            horizontal: useCompactInset ? 8 : 24,
            vertical: useCompactInset ? 12 : 24,
          ),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(context.tfRadius.lg),
            side: BorderSide(color: colors.borderSubtle),
          ),
          child: LayoutBuilder(
            builder: (context, dialogConstraints) {
              final localWidth = dialogConstraints.maxWidth.isFinite
                  ? dialogConstraints.maxWidth
                  : screenSize.width;
              final localHeight = dialogConstraints.maxHeight.isFinite
                  ? dialogConstraints.maxHeight
                  : screenSize.height;
              final isCompact =
                  isLightTheme ? localWidth < 600 : screenSize.width < 600;
              final canShowSideChat = isLightTheme
                  ? (!isCompact && localWidth >= 960)
                  : (!isCompact && screenSize.width >= 960);
              final showSideChat = canShowSideChat && _chatVisible;
              final hasBoundedHeight = showSideChat || _chatExpanded;
              final maxHeaderHeight = math.min(localHeight * 0.42, 340.0);
              final useUnifiedLightScroll =
                  isLightTheme && !canShowSideChat && !_chatExpanded;

              final bodyColumn = Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _buildKpiSummaryStrip(context, task, isCompact),
                  const SizedBox(height: 16),
                  LayoutBuilder(
                    builder: (context, constraints) {
                      final useTwoColumns = constraints.maxWidth >= 680;
                      final col1 = Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          _buildClassificationCard(context, task),
                          const SizedBox(height: 16),
                          _buildLocationsCard(context, task),
                          if (task.observacoes != null &&
                              task.observacoes!.trim().isNotEmpty) ...[
                            const SizedBox(height: 16),
                            _buildObservationsCard(context, task),
                          ],
                        ],
                      );
                      final col2 = Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          _buildTeamAndResourcesCard(context, task),
                          const SizedBox(height: 16),
                          _buildScheduleAndPeriodsCard(context, task),
                          const SizedBox(height: 16),
                          _buildAuditCard(context, task),
                        ],
                      );

                      if (!useTwoColumns) {
                        return Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            col1,
                            const SizedBox(height: 16),
                            col2,
                          ],
                        );
                      }

                      return Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Expanded(child: col1),
                          const SizedBox(width: 16),
                          Expanded(child: col2),
                        ],
                      );
                    },
                  ),
                  const SizedBox(height: 16),
                  _buildSAPSectionWrapper(context),
                  const SizedBox(height: 16),
                  _buildSection(
                    'Apoios Operacionais',
                    [
                      TaskApoioViewSection(
                        task: task,
                        controller: _apoioController,
                        usuarioAtualId: AuthServiceSimples().currentUser?.id ?? '',
                        usuarioAtualNome: AuthServiceSimples().currentUser?.nome,
                        showHeader: false,
                        podeEditar: _canEdit || widget.onEdit != null,
                        onAbrirCriarAtividadeApoio:
                            (_canEdit || widget.onEdit != null)
                                ? _criarAtividadeApoioPeloModal
                                : null,
                        onVincularExistente:
                            (_canEdit || widget.onEdit != null)
                                ? _vincularAtividadeExistentePeloModal
                                : null,
                        onAbrirAtividade: (linked) {
                          showDialog(
                            context: context,
                            builder: (_) => TaskViewDialog(
                              task: linked,
                              onEdit: widget.onEdit,
                              onDuplicate: widget.onDuplicate,
                              onUpdated: widget.onUpdated,
                              apoioController: _apoioController,
                            ),
                          );
                        },
                      ),
                      const SizedBox(height: 8),
                      Align(
                        alignment: Alignment.centerLeft,
                        child: OutlinedButton.icon(
                          onPressed: () => GanttIntegradoDialog.abrir(
                            context,
                            controller: _apoioController,
                            atividadePrincipal: task,
                            usuarioAtualId: AuthServiceSimples().currentUser?.id ?? '',
                            usuarioAtualNome: AuthServiceSimples().currentUser?.nome,
                            onAbrirAtividade: (linked) {
                              showDialog(
                                context: context,
                                builder: (_) => TaskViewDialog(
                                  task: linked,
                                  onEdit: widget.onEdit,
                                  onDuplicate: widget.onDuplicate,
                                  onUpdated: widget.onUpdated,
                                  apoioController: _apoioController,
                                ),
                              );
                            },
                          ),
                          icon: const Icon(Icons.view_timeline_outlined, size: 16),
                          label: const Text('Visualizar Gantt Integrado'),
                        ),
                      ),
                    ],
                    icon: Icons.handshake_outlined,
                  ),
                  const SizedBox(height: 16),
                  _buildSection(
                    'Anexos',
                    [
                      AnexosSection(
                        taskId: task.id,
                        isEditing: true,
                      ),
                    ],
                    icon: Icons.attach_file,
                  ),
                  if (_authService.currentUser?.isRoot == true) ...[
                    const SizedBox(height: 16),
                    _buildSection(
                      'Documentos (PEX, APR, CRC)',
                      [
                        PEXAPRCRCView(task: task),
                      ],
                      icon: Icons.description_outlined,
                    ),
                  ],
                  if (!showSideChat) ...[
                    const SizedBox(height: 16),
                    SizedBox(
                      height: 400,
                      child: _buildChatColumn(context, isExpandedMode: false, isCardMode: true),
                    ),
                  ],
                ],
              );

              final detailsScroll = SingleChildScrollView(
                controller: _detailsScrollController,
                padding: useUnifiedLightScroll
                    ? EdgeInsets.zero
                    : EdgeInsets.all(isCompact ? 12 : 20),
                child: useUnifiedLightScroll
                    ? Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          _buildLightScrollableHeader(
                            context,
                            task,
                            isCompact,
                          ),
                          Padding(
                            padding: EdgeInsets.fromLTRB(
                              isCompact ? 12 : 20,
                              isCompact ? 12 : 20,
                              isCompact ? 16 : 20,
                              isCompact ? 12 : 20,
                            ),
                            child: bodyColumn,
                          ),
                        ],
                      )
                    : bodyColumn,
              );

              final detailsViewport = isLightTheme
                  ? Scrollbar(
                      controller: _detailsScrollController,
                      thumbVisibility: true,
                      child: detailsScroll,
                    )
                  : detailsScroll;

              final double dialogWidth = isCompact
                  ? double.infinity
                  : (isLightTheme
                      ? math.min(localWidth, showSideChat || _chatExpanded ? 1340.0 : 1040.0)
                      : (showSideChat || _chatExpanded ? 1340.0 : 1040.0));
              final double? dialogHeight = hasBoundedHeight
                  ? (isLightTheme
                      ? math.min(localHeight, screenSize.height * 0.90)
                      : screenSize.height * 0.90)
                  : null;
              final BoxConstraints dialogBoxConstraints = isLightTheme
                  ? BoxConstraints(
                      maxHeight: math.min(localHeight, screenSize.height * 0.92),
                      maxWidth: math.min(localWidth, screenSize.width * 0.96),
                    )
                  : BoxConstraints(
                      maxHeight: screenSize.height * 0.92,
                      maxWidth: screenSize.width * 0.96,
                    );

              return Container(
                width: dialogWidth,
                height: dialogHeight,
                constraints: dialogBoxConstraints,
                decoration: BoxDecoration(
                  color: colors.background,
                  borderRadius: BorderRadius.circular(context.tfRadius.lg),
                ),
                child: Column(
                  mainAxisSize: hasBoundedHeight ? MainAxisSize.max : MainAxisSize.min,
                  children: [
                    if (useUnifiedLightScroll)
                      _buildLightUnifiedTopBar(
                        context,
                        isCompact: isCompact,
                      )
                    else
                      _buildHeader(
                        context,
                        task,
                        isCompact,
                        isLightTheme: isLightTheme,
                        canShowSideChat: canShowSideChat,
                        maxHeaderHeight: maxHeaderHeight,
                      ),
                    if (_chatExpanded)
                      Expanded(
                        child: Padding(
                          padding: EdgeInsets.all(isCompact ? 8 : 16),
                          child: _buildChatColumn(context, isExpandedMode: true),
                        ),
                      )
                    else if (showSideChat)
                      Expanded(
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Expanded(child: detailsViewport),
                            Container(width: 1, color: colors.borderDefault),
                            SizedBox(
                              width: 370,
                              child: _buildChatColumn(context, isExpandedMode: false),
                            ),
                          ],
                        ),
                      )
                    else
                      Flexible(child: detailsViewport),
                    _buildFooter(
                      context,
                      colors,
                      typography,
                      isLightTheme: isLightTheme,
                      isCompact: isCompact,
                    ),
                  ],
                ),
              );
            },
          ),
        );
      },
    );
  }

  Widget _buildHeaderBadgesWrap(
    BuildContext context,
    Task task,
    bool isCompact, {
    required bool isLightTheme,
  }) {
    final statusLabel = task.statusNome.isNotEmpty &&
            task.statusNome.toUpperCase() != task.status.toUpperCase()
        ? '${task.status} — ${task.statusNome}'
        : task.status;
    final statusVisibleLabel = isCompact ? task.status : statusLabel;
    final prioridadeTexto = task.prioridade?.trim() ?? '';
    final prioridadeLabel = 'Prioridade: $prioridadeTexto';

    return Wrap(
      spacing: 8,
      runSpacing: 6,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        _buildHeaderBadge(
          context,
          visibleLabel: statusVisibleLabel,
          accessibleLabel: statusLabel,
          severity: _statusSeverity(task.status),
          icon: Icons.flag_outlined,
          isLightTheme: isLightTheme,
        ),
        if (task.tipo.isNotEmpty)
          _buildHeaderBadge(
            context,
            visibleLabel: task.tipo,
            accessibleLabel: task.tipo,
            severity: TFStatusSeverity.info,
            icon: Icons.category_outlined,
            isLightTheme: isLightTheme,
          ),
        if (prioridadeTexto.isNotEmpty)
          _buildHeaderBadge(
            context,
            visibleLabel: prioridadeLabel,
            accessibleLabel: prioridadeLabel,
            severity: _prioridadeSeverity(prioridadeTexto),
            icon: Icons.priority_high,
            isLightTheme: isLightTheme,
          ),
        if (task.hasConflict)
          _buildHeaderBadge(
            context,
            visibleLabel: 'Conflito de Agenda',
            accessibleLabel: 'Conflito de Agenda',
            severity: TFStatusSeverity.danger,
            icon: Icons.warning_amber_rounded,
            isLightTheme: isLightTheme,
          ),
        if (task.parentId != null && task.parentId!.isNotEmpty)
          _buildHeaderBadge(
            context,
            visibleLabel: 'Subtarefa',
            accessibleLabel: 'Subtarefa',
            severity: TFStatusSeverity.neutral,
            icon: Icons.subdirectory_arrow_right,
            isLightTheme: isLightTheme,
          ),
      ],
    );
  }

  Widget _buildHeaderTitle(
    BuildContext context,
    Task task,
    bool isCompact,
  ) {
    final colors = context.tfColors;
    final typography = context.tfTypography;
    return Semantics(
      header: true,
      child: SelectableText(
        task.tarefa,
        style: typography.sectionTitle.copyWith(
          color: colors.textPrimary,
          fontSize: isCompact ? 16 : 19,
          height: 1.25,
        ),
      ),
    );
  }

  Widget? _buildHeaderOrdem(
    BuildContext context,
    Task task, {
    required bool isLightTheme,
  }) {
    final colors = context.tfColors;
    final typography = context.tfTypography;
    final ordemTexto = task.ordem?.trim() ?? '';
    if (ordemTexto.isEmpty) return null;

    return isLightTheme
        ? Semantics(
            button: true,
            hint: 'Copiar ordem',
            child: InkWell(
              onTap: () => _copiarParaAreaTransferencia(ordemTexto, 'Ordem copiada!'),
              borderRadius: BorderRadius.circular(context.tfRadius.sm),
              focusColor: colors.primary.withValues(alpha: 0.12),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 4),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    Icon(Icons.receipt_long_outlined, size: 14, color: colors.textMuted),
                    const SizedBox(width: 4),
                    Flexible(
                      child: Text(
                        'Ordem: $ordemTexto',
                        style: typography.caption.copyWith(
                          color: colors.textSecondary,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                    const SizedBox(width: 4),
                    Icon(Icons.copy, size: 13, color: colors.primary),
                  ],
                ),
              ),
            ),
          )
        : InkWell(
            onTap: () => _copiarParaAreaTransferencia(ordemTexto, 'Ordem copiada!'),
            borderRadius: BorderRadius.circular(context.tfRadius.sm),
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 2),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(Icons.receipt_long_outlined, size: 14, color: colors.textMuted),
                  const SizedBox(width: 4),
                  Text(
                    'Ordem: $ordemTexto',
                    style: typography.caption.copyWith(
                      color: colors.textSecondary,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(width: 4),
                  Icon(Icons.copy, size: 13, color: colors.primary),
                ],
              ),
            ),
          );
  }

  Widget _buildLightUnifiedTopBar(
    BuildContext context, {
    required bool isCompact,
  }) {
    final colors = context.tfColors;
    final typography = context.tfTypography;
    final closeButton = IconButton(
      icon: Icon(Icons.close, color: colors.textSecondary),
      onPressed: () => Navigator.of(context).pop(),
      tooltip: 'Fechar',
    );

    return Container(
      padding: EdgeInsets.fromLTRB(
        isCompact ? 12 : 20,
        isCompact ? 4 : 8,
        isCompact ? 4 : 12,
        isCompact ? 4 : 8,
      ),
      decoration: BoxDecoration(
        color: colors.surface,
        borderRadius: BorderRadius.only(
          topLeft: Radius.circular(context.tfRadius.lg),
          topRight: Radius.circular(context.tfRadius.lg),
        ),
        border: Border(
          bottom: BorderSide(color: colors.borderDefault, width: 1),
        ),
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(6),
            decoration: BoxDecoration(
              color: colors.primary.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(context.tfRadius.sm),
              border: Border.all(
                color: colors.primary.withValues(alpha: 0.25),
              ),
            ),
            child: Icon(
              Icons.assignment_outlined,
              color: colors.primary,
              size: isCompact ? 16 : 18,
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Semantics(
              header: true,
              child: Text(
                'Detalhes da Atividade',
                style: (isCompact ? typography.labelMedium : typography.cardTitle)
                    .copyWith(
                  color: colors.textPrimary,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ),
          const SizedBox(width: 4),
          closeButton,
        ],
      ),
    );
  }

  Widget _buildLightScrollableHeader(
    BuildContext context,
    Task task,
    bool isCompact,
  ) {
    final colors = context.tfColors;
    final badgesWrap = _buildHeaderBadgesWrap(
      context,
      task,
      isCompact,
      isLightTheme: true,
    );
    final titleWidget = _buildHeaderTitle(context, task, isCompact);
    final ordemWidget = _buildHeaderOrdem(context, task, isLightTheme: true);

    return Container(
      width: double.infinity,
      padding: EdgeInsets.fromLTRB(
        isCompact ? 12 : 20,
        isCompact ? 10 : 16,
        isCompact ? 16 : 20,
        isCompact ? 10 : 16,
      ),
      decoration: BoxDecoration(
        color: colors.surface,
        border: Border(
          bottom: BorderSide(color: colors.borderDefault, width: 1),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          badgesWrap,
          const SizedBox(height: 10),
          titleWidget,
          if (ordemWidget != null) ...[
            const SizedBox(height: 8),
            ordemWidget,
          ],
        ],
      ),
    );
  }

  Widget _buildHeader(
    BuildContext context,
    Task task,
    bool isCompact, {
    required bool isLightTheme,
    bool canShowSideChat = false,
    double maxHeaderHeight = 340.0,
  }) {
    final colors = context.tfColors;
    final badgesWrap = _buildHeaderBadgesWrap(
      context,
      task,
      isCompact,
      isLightTheme: isLightTheme,
    );
    final titleWidget = _buildHeaderTitle(context, task, isCompact);
    final ordemWidget = _buildHeaderOrdem(
      context,
      task,
      isLightTheme: isLightTheme,
    );

    final closeButton = IconButton(
      icon: Icon(Icons.close, color: colors.textSecondary),
      onPressed: () => Navigator.of(context).pop(),
      tooltip: 'Fechar',
    );

    final standardContentColumn = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        badgesWrap,
        const SizedBox(height: 10),
        titleWidget,
        if (ordemWidget != null) ...[
          const SizedBox(height: 6),
          ordemWidget,
        ],
      ],
    );

    return Container(
      padding: (isLightTheme && isCompact)
          ? const EdgeInsets.fromLTRB(12, 12, 8, 12)
          : EdgeInsets.all(isCompact ? 16 : 20),
      decoration: BoxDecoration(
        color: colors.surface,
        borderRadius: BorderRadius.only(
          topLeft: Radius.circular(context.tfRadius.lg),
          topRight: Radius.circular(context.tfRadius.lg),
        ),
        border: Border(
          bottom: BorderSide(color: colors.borderDefault, width: 1),
        ),
      ),
      child: (isLightTheme && isCompact)
          ? ConstrainedBox(
              constraints: BoxConstraints(maxHeight: maxHeaderHeight),
              child: SingleChildScrollView(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Padding(
                      padding: const EdgeInsets.only(right: 4),
                      child: badgesWrap,
                    ),
                    const SizedBox(height: 8),
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(child: titleWidget),
                        const SizedBox(width: 4),
                        closeButton,
                      ],
                    ),
                    if (ordemWidget != null) ...[
                      const SizedBox(height: 6),
                      Padding(
                        padding: const EdgeInsets.only(right: 4),
                        child: ordemWidget,
                      ),
                    ],
                  ],
                ),
              ),
            )
          : Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (!isCompact) ...[
                  Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: colors.primary.withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(context.tfRadius.md),
                      border: Border.all(
                        color: colors.primary.withValues(alpha: 0.25),
                      ),
                    ),
                    child: Icon(Icons.assignment_outlined, color: colors.primary, size: 24),
                  ),
                  const SizedBox(width: 14),
                ],
                Expanded(
                  child: isLightTheme
                      ? ConstrainedBox(
                          constraints: BoxConstraints(maxHeight: maxHeaderHeight),
                          child: SingleChildScrollView(
                            child: standardContentColumn,
                          ),
                        )
                      : standardContentColumn,
                ),
                const SizedBox(width: 8),
                if (canShowSideChat && !_chatExpanded)
                  IconButton(
                    icon: Icon(
                      _chatVisible ? Icons.chat : Icons.chat_bubble_outline,
                      color: _chatVisible ? colors.primary : colors.textSecondary,
                    ),
                    tooltip: _chatVisible ? 'Ocultar coluna do Chat' : 'Mostrar coluna do Chat',
                    onPressed: () {
                      setState(() {
                        _chatVisible = !_chatVisible;
                      });
                    },
                  ),
                closeButton,
              ],
            ),
    );
  }

  Widget _buildChatColumn(
    BuildContext context, {
    required bool isExpandedMode,
    bool isCardMode = false,
  }) {
    final colors = context.tfColors;
    final typography = context.tfTypography;

    return Container(
      decoration: BoxDecoration(
        color: colors.surface,
        borderRadius: (isExpandedMode || isCardMode)
            ? BorderRadius.circular(context.tfRadius.lg)
            : null,
        border: (isExpandedMode || isCardMode)
            ? Border.all(color: colors.borderSubtle)
            : null,
      ),
      child: Column(
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            decoration: BoxDecoration(
              color: colors.surfaceSecondary,
              borderRadius: (isExpandedMode || isCardMode)
                  ? BorderRadius.only(
                      topLeft: Radius.circular(context.tfRadius.lg),
                      topRight: Radius.circular(context.tfRadius.lg),
                    )
                  : null,
              border: Border(
                bottom: BorderSide(color: colors.borderSubtle),
              ),
            ),
            child: Row(
              children: [
                Icon(Icons.forum_outlined, size: 18, color: colors.primary),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'Chat da Atividade',
                    style: typography.cardTitle.copyWith(
                      color: colors.textPrimary,
                      fontWeight: FontWeight.w700,
                    ),
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                IconButton(
                  icon: Icon(
                    isExpandedMode ? Icons.close_fullscreen : Icons.open_in_full,
                    size: 18,
                    color: colors.primary,
                  ),
                  padding: EdgeInsets.zero,
                  constraints: const BoxConstraints(minWidth: 32, minHeight: 32),
                  tooltip: isExpandedMode ? 'Recolher Chat' : 'Expandir Chat',
                  onPressed: () {
                    setState(() {
                      _chatExpanded = !isExpandedMode;
                      if (!_chatExpanded) {
                        _chatVisible = true;
                      }
                    });
                  },
                ),
                if (!isExpandedMode && !isCardMode)
                  IconButton(
                    icon: Icon(Icons.chevron_right, size: 20, color: colors.textSecondary),
                    padding: EdgeInsets.zero,
                    constraints: const BoxConstraints(minWidth: 32, minHeight: 32),
                    tooltip: 'Recolher coluna do Chat',
                    onPressed: () {
                      setState(() {
                        _chatVisible = false;
                      });
                    },
                  ),
              ],
            ),
          ),
          Expanded(
            child: _loadingChat
                ? Center(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        CircularProgressIndicator(strokeWidth: 2, color: colors.primary),
                        const SizedBox(height: 10),
                        Text(
                          'Carregando chat...',
                          style: typography.bodySmall.copyWith(color: colors.textSecondary),
                        ),
                      ],
                    ),
                  )
                : (_grupoChat != null && _grupoChat!.id != null)
                    ? ClipRRect(
                        borderRadius: (isExpandedMode || isCardMode)
                            ? BorderRadius.only(
                                bottomLeft: Radius.circular(context.tfRadius.lg),
                                bottomRight: Radius.circular(context.tfRadius.lg),
                              )
                            : BorderRadius.zero,
                        child: ChatScreen(
                          grupoId: _grupoChat!.id!,
                          isEmbedded: true,
                          onBack: () {
                            if (mounted && _chatExpanded) {
                              setState(() => _chatExpanded = false);
                            }
                          },
                        ),
                      )
                    : (_chatLoadError != null)
                        ? Center(
                            child: SingleChildScrollView(
                              padding: const EdgeInsets.all(20),
                              child: _buildChatErrorContent(colors, typography),
                            ),
                          )
                        : Center(
                            child: SingleChildScrollView(
                              padding: const EdgeInsets.all(20),
                              child: _buildEmptyChatContent(colors, typography),
                            ),
                          ),
          ),
        ],
      ),
    );
  }

  Widget _buildChatErrorContent(
    TFSemanticColors colors,
    TFTypography typography,
  ) {
    return Semantics(
      liveRegion: true,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            Icons.error_outline,
            size: 36,
            color: colors.danger,
          ),
          const SizedBox(height: 10),
          Text(
            _chatLoadError ?? 'Não foi possível carregar o chat da atividade.',
            textAlign: TextAlign.center,
            style: typography.bodyMedium.copyWith(
              color: colors.textPrimary,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            'Verifique a conexão e tente novamente.',
            textAlign: TextAlign.center,
            style: typography.caption.copyWith(color: colors.textSecondary),
          ),
          const SizedBox(height: 14),
          TFButton(
            label: 'Tentar novamente',
            leadingIcon: Icons.refresh,
            variant: TFButtonVariant.secondary,
            size: TFButtonSize.small,
            onPressed: _loadChatGrupo,
          ),
        ],
      ),
    );
  }

  Widget _buildEmptyChatContent(
    TFSemanticColors colors,
    TFTypography typography,
  ) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(
          Icons.chat_bubble_outline,
          size: 36,
          color: colors.textMuted,
        ),
        const SizedBox(height: 10),
        Text(
          'Nenhum chat iniciado para esta atividade.',
          textAlign: TextAlign.center,
          style: typography.bodyMedium.copyWith(
            color: colors.textSecondary,
            fontWeight: FontWeight.w600,
          ),
        ),
        const SizedBox(height: 6),
        Text(
          'Inicie uma conversa vinculada a esta tarefa para alinhar execução e evidências com a equipe.',
          textAlign: TextAlign.center,
          style: typography.caption.copyWith(color: colors.textMuted),
        ),
        const SizedBox(height: 14),
        TFButton(
          label: 'Iniciar Chat',
          leadingIcon: Icons.add_comment_outlined,
          variant: TFButtonVariant.primary,
          size: TFButtonSize.small,
          loading: _creatingChat,
          onPressed: _iniciarOuAbrirChat,
        ),
      ],
    );
  }

  Widget _buildKpiSummaryStrip(BuildContext context, Task task, bool isMobile) {
    final colors = context.tfColors;
    final duracaoDias = task.dataFim.difference(task.dataInicio).inDays + 1;
    final duracaoLabel = duracaoDias <= 1 ? '1 dia' : '$duracaoDias dias';

    final totalSap = _notasSAP.length + _ordens.length + _ats.length + _sis.length;
    final String sapTexto;
    if (_loadingSAP) {
      sapTexto = 'Carregando...';
    } else if (_sapFailedSources.isNotEmpty && totalSap == 0) {
      sapTexto = 'Erro ao carregar';
    } else if (_sapFailedSources.isNotEmpty && totalSap > 0) {
      sapTexto =
          '${_notasSAP.length} Nota(s) · ${_ordens.length} Ord. · ${_ats.length} AT · ${_sis.length} SI (parcial)';
    } else if (totalSap == 0) {
      sapTexto = task.precisaSi ? 'Sem itens · Requer SI' : 'Nenhum vínculo';
    } else {
      sapTexto =
          '${_notasSAP.length} Nota(s) · ${_ordens.length} Ord. · ${_ats.length} AT · ${_sis.length} SI';
    }

    final cards = [
      _buildKpiTile(
        context,
        icon: Icons.date_range_outlined,
        accent: colors.primary,
        title: 'Período ($duracaoLabel)',
        value: '${_formatDate(task.dataInicio)} - ${_formatDate(task.dataFim)}',
      ),
      _buildKpiTile(
        context,
        icon: Icons.groups_outlined,
        accent: colors.success,
        title: 'Recursos Alocados',
        value: '${task.executores.length} Exec. · ${task.equipes.length} Eq. · ${task.locais.length} Loc.',
      ),
      _buildKpiTile(
        context,
        icon: Icons.link_outlined,
        accent: colors.warning,
        title: 'Integração SAP / SI',
        value: sapTexto,
      ),
    ];

    return LayoutBuilder(
      builder: (context, constraints) {
        if (constraints.maxWidth < 680) {
          return Column(
            children: cards
                .map((c) => Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: c,
                    ))
                .toList(),
          );
        }
        return Row(
          children: [
            for (int i = 0; i < cards.length; i++) ...[
              Expanded(child: cards[i]),
              if (i < cards.length - 1) const SizedBox(width: 10),
            ],
          ],
        );
      },
    );
  }

  Widget _buildKpiTile(
    BuildContext context, {
    required IconData icon,
    required Color accent,
    required String title,
    required String value,
    double? progress,
  }) {
    final colors = context.tfColors;
    final typography = context.tfTypography;
    final isLightTheme = _isLightTheme(context);
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: colors.surface,
        borderRadius: BorderRadius.circular(context.tfRadius.md),
        border: Border.all(color: colors.borderSubtle),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, size: 15, color: accent),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  title,
                  style: typography.caption.copyWith(
                    color: isLightTheme ? colors.textSecondary : colors.textMuted,
                    fontWeight: FontWeight.w600,
                  ),
                  maxLines: isLightTheme ? null : null,
                  overflow:
                      isLightTheme ? TextOverflow.visible : TextOverflow.ellipsis,
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            value,
            style: typography.bodyMedium.copyWith(
              color: colors.textPrimary,
              fontWeight: FontWeight.w700,
              fontSize: 13,
            ),
            maxLines: isLightTheme ? null : 1,
            overflow: isLightTheme ? TextOverflow.visible : TextOverflow.ellipsis,
          ),
          if (progress != null) ...[
            const SizedBox(height: 6),
            ClipRRect(
              borderRadius: BorderRadius.circular(4),
              child: LinearProgressIndicator(
                value: progress,
                minHeight: 5,
                backgroundColor: colors.surfaceSecondary,
                valueColor: AlwaysStoppedAnimation<Color>(accent),
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildClassificationCard(BuildContext context, Task task) {
    final statusDisplay = task.statusNome.isNotEmpty &&
            task.statusNome.toUpperCase() != task.status.toUpperCase()
        ? '${task.status} (${task.statusNome})'
        : task.status;

    return _buildSection(
      'Classificação e Escopo',
      [
        _buildDetailRow('Status', statusDisplay),
        _buildDetailRow('Tipo', task.tipo.isNotEmpty ? task.tipo : '-'),
        _buildDetailRow(
          'Ordem',
          task.ordem != null && task.ordem!.trim().isNotEmpty ? task.ordem!.trim() : '-',
          copyValue: task.ordem != null && task.ordem!.trim().isNotEmpty ? task.ordem!.trim() : null,
          copyMessage: 'Ordem copiada!',
        ),
        _buildDetailRow(
          'SI',
          task.si.trim().isNotEmpty ? task.si.trim() : '-',
          copyValue: task.si.trim().isNotEmpty ? task.si.trim() : null,
          copyMessage: 'SI copiada!',
        ),
        _buildDetailRow('Requer SI', task.precisaSi ? 'Sim' : 'Não'),
        _buildDetailRow('Prioridade', task.prioridade?.trim().isNotEmpty == true ? task.prioridade!.trim() : '-'),
        _buildDetailRow('Regional', task.regional.isNotEmpty ? task.regional : '-'),
        _buildDetailRow('Divisão', task.divisao.isNotEmpty ? task.divisao : '-'),
        _buildDetailRow('Segmento', task.segmento.isNotEmpty ? task.segmento : '-'),
        if (task.parentId != null && task.parentId!.isNotEmpty)
          _buildDetailRow(
            'Tarefa Pai (ID)',
            task.parentId!,
            copyValue: task.parentId!,
            copyMessage: 'ID da tarefa pai copiado!',
          ),
      ],
      icon: Icons.info_outline,
    );
  }

  Widget _buildLocationsCard(BuildContext context, Task task) {
    final colors = context.tfColors;
    final typography = context.tfTypography;
    return _buildSection(
      'Localização (${task.locais.length})',
      [
        if (task.locais.isEmpty)
          Text(
            'Nenhum local associado.',
            style: typography.bodyMedium.copyWith(color: colors.textMuted),
          )
        else
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: task.locais
                .map((loc) => _buildChipItem(context, loc, Icons.place_outlined, colors.primary))
                .toList(),
          ),
      ],
      icon: Icons.location_on_outlined,
    );
  }

  Widget _buildTeamAndResourcesCard(BuildContext context, Task task) {
    final colors = context.tfColors;
    final typography = context.tfTypography;

    final papelPorExecutor = <String, String>{};
    if (task.equipeExecutores != null) {
      for (final info in task.equipeExecutores!) {
        if (info.executorNome.isNotEmpty && info.papel.isNotEmpty) {
          papelPorExecutor[info.executorNome.toLowerCase().trim()] = info.papel;
        }
      }
    }

    return _buildSection(
      'Equipe e Recursos',
      [
        _buildDetailRow(
          'Coordenador',
          task.coordenador.trim().isNotEmpty ? task.coordenador.trim() : '-',
        ),
        const SizedBox(height: 6),
        Text(
          'Equipes (${task.equipes.length})',
          style: typography.bodySmall.copyWith(
            fontWeight: FontWeight.w600,
            color: colors.textSecondary,
          ),
        ),
        const SizedBox(height: 6),
        if (task.equipes.isEmpty)
          Text(
            'Nenhuma equipe informada.',
            style: typography.bodySmall.copyWith(color: colors.textMuted),
          )
        else
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: task.equipes
                .map((eq) => _buildChipItem(context, eq, Icons.diversity_3_outlined, colors.info))
                .toList(),
          ),
        const SizedBox(height: 12),
        Text(
          'Executores (${task.executores.length})',
          style: typography.bodySmall.copyWith(
            fontWeight: FontWeight.w600,
            color: colors.textSecondary,
          ),
        ),
        const SizedBox(height: 6),
        if (task.executores.isEmpty)
          Text(
            task.executor.trim().isNotEmpty ? task.executor.trim() : 'Nenhum executor alocado.',
            style: typography.bodySmall.copyWith(color: colors.textMuted),
          )
        else
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: task.executores.map((ex) {
              final papel = papelPorExecutor[ex.toLowerCase().trim()];
              final label = papel != null ? '$ex ($papel)' : ex;
              return _buildChipItem(context, label, Icons.person_outline, colors.success);
            }).toList(),
          ),
        const SizedBox(height: 10),
        _buildDetailRow(
          'Frota',
          task.frota.trim().isNotEmpty ? task.frota.trim() : '-',
        ),
      ],
      icon: Icons.people_outline,
    );
  }

  Widget _buildScheduleAndPeriodsCard(BuildContext context, Task task) {
    final colors = context.tfColors;
    final typography = context.tfTypography;
    final duracao = task.dataFim.difference(task.dataInicio).inDays + 1;

    return _buildSection(
      'Cronograma e Períodos',
      [
        _buildDetailRow('Data Início', _formatDate(task.dataInicio)),
        _buildDetailRow('Data Fim', _formatDate(task.dataFim)),
        _buildDetailRow('Duração', duracao <= 1 ? '1 dia' : '$duracao dias'),
        if (task.ganttSegments.isNotEmpty) ...[
          Divider(color: colors.borderSubtle, height: 20),
          Text(
            'Segmentos do Cronograma (${task.ganttSegments.length})',
            style: typography.bodySmall.copyWith(
              fontWeight: FontWeight.w700,
              color: colors.textPrimary,
            ),
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 6,
            children: task.ganttSegments
                .map((seg) => _buildSegmentTile(context, seg))
                .toList(),
          ),
          const SizedBox(height: 12),
          _buildSegmentsCalendar(context, task),
        ],
        if (task.executorPeriods.isNotEmpty) ...[
          Divider(color: colors.borderSubtle, height: 20),
          Text(
            'Períodos por Executor (${task.executorPeriods.length})',
            style: typography.bodySmall.copyWith(
              fontWeight: FontWeight.w700,
              color: colors.textPrimary,
            ),
          ),
          const SizedBox(height: 8),
          ...task.executorPeriods.map((ep) => _buildResourcePeriodItem(
                context,
                title: ep.executorNome,
                icon: Icons.person_outline,
                segments: ep.periods,
              )),
        ],
        if (task.frotaPeriods.isNotEmpty) ...[
          Divider(color: colors.borderSubtle, height: 20),
          Text(
            'Períodos por Frota (${task.frotaPeriods.length})',
            style: typography.bodySmall.copyWith(
              fontWeight: FontWeight.w700,
              color: colors.textPrimary,
            ),
          ),
          const SizedBox(height: 8),
          ...task.frotaPeriods.map((fp) => _buildResourcePeriodItem(
                context,
                title: fp.frotaNome,
                icon: Icons.directions_car_outlined,
                segments: fp.periods,
              )),
        ],
      ],
      icon: Icons.calendar_today_outlined,
    );
  }

  Color _periodColor(BuildContext context, String tipoPeriodo) {
    final colors = context.tfColors;
    switch (tipoPeriodo.toUpperCase().trim()) {
      case 'EXECUCAO':
        return colors.success;
      case 'PLANEJAMENTO':
        return colors.warning;
      case 'DESLOCAMENTO':
        return colors.primary;
      default:
        return colors.textSecondary;
    }
  }

  String _periodLabel(String tipoPeriodo) {
    switch (tipoPeriodo.toUpperCase().trim()) {
      case 'EXECUCAO':
        return 'Execução';
      case 'PLANEJAMENTO':
        return 'Planejamento';
      case 'DESLOCAMENTO':
        return 'Deslocamento';
      default:
        return tipoPeriodo.isNotEmpty ? tipoPeriodo : 'Período';
    }
  }

  Widget _buildSegmentTile(BuildContext context, GanttSegment seg) {
    final colors = context.tfColors;
    final typography = context.tfTypography;
    final badgeColor = _periodColor(context, seg.tipoPeriodo);
    final periodoLabel = _periodLabel(seg.tipoPeriodo);
    final isSameDay = seg.dataInicio.year == seg.dataFim.year &&
        seg.dataInicio.month == seg.dataFim.month &&
        seg.dataInicio.day == seg.dataFim.day;
    final dateText = isSameDay
        ? _formatDateShort(seg.dataInicio)
        : '${_formatDateShort(seg.dataInicio)} - ${_formatDateShort(seg.dataFim)}';

    final isDark = Theme.of(context).brightness == Brightness.dark;
    final labelTextColor =
        (!isDark && seg.tipoPeriodo.toUpperCase().trim() == 'PLANEJAMENTO')
            ? const Color(0xFF92400E)
            : badgeColor;

    final isLightTheme = _isLightTheme(context);
    final segmentDot = Container(
      width: 8,
      height: 8,
      decoration: BoxDecoration(
        color: badgeColor,
        shape: BoxShape.circle,
      ),
    );
    final periodoText = Text(
      periodoLabel,
      style: typography.caption.copyWith(
        color: labelTextColor,
        fontWeight: FontWeight.w700,
      ),
    );
    final dateWidget = Text(
      dateText,
      style: typography.caption.copyWith(
        color: colors.textPrimary,
        fontWeight: FontWeight.w600,
      ),
    );

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: badgeColor.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(context.tfRadius.sm),
        border: Border.all(color: badgeColor.withValues(alpha: 0.35)),
      ),
      child: isLightTheme
          ? Wrap(
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: 6,
              runSpacing: 2,
              children: [
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    segmentDot,
                    const SizedBox(width: 6),
                    Flexible(child: periodoText),
                  ],
                ),
                dateWidget,
              ],
            )
          : Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                segmentDot,
                const SizedBox(width: 6),
                periodoText,
                const SizedBox(width: 6),
                dateWidget,
              ],
            ),
    );
  }

  Widget _buildSegmentsCalendar(BuildContext context, Task task) {
    final colors = context.tfColors;

    // Coletar todos os meses distintos cobertos pelos segmentos (máx. 3 meses para manter compacto)
    final monthsSet = <DateTime>{};
    for (final seg in task.ganttSegments) {
      var current = DateTime(seg.dataInicio.year, seg.dataInicio.month);
      final end = DateTime(seg.dataFim.year, seg.dataFim.month);
      while (!current.isAfter(end) && monthsSet.length < 3) {
        monthsSet.add(current);
        current = DateTime(current.year, current.month + 1);
      }
    }
    if (monthsSet.isEmpty) return const SizedBox.shrink();

    final months = monthsSet.toList()..sort();
    final tiposPresentes = task.ganttSegments
        .map((s) => s.tipoPeriodo.toUpperCase().trim())
        .toSet();

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: colors.surfaceSecondary,
        borderRadius: BorderRadius.circular(context.tfRadius.md),
        border: Border.all(color: colors.borderSubtle),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(
            spacing: 12,
            runSpacing: 6,
            children: [
              if (tiposPresentes.contains('EXECUCAO'))
                _buildCalendarLegendItem(context, 'Execução', colors.success),
              if (tiposPresentes.contains('PLANEJAMENTO'))
                _buildCalendarLegendItem(context, 'Planejamento', colors.warning),
              if (tiposPresentes.contains('DESLOCAMENTO'))
                _buildCalendarLegendItem(context, 'Deslocamento', colors.primary),
            ],
          ),
          const SizedBox(height: 10),
          ...months.map((m) => Padding(
                padding: EdgeInsets.only(bottom: m == months.last ? 0 : 12),
                child: _buildMonthCalendarGrid(context, m, task.ganttSegments),
              )),
        ],
      ),
    );
  }

  Widget _buildCalendarLegendItem(BuildContext context, String label, Color color) {
    final colors = context.tfColors;
    final typography = context.tfTypography;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 10,
          height: 10,
          decoration: BoxDecoration(
            color: color,
            borderRadius: BorderRadius.circular(3),
          ),
        ),
        const SizedBox(width: 5),
        Text(
          label,
          style: typography.caption.copyWith(
            color: colors.textSecondary,
            fontWeight: FontWeight.w600,
          ),
        ),
      ],
    );
  }

  Widget _buildMonthCalendarGrid(
    BuildContext context,
    DateTime monthStart,
    List<GanttSegment> segments,
  ) {
    final colors = context.tfColors;
    final typography = context.tfTypography;
    const monthNames = [
      'Janeiro',
      'Fevereiro',
      'Março',
      'Abril',
      'Maio',
      'Junho',
      'Julho',
      'Agosto',
      'Setembro',
      'Outubro',
      'Novembro',
      'Dezembro',
    ];
    const weekDays = ['D', 'S', 'T', 'Q', 'Q', 'S', 'S'];

    final daysInMonth = DateTime(monthStart.year, monthStart.month + 1, 0).day;
    // weekday: 1=Seg .. 7=Dom -> queremos 0=Dom .. 6=Sab
    final firstWeekdayOffset = monthStart.weekday % 7;
    final totalCells = firstWeekdayOffset + daysInMonth;
    final numRows = (totalCells / 7).ceil();

    String? tipoNoDia(DateTime day) {
      // Prioridade visual: DESLOCAMENTO (ida/volta) -> EXECUCAO -> PLANEJAMENTO
      for (final seg in segments) {
        final per = seg.tipoPeriodo.toUpperCase().trim();
        final s = DateTime(seg.dataInicio.year, seg.dataInicio.month, seg.dataInicio.day);
        final e = DateTime(seg.dataFim.year, seg.dataFim.month, seg.dataFim.day);
        if (per == 'DESLOCAMENTO') {
          if (day.isAtSameMomentAs(s) || day.isAtSameMomentAs(e)) {
            return 'DESLOCAMENTO';
          }
        }
      }
      for (final seg in segments) {
        final per = seg.tipoPeriodo.toUpperCase().trim();
        if (per == 'DESLOCAMENTO') continue;
        final s = DateTime(seg.dataInicio.year, seg.dataInicio.month, seg.dataInicio.day);
        final e = DateTime(seg.dataFim.year, seg.dataFim.month, seg.dataFim.day);
        if (!day.isBefore(s) && !day.isAfter(e)) {
          return per.isNotEmpty ? per : 'EXECUCAO';
        }
      }
      return null;
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          '${monthNames[monthStart.month - 1]} / ${monthStart.year}',
          style: typography.caption.copyWith(
            color: colors.textPrimary,
            fontWeight: FontWeight.w700,
          ),
        ),
        const SizedBox(height: 6),
        Row(
          children: weekDays
              .map(
                (w) => Expanded(
                  child: Center(
                    child: Text(
                      w,
                      style: typography.caption.copyWith(
                        color: colors.textMuted,
                        fontWeight: FontWeight.w700,
                        fontSize: 10,
                      ),
                    ),
                  ),
                ),
              )
              .toList(),
        ),
        const SizedBox(height: 4),
        for (int row = 0; row < numRows; row++)
          Padding(
            padding: const EdgeInsets.only(bottom: 3),
            child: Row(
              children: [
                for (int col = 0; col < 7; col++)
                  Expanded(
                    child: Builder(
                      builder: (context) {
                        final cellIndex = row * 7 + col;
                        final dayNum = cellIndex - firstWeekdayOffset + 1;
                        if (dayNum < 1 || dayNum > daysInMonth) {
                          return const SizedBox(height: 24);
                        }
                        final dayDate = DateTime(monthStart.year, monthStart.month, dayNum);
                        final tipo = tipoNoDia(dayDate);
                        final bg = tipo != null ? _periodColor(context, tipo) : Colors.transparent;
                        final fg = tipo != null ? Colors.white : colors.textSecondary;

                        final isLightTheme = _isLightTheme(context);
                        final cell = Container(
                          height: isLightTheme ? null : 24,
                          constraints: isLightTheme
                              ? const BoxConstraints(minHeight: 24)
                              : null,
                          padding: isLightTheme
                              ? const EdgeInsets.symmetric(vertical: 2)
                              : null,
                          margin: const EdgeInsets.symmetric(horizontal: 1.5),
                          decoration: BoxDecoration(
                            color: bg,
                            borderRadius: BorderRadius.circular(4),
                            border: tipo == null
                                ? Border.all(color: colors.borderSubtle.withValues(alpha: 0.5))
                                : null,
                          ),
                          alignment: Alignment.center,
                          child: Text(
                            '$dayNum',
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: tipo != null ? FontWeight.w700 : FontWeight.w500,
                              color: fg,
                            ),
                          ),
                        );

                        if (tipo != null) {
                          return Tooltip(
                            message: '${_formatDateShort(dayDate)} — ${_periodLabel(tipo)}',
                            child: cell,
                          );
                        }
                        return cell;
                      },
                    ),
                  ),
              ],
            ),
          ),
      ],
    );
  }

  Widget _buildResourcePeriodItem(
    BuildContext context, {
    required String title,
    required IconData icon,
    required List<GanttSegment> segments,
  }) {
    final colors = context.tfColors;
    final typography = context.tfTypography;
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: colors.surfaceSecondary,
        borderRadius: BorderRadius.circular(context.tfRadius.sm),
        border: Border.all(color: colors.borderSubtle),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, size: 15, color: colors.primary),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  title,
                  style: typography.bodySmall.copyWith(
                    fontWeight: FontWeight.w700,
                    color: colors.textPrimary,
                  ),
                ),
              ),
            ],
          ),
          if (segments.isNotEmpty) ...[
            const SizedBox(height: 6),
            Wrap(
              spacing: 6,
              runSpacing: 4,
              children: segments.map((s) {
                return Container(
                  padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 3),
                  decoration: BoxDecoration(
                    color: colors.surface,
                    borderRadius: BorderRadius.circular(4),
                    border: Border.all(color: colors.borderDefault),
                  ),
                  child: Text(
                    '${s.tipoPeriodo}: ${_formatDateShort(s.dataInicio)}–${_formatDateShort(s.dataFim)}',
                    style: typography.caption.copyWith(
                      color: colors.textSecondary,
                      fontSize: 11,
                    ),
                  ),
                );
              }).toList(),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildObservationsCard(BuildContext context, Task task) {
    final colors = context.tfColors;
    final typography = context.tfTypography;
    return _buildSection(
      'Observações',
      [
        Container(
          width: double.infinity,
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: colors.infoBackground,
            borderRadius: BorderRadius.circular(context.tfRadius.md),
            border: Border.all(color: colors.info.withValues(alpha: 0.3)),
          ),
          child: SelectableText(
            task.observacoes!.trim(),
            style: typography.bodyMedium.copyWith(
              color: colors.textPrimary,
              height: 1.5,
            ),
          ),
        ),
      ],
      icon: Icons.notes_outlined,
    );
  }

  Widget _buildAuditCard(BuildContext context, Task task) {
    return _buildSection(
      'Auditoria e Registro',
      [
        _buildDetailRow(
          'Criada em',
          task.dataCriacao != null ? _formatDateTime(task.dataCriacao!) : '-',
        ),
        _buildDetailRow(
          'Atualizada em',
          task.dataAtualizacao != null ? _formatDateTime(task.dataAtualizacao!) : '-',
        ),
      ],
      icon: Icons.history_outlined,
    );
  }

  Future<TaskApoioSolicitacao> _garantirAceiteApoioParaVinculo(
    TaskApoioSolicitacao sol,
  ) async {
    final usuario = _authService.currentUser;
    final usuarioId = usuario?.id ?? '';
    final usuarioNome = usuario?.nome;
    var atual = sol;
    if (atual.status == TaskApoioStatus.pendente) {
      atual = await _apoioController.service.encaminharParaAnalise(
        solicitacaoId: atual.id,
        versaoEsperada: atual.versao,
        responsavelId: usuarioId,
        responsavelNome: usuarioNome,
      );
    }
    if (atual.status == TaskApoioStatus.emAnalise) {
      atual = await _apoioController.service.aceitar(
        solicitacaoId: atual.id,
        versaoEsperada: atual.versao,
        atorUsuarioId: usuarioId,
        atorNome: usuarioNome,
        observacoes: 'Aceite automático ao programar/vincular atividade de apoio.',
      );
    }
    return atual;
  }

  Future<void> _criarAtividadeApoioPeloModal(
    Map<String, dynamic> rascunho,
  ) async {
    if (!_canEdit || !mounted) return;
    final solId = rascunho['solicitacao_apoio_id']?.toString();
    if (solId == null || solId.isEmpty) return;

    try {
      final sol = await _apoioController.service.buscarSolicitacaoPorId(solId);
      if (sol == null || !mounted) return;

      final inicio = TaskApoioFormatters.inicioVigente(sol);
      final fim = TaskApoioFormatters.fimVigente(sol);

      final novaTask = await showDialog<Task>(
        context: context,
        builder: (_) => TaskFormDialog(
          startDate: inicio,
          endDate: fim,
          apoioSolicitacao: sol,
        ),
      );
      if (novaTask == null || !mounted) return;

      final created = await _taskService.createTask(novaTask);
      final solAceita = await _garantirAceiteApoioParaVinculo(sol);
      final usuario = _authService.currentUser;
      await _apoioController.service.vincularAtividadeExistente(
        id: const Uuid().v4(),
        solicitacaoId: solAceita.id,
        taskPrincipal: widget.task,
        taskApoio: created,
        tipoApoioId: solAceita.tipoApoioId,
        autorizadoDireto: true,
        observacao: 'Atividade de apoio criada pelo detalhamento da tarefa.',
        createdBy: usuario?.id ?? '',
        atorNome: usuario?.nome,
      );
      _apoioController.invalidarCacheTask(widget.task.id);
      widget.onUpdated?.call(widget.task);
      if (mounted) {
        ScaffoldMessenger.maybeOf(context)?.showSnackBar(
          const SnackBar(
            content: Text('Atividade de apoio criada e vinculada com sucesso.'),
            backgroundColor: Colors.green,
          ),
        );
      }
    } catch (e) {
      debugPrint('⚠️ Erro ao criar atividade de apoio pelo modal: $e');
      if (mounted) {
        ScaffoldMessenger.maybeOf(context)?.showSnackBar(
          const SnackBar(
            content: Text(
              'Não foi possível criar e vincular a atividade de apoio.',
            ),
            backgroundColor: Colors.red,
          ),
        );
      }
    }
  }

  Future<void> _vincularAtividadeExistentePeloModal(
    TaskApoioSolicitacao sol,
  ) async {
    if (!_canEdit || !mounted) return;
    try {
      var tasksLista = _apoioController.tasksConhecidas.values.toList();
      if (tasksLista.length <= 1) {
        try {
          tasksLista = await _taskService.getTasksForSelection();
          _apoioController.registrarTasksConhecidas(tasksLista);
        } catch (_) {}
      }
      if (!mounted) return;

      final res = await showDialog<TaskApoioVincularResultado>(
        context: context,
        builder: (_) => TaskApoioVincularDialog(
          taskPrincipalId: sol.taskSolicitanteId ?? widget.task.id,
          divisaoPrincipalId: sol.divisaoSolicitanteId,
          onBuscarAtividades: ({
            String? termo,
            String? regional,
            String? divisao,
            String? status,
            int limit = 20,
            int offset = 0,
          }) async {
            final q = (termo ?? '').trim().toLowerCase();
            return tasksLista.where((t) {
              if (t.id == sol.taskSolicitanteId) return false;
              if (q.isEmpty) return true;
              return t.tarefa.toLowerCase().contains(q) ||
                  t.divisao.toLowerCase().contains(q);
            }).toList();
          },
        ),
      );
      if (res == null || !mounted) return;

      final solAceita = await _garantirAceiteApoioParaVinculo(sol);
      final usuario = _authService.currentUser;
      await _apoioController.service.vincularAtividadeExistente(
        id: const Uuid().v4(),
        solicitacaoId: solAceita.id,
        taskPrincipal: widget.task,
        taskApoio: res.taskSelecionada,
        tipoApoioId: solAceita.tipoApoioId,
        autorizadoDireto: res.autorizadoDireto,
        observacao: res.observacao,
        createdBy: usuario?.id ?? '',
        atorNome: usuario?.nome,
      );
      _apoioController.invalidarCacheTask(widget.task.id);
      widget.onUpdated?.call(widget.task);
      if (mounted) {
        ScaffoldMessenger.maybeOf(context)?.showSnackBar(
          const SnackBar(
            content: Text('Tarefa vinculada ao apoio com sucesso.'),
            backgroundColor: Colors.green,
          ),
        );
      }
    } catch (e) {
      debugPrint('⚠️ Erro ao vincular atividade existente ao apoio: $e');
      if (mounted) {
        ScaffoldMessenger.maybeOf(context)?.showSnackBar(
          const SnackBar(
            content: Text('Não foi possível vincular a atividade ao apoio.'),
            backgroundColor: Colors.red,
          ),
        );
      }
    }
  }

  Widget _buildSAPSectionWrapper(BuildContext context) {
    final colors = context.tfColors;
    final typography = context.tfTypography;

    if (_loadingSAP) {
      return _buildSection(
        'Vínculos SAP',
        [
          Row(
            children: [
              SizedBox(
                width: 16,
                height: 16,
                child: CircularProgressIndicator(strokeWidth: 2, color: colors.primary),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  'Carregando Notas SAP, Ordens, ATs e SIs...',
                  style: typography.bodySmall.copyWith(color: colors.textSecondary),
                ),
              ),
            ],
          ),
        ],
        icon: Icons.hub_outlined,
      );
    }

    final totalSap = _notasSAP.length + _ordens.length + _ats.length + _sis.length;
    if (_sapFailedSources.isNotEmpty && totalSap == 0) {
      return _buildSection(
        'Vínculos SAP',
        [
          _buildSapErrorBanner(
            context,
            colors,
            typography,
            parcial: false,
          ),
        ],
        icon: Icons.hub_outlined,
      );
    }

    if (totalSap == 0) {
      return _buildSection(
        'Vínculos SAP',
        [
          Text(
            'Nenhuma Nota SAP, Ordem, AT ou SI vinculada a esta atividade.',
            style: typography.bodySmall.copyWith(color: colors.textMuted),
          ),
        ],
        icon: Icons.hub_outlined,
      );
    }

    return _buildSAPSection();
  }

  Widget _buildSapErrorBanner(
    BuildContext context,
    TFSemanticColors colors,
    TFTypography typography, {
    required bool parcial,
  }) {
    final fontes = _sapFailedSources.join(', ');
    final mensagem = parcial
        ? 'Alguns vínculos SAP não puderam ser carregados ($fontes).'
        : 'Não foi possível carregar os vínculos SAP ($fontes).';

    return Semantics(
      liveRegion: true,
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: colors.dangerBackground,
          borderRadius: BorderRadius.circular(context.tfRadius.md),
          border: Border.all(color: colors.danger),
        ),
        child: Wrap(
          spacing: 12,
          runSpacing: 8,
          crossAxisAlignment: WrapCrossAlignment.center,
          alignment: WrapAlignment.spaceBetween,
          children: [
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(Icons.error_outline, size: 18, color: colors.danger),
                const SizedBox(width: 8),
                Flexible(
                  child: Text(
                    mensagem,
                    style: typography.bodySmall.copyWith(
                      color: colors.textPrimary,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ),
              ],
            ),
            OutlinedButton.icon(
              onPressed: _loadSAPData,
              icon: Icon(Icons.refresh, size: 16, color: colors.textPrimary),
              label: Text(
                'Tentar novamente',
                style: typography.labelMedium.copyWith(color: colors.textPrimary),
              ),
              style: OutlinedButton.styleFrom(
                backgroundColor: colors.surface,
                foregroundColor: colors.textPrimary,
                side: BorderSide(color: colors.borderStrong),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildSAPSection() {
    final colors = context.tfColors;
    final typography = context.tfTypography;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (_sapFailedSources.isNotEmpty) ...[
          _buildSapErrorBanner(
            context,
            colors,
            typography,
            parcial: true,
          ),
          const SizedBox(height: 12),
        ],
        if (_notasSAP.isNotEmpty) ...[
          TaskSapNotesSection(
            notasSAP: _notasSAP,
            task: widget.task,
            readOnly: !_canEdit,
          ),
          const SizedBox(height: 16),
        ],
        if (_ordens.isNotEmpty || _ats.isNotEmpty || _sis.isNotEmpty) ...[
          _buildSection(
            'Outros Itens SAP Vinculados',
            [
              Wrap(
                spacing: 12,
                runSpacing: 12,
                children: [
                  if (_ordens.isNotEmpty)
                    _buildSAPItem(
                      icon: Icons.receipt_long,
                      label: 'Ordens',
                      count: _ordens.length,
                      color: colors.warning,
                      onTap: () => _mostrarDialogOrdens(_ordens, widget.task),
                    ),
                  if (_ats.isNotEmpty)
                    _buildSAPItem(
                      icon: Icons.assignment,
                      label: 'ATs',
                      count: _ats.length,
                      color: colors.primary,
                      onTap: () => _mostrarDialogATs(_ats, widget.task),
                    ),
                  if (_sis.isNotEmpty)
                    _buildSAPItem(
                      icon: Icons.info_outline,
                      label: 'SIs',
                      count: _sis.length,
                      color: colors.info,
                      onTap: () => _mostrarDialogSIs(_sis, widget.task),
                    ),
                ],
              ),
              const SizedBox(height: 8),
              Text(
                'Clique em qualquer item acima para abrir os detalhes completos.',
                style: typography.caption.copyWith(color: colors.textMuted),
              ),
            ],
            icon: Icons.hub_outlined,
          ),
        ],
      ],
    );
  }

  Widget _buildSAPItem({
    required IconData icon,
    required String label,
    required int count,
    required Color color,
    required VoidCallback onTap,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(context.tfRadius.md),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.1),
          borderRadius: BorderRadius.circular(context.tfRadius.md),
          border: Border.all(color: color.withValues(alpha: 0.3)),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, color: color, size: 18),
            const SizedBox(width: 8),
            Text(
              label,
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color: color,
              ),
            ),
            const SizedBox(width: 6),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
              decoration: BoxDecoration(
                color: color,
                borderRadius: BorderRadius.circular(10),
              ),
              child: Text(
                count.toString(),
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 11,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildFooter(
    BuildContext context,
    TFSemanticColors colors,
    TFTypography typography, {
    required bool isLightTheme,
    bool isCompact = false,
  }) {
    final baseCloseStyle = OutlinedButton.styleFrom(
      backgroundColor: colors.surfaceSecondary,
      foregroundColor: colors.textPrimary,
      side: BorderSide(color: colors.borderStrong, width: 1.2),
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      minimumSize: isLightTheme ? const Size(0, 44) : null,
      shape: RoundedRectangleBorder(
        borderRadius: TFRadius.borderRadiusSm,
      ),
    );
    final closeButtonStyle = isLightTheme
        ? baseCloseStyle.copyWith(
            side: WidgetStateProperty.resolveWith<BorderSide>((states) {
              if (states.contains(WidgetState.focused)) {
                return BorderSide(color: colors.primary, width: 2);
              }
              return BorderSide(color: colors.borderStrong, width: 1.2);
            }),
          )
        : baseCloseStyle;

    final closeActionButton = OutlinedButton.icon(
      onPressed: () => Navigator.of(context).pop(),
      icon: Icon(Icons.close, size: 18, color: colors.textPrimary),
      label: Text(
        'Fechar',
        style: typography.labelMedium.copyWith(
          color: colors.textPrimary,
          fontWeight: FontWeight.w600,
        ),
      ),
      style: closeButtonStyle,
    );

    final Widget? duplicateActionButton = _canEdit
        ? TFButton(
            label: 'Duplicar',
            leadingIcon: Icons.copy_outlined,
            variant: TFButtonVariant.secondary,
            loading: _duplicating,
            onPressed: (_duplicating || _openingEdit) ? null : _duplicarTarefa,
          )
        : null;

    final Widget? editActionButton = _canEdit
        ? TFButton(
            label: 'Editar Tarefa',
            leadingIcon: Icons.edit_outlined,
            variant: TFButtonVariant.primary,
            loading: _openingEdit,
            onPressed: (_openingEdit || _duplicating) ? null : _editarTarefa,
          )
        : null;

    final podeExportar = !_loadingSAP && !_exportandoPdf;
    final tooltipExportar = _loadingSAP
        ? 'Aguarde o carregamento dos vínculos SAP para exportar.'
        : _exportandoPdf
            ? (_exportacaoZip
                ? 'Aguarde a conclusão da geração do ZIP.'
                : 'Aguarde a conclusão da geração do PDF.')
            : 'Exportar PDF completo da tarefa (vínculos, chat e anexos)';
    final tooltipCompartilhar = _loadingSAP
        ? 'Aguarde o carregamento dos vínculos SAP para compartilhar.'
        : _exportandoPdf
            ? 'Aguarde a conclusão da geração do relatório.'
            : 'Compartilhar PDF por WhatsApp, E-mail ou apps do dispositivo';

    final Widget exportCompactAction = Tooltip(
      message: tooltipExportar,
      child: PopupMenuButton<String>(
        enabled: podeExportar,
        tooltip: '',
        onSelected: (acao) {
          switch (acao) {
            case 'pdf':
              _exportarRelatorio(zip: false);
            case 'share_pdf':
              _exportarRelatorio(zip: false, compartilhar: true);
            case 'zip':
              _exportarRelatorio(zip: true);
          }
        },
        itemBuilder: (ctx) => const [
          PopupMenuItem<String>(
            value: 'pdf',
            child: ListTile(
              dense: true,
              contentPadding: EdgeInsets.zero,
              leading: Icon(Icons.picture_as_pdf_outlined),
              title: Text('Exportar PDF'),
            ),
          ),
          PopupMenuItem<String>(
            value: 'share_pdf',
            child: ListTile(
              dense: true,
              contentPadding: EdgeInsets.zero,
              leading: Icon(Icons.share_outlined),
              title: Text('Compartilhar PDF'),
            ),
          ),
          PopupMenuItem<String>(
            value: 'zip',
            child: ListTile(
              dense: true,
              contentPadding: EdgeInsets.zero,
              leading: Icon(Icons.archive_outlined),
              title: Text('Exportar ZIP'),
            ),
          ),
        ],
        child: Container(
          constraints: const BoxConstraints(minWidth: 44, minHeight: 44),
          padding: const EdgeInsets.symmetric(horizontal: 10),
          decoration: BoxDecoration(
            color: colors.surfaceSecondary,
            borderRadius: TFRadius.borderRadiusSm,
            border: Border.all(color: colors.borderStrong, width: 1.2),
          ),
          child: Center(
            child: _exportandoPdf
                ? const SizedBox.square(
                    dimension: 18,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : Icon(
                    Icons.picture_as_pdf_outlined,
                    size: 18,
                    color: podeExportar
                        ? colors.textPrimary
                        : colors.textMuted,
                  ),
          ),
        ),
      ),
    );

    String? rotuloProgresso(String prefixoBase) {
      final p = _progressoExportacaoPdf;
      if (p == null || p.isEmpty) return null;
      if (p == 'compondo') return 'Montando PDF final...';
      return '$prefixoBase ($p)...';
    }

    final Widget exportPdfButton = NotaWorkspacePdfExportButton(
      onPressed: podeExportar ? () => _exportarRelatorio(zip: false) : null,
      tooltip: tooltipExportar,
      gerando: _exportandoPdf && !_exportacaoZip && !_exportacaoCompartilhar,
      rotuloGerando: rotuloProgresso('Baixando anexos'),
    );

    final Widget sharePdfButton = NotaWorkspacePdfShareButton(
      onPressed: podeExportar
          ? () => _exportarRelatorio(zip: false, compartilhar: true)
          : null,
      tooltip: tooltipCompartilhar,
      gerando: _exportandoPdf && _exportacaoCompartilhar,
      rotuloGerando: rotuloProgresso('Baixando anexos'),
    );

    final Widget exportZipButton = Tooltip(
      message: _loadingSAP
          ? 'Aguarde o carregamento dos vínculos SAP para exportar.'
          : 'Exportar pacote ZIP (PDF + anexos originais da tarefa)',
      child: OutlinedButton.icon(
        style: OutlinedButton.styleFrom(
          minimumSize: const Size(44, 44),
          tapTargetSize: MaterialTapTargetSize.padded,
        ),
        onPressed: podeExportar ? () => _exportarRelatorio(zip: true) : null,
        icon: _exportandoPdf && _exportacaoZip
            ? const SizedBox.square(
                dimension: 16,
                child: CircularProgressIndicator(strokeWidth: 2),
              )
            : const Icon(Icons.archive_outlined),
        label: Text(
          _exportandoPdf && _exportacaoZip
              ? (rotuloProgresso('Baixando anexos') ?? 'Gerando ZIP...')
              : 'Exportar ZIP',
        ),
      ),
    );

    return Container(
      padding: isLightTheme
          ? EdgeInsets.symmetric(
              horizontal: isCompact ? 12 : 20,
              vertical: isCompact ? 8 : 14,
            )
          : const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
      decoration: BoxDecoration(
        color: colors.surface,
        borderRadius: BorderRadius.only(
          bottomLeft: Radius.circular(context.tfRadius.lg),
          bottomRight: Radius.circular(context.tfRadius.lg),
        ),
        border: Border(
          top: BorderSide(color: colors.borderDefault, width: 1),
        ),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (_erroExportacaoPdf != null) ...[
            NotaWorkspacePdfExportErrorBanner(
              mensagem: _erroExportacaoPdf!,
              onClose: () => setState(() => _erroExportacaoPdf = null),
              onRetry: podeExportar
                  ? () => _exportarRelatorio(
                      zip: _exportacaoZip,
                      compartilhar: _exportacaoCompartilhar,
                    )
                  : null,
            ),
            const SizedBox(height: 8),
          ],
          SizedBox(
            width: double.infinity,
            child: Wrap(
              alignment: WrapAlignment.end,
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: 10,
              runSpacing: 8,
              children: [
                if (isCompact)
                  exportCompactAction
                else ...[
                  exportPdfButton,
                  sharePdfButton,
                  exportZipButton,
                ],
                if (duplicateActionButton != null) duplicateActionButton,
                if (editActionButton != null) editActionButton,
                closeActionButton,
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSection(String title, List<Widget> children, {IconData? icon}) {
    final colors = context.tfColors;
    final typography = context.tfTypography;

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: colors.surface,
        borderRadius: BorderRadius.circular(context.tfRadius.lg),
        border: Border.all(color: colors.borderSubtle),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Semantics(
            header: true,
            child: Row(
              children: [
                if (icon != null) ...[
                  Icon(icon, size: 17, color: colors.primary),
                  const SizedBox(width: 8),
                ],
                Expanded(
                  child: Text(
                    title,
                    style: typography.cardTitle.copyWith(
                      color: colors.textPrimary,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ],
            ),
          ),
          Divider(color: colors.borderSubtle, height: 20),
          ...children,
        ],
      ),
    );
  }

  Widget _buildDetailRow(
    String label,
    String value, {
    String? copyValue,
    String? copyMessage,
  }) {
    final colors = context.tfColors;
    final typography = context.tfTypography;
    final isLightTheme = _isLightTheme(context);
    final labelText = Text(
      label,
      style: typography.bodySmall.copyWith(
        fontWeight: FontWeight.w600,
        color: colors.textSecondary,
      ),
    );
    final valueText = SelectableText(
      value,
      style: typography.bodyMedium.copyWith(
        color: colors.textPrimary,
        height: 1.35,
      ),
    );
    final Widget? copyButton = copyValue != null
        ? IconButton(
            icon: Icon(Icons.copy, size: 15, color: colors.primary),
            padding: EdgeInsets.zero,
            visualDensity: isLightTheme ? VisualDensity.compact : null,
            constraints: isLightTheme
                ? const BoxConstraints(minWidth: 36, minHeight: 36)
                : const BoxConstraints(),
            tooltip: 'Copiar $label',
            onPressed: () => _copiarParaAreaTransferencia(
              copyValue,
              copyMessage ?? '$label copiado!',
            ),
          )
        : null;

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 5),
      child: isLightTheme
          ? LayoutBuilder(
              builder: (context, constraints) {
                if (constraints.maxWidth < 340) {
                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      labelText,
                      const SizedBox(height: 2),
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Expanded(child: valueText),
                          if (copyButton != null) copyButton,
                        ],
                      ),
                    ],
                  );
                }

                return Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    SizedBox(
                      width: 130,
                      child: labelText,
                    ),
                    const SizedBox(width: 8),
                    Expanded(child: valueText),
                    if (copyButton != null) copyButton,
                  ],
                );
              },
            )
          : Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SizedBox(
                  width: 130,
                  child: labelText,
                ),
                Expanded(child: valueText),
                if (copyButton != null) copyButton,
              ],
            ),
    );
  }

  Widget _buildChipItem(
    BuildContext context,
    String label,
    IconData icon,
    Color accentColor,
  ) {
    final colors = context.tfColors;
    final typography = context.tfTypography;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: colors.surfaceSecondary,
        borderRadius: BorderRadius.circular(context.tfRadius.md),
        border: Border.all(color: colors.borderSubtle),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 14, color: accentColor),
          const SizedBox(width: 6),
          Flexible(
            child: Text(
              label,
              style: typography.bodySmall.copyWith(
                color: colors.textPrimary,
                fontWeight: FontWeight.w500,
              ),
            ),
          ),
        ],
      ),
    );
  }

  TFStatusSeverity _statusSeverity(String status) {
    switch (status.trim().toUpperCase()) {
      case 'CONC':
        return TFStatusSeverity.success;
      case 'ANDA':
        return TFStatusSeverity.info;
      case 'PROG':
        return TFStatusSeverity.warning;
      case 'CANC':
      case 'RPAR':
      case 'RPGR':
        return TFStatusSeverity.danger;
      default:
        return TFStatusSeverity.neutral;
    }
  }

  TFStatusSeverity _prioridadeSeverity(String prioridade) {
    final p = prioridade.trim().toUpperCase();
    if (p.contains('ALTA') || p.contains('CRIT') || p.contains('URG')) {
      return TFStatusSeverity.danger;
    }
    if (p.contains('MED') || p.contains('MÉD')) {
      return TFStatusSeverity.warning;
    }
    return TFStatusSeverity.info;
  }

  String _formatDateShort(DateTime d) {
    return '${d.day.toString().padLeft(2, '0')}/${d.month.toString().padLeft(2, '0')}';
  }

  String _formatDateTime(DateTime d) {
    final local = d.toLocal();
    return '${_formatDate(local)} ${local.hour.toString().padLeft(2, '0')}:${local.minute.toString().padLeft(2, '0')}';
  }

  Future<void> _copiarParaAreaTransferencia(String texto, String mensagemSucesso) async {
    await ClipboardHelper.copyAndNotify(
      context,
      texto,
      successMessage: mensagemSucesso,
      errorMessage: 'Não foi possível copiar o texto.',
      duration: const Duration(seconds: 1),
    );
  }

  Color _getStatusUsuarioColor(String? statusUsuario) {
    if (statusUsuario == null || statusUsuario.isEmpty) return Colors.grey;
    final status = statusUsuario.toUpperCase();
    if (status.contains('CONC')) return Colors.green;
    if (status.contains('CADU') || status.contains('CAIM')) return Colors.grey;
    if (status.contains('REGI')) return Colors.orange;
    if (status.contains('EMAM')) return Colors.yellow[700] ?? Colors.amber;
    if (status.contains('ANLS')) return Colors.blue;
    return Colors.grey;
  }

  Color _getStatusUsuarioTextColor(String? statusUsuario) {
    if (statusUsuario == null || statusUsuario.isEmpty) return Colors.white;
    final status = statusUsuario.toUpperCase();
    if (status.contains('EMAM')) return Colors.black;
    return Colors.white;
  }

  Color _getStatusSistemaColor(String? statusSistema) {
    if (statusSistema == null || statusSistema.isEmpty) return Colors.grey;
    final status = statusSistema.toUpperCase();
    if (status.contains('MSPR')) return Colors.orange;
    if (status.contains('MSPN')) return Colors.blue;
    if (status.contains('MECE') || status.contains('CONC')) return Colors.green;
    return const Color(0xFF1E3A5F);
  }

  void _mostrarDialogOrdens(List<Ordem> ordens, Task task) {
    showDialog(
      context: context,
      builder: (context) {
        final colors = context.tfColors;
        var filtro = FiltroStatusVinculadas.todas;
        return StatefulBuilder(
          builder: (context, setDialogState) {
            final ordensFiltradas = filtrarVinculadasPorStatus(
              ordens,
              filtro,
              (o) => o.estaAberta,
            );
            return Dialog(
              backgroundColor: colors.surface,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
              child: Container(
                width: MediaQuery.of(context).size.width * 0.9,
                constraints: BoxConstraints(maxHeight: MediaQuery.of(context).size.height * 0.8),
                child: Column(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(20),
                      decoration: BoxDecoration(
                        color: SapTableStyle.headerNavy(context),
                        borderRadius: const BorderRadius.only(
                          topLeft: Radius.circular(16),
                          topRight: Radius.circular(16),
                        ),
                      ),
                      child: Row(
                        children: [
                          Container(
                            padding: const EdgeInsets.all(8),
                            decoration: BoxDecoration(
                              color: Colors.white.withOpacity(0.2),
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: const Icon(Icons.receipt_long, color: Colors.white, size: 24),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Wrap(
                                  spacing: 8,
                                  runSpacing: 6,
                                  crossAxisAlignment: WrapCrossAlignment.center,
                                  children: [
                                    const Text(
                                      'Ordens Vinculadas',
                                      style: TextStyle(
                                        color: Colors.white,
                                        fontSize: 20,
                                        fontWeight: FontWeight.bold,
                                      ),
                                    ),
                                    VinculadasStatusBadges(
                                      total: ordens.length,
                                      emAberto: ordens.where((o) => o.estaAberta).length,
                                      concluidas: ordens.where((o) => o.estaConcluida).length,
                                      filtroAtivo: filtro,
                                      onFiltroChanged: (f) => setDialogState(() => filtro = f),
                                    ),
                                  ],
                                ),
                                Text(
                                  'Tarefa: ${task.tarefa}',
                                  style: TextStyle(
                                    color: Colors.white.withOpacity(0.9),
                                    fontSize: 14,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          IconButton(
                            icon: const Icon(Icons.close, color: Colors.white),
                            onPressed: () => Navigator.of(context).pop(),
                          ),
                        ],
                      ),
                    ),
                    Expanded(
                      child: ordens.isNotEmpty && ordensFiltradas.isEmpty
                          ? Center(
                              child: Padding(
                                padding: const EdgeInsets.all(24),
                                child: VinculadasFiltroVazioState(
                                  mensagem: filtro == FiltroStatusVinculadas.abertas
                                      ? 'Nenhuma ordem em aberto vinculada.'
                                      : 'Nenhuma ordem concluída vinculada.',
                                  onMostrarTodas: () => setDialogState(
                                    () => filtro = FiltroStatusVinculadas.todas,
                                  ),
                                ),
                              ),
                            )
                          : ListView.builder(
                              padding: const EdgeInsets.all(16),
                              itemCount: ordensFiltradas.length,
                              itemBuilder: (context, index) {
                                final ordem = ordensFiltradas[index];
                                return _buildOrdemCard(ordem, index);
                              },
                            ),
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  }

  Widget _buildOrdemCard(Ordem ordem, int index) {
    final colors = context.tfColors;
    final isDark = Theme.of(context).brightness == Brightness.dark;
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

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      decoration: BoxDecoration(
        color: colors.surface,
        borderRadius: BorderRadius.circular(12),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.08),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
        border: Border.all(color: colors.borderDefault),
      ),
      child: ExpansionTile(
        iconColor: colors.textSecondary,
        collapsedIconColor: colors.textSecondary,
        tilePadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
        childrenPadding: EdgeInsets.zero,
        leading: Container(
          width: 36,
          height: 36,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: Colors.orange.withOpacity(0.14),
            borderRadius: BorderRadius.circular(8),
          ),
          child: const Icon(Icons.receipt_long_outlined, color: Colors.orange, size: 20),
        ),
        title: Padding(
          padding: const EdgeInsets.symmetric(vertical: 4),
          child: Row(
            children: [
              Expanded(
                child: Wrap(
                  spacing: 8,
                  runSpacing: 4,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    Text(
                      'Ordem: ${ordem.ordem}',
                      style: TextStyle(
                        fontWeight: FontWeight.bold,
                        fontSize: 15,
                        color: isDark ? Colors.orange[300] : const Color(0xFFE65100),
                      ),
                    ),
                    if (ordem.tipo != null && ordem.tipo!.isNotEmpty)
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                        decoration: BoxDecoration(
                          color: colors.surfaceSecondary,
                          borderRadius: BorderRadius.circular(4),
                          border: Border.all(color: colors.borderDefault),
                        ),
                        child: Text(
                          ordem.tipo!,
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.bold,
                            color: colors.textPrimary,
                          ),
                        ),
                      ),
                    if (statusSis != null && statusSis.isNotEmpty)
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                        decoration: BoxDecoration(
                          color: _getStatusSistemaColor(statusSis).withOpacity(0.14),
                          borderRadius: BorderRadius.circular(6),
                          border: Border.all(
                            color: _getStatusSistemaColor(statusSis).withOpacity(0.45),
                          ),
                        ),
                        child: Text(
                          statusSis,
                          style: TextStyle(
                            color: _getStatusSistemaColor(statusSis),
                            fontSize: 11,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    if (statusUsu != null && statusUsu.isNotEmpty)
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                        decoration: BoxDecoration(
                          color: _getStatusUsuarioColor(statusUsu),
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: Text(
                          statusUsu,
                          style: TextStyle(
                            color: _getStatusUsuarioTextColor(statusUsu),
                            fontSize: 11,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                    if (sala != null && sala.isNotEmpty)
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                        decoration: BoxDecoration(
                          color: colors.infoBackground,
                          borderRadius: BorderRadius.circular(6),
                          border: Border.all(color: colors.info.withOpacity(0.35)),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(Icons.meeting_room_outlined, size: 13, color: colors.info),
                            const SizedBox(width: 4),
                            Text(
                              'Sala: $sala',
                              style: TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w600,
                                color: colors.info,
                              ),
                            ),
                          ],
                        ),
                      ),
                    if (descricao != null && descricao.isNotEmpty)
                      Text(
                        descricao,
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                          color: colors.textPrimary,
                        ),
                      ),
                    if (local != null && local.isNotEmpty)
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                        decoration: BoxDecoration(
                          color: colors.surfaceSecondary,
                          borderRadius: BorderRadius.circular(6),
                          border: Border.all(color: colors.borderDefault),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(Icons.location_on_outlined, size: 13, color: colors.textSecondary),
                            const SizedBox(width: 4),
                            Text(
                              local,
                              style: TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w500,
                                color: colors.textSecondary,
                              ),
                            ),
                          ],
                        ),
                      ),
                  ],
                ),
              ),
              IconButton(
                icon: Icon(Icons.copy_rounded, size: 18, color: colors.info),
                padding: EdgeInsets.zero,
                constraints: const BoxConstraints(),
                onPressed: () => _copiarParaAreaTransferencia(ordem.ordem, 'Ordem copiada!'),
                tooltip: 'Copiar ordem',
              ),
            ],
          ),
        ),
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Divider(
                  height: 1,
                  thickness: ActivityTableStyle.taskRowHorizontalBorder(context).width,
                  color: ActivityTableStyle.taskRowHorizontalBorder(context).color,
                ),
                const SizedBox(height: 12),
                _buildInfoRowModern('Tipo', ordem.tipo),
                _buildInfoRowModern('Status Sistema', ordem.statusSistema),
                _buildInfoRowModern('Status Usuário', ordem.statusUsuario),
                _buildInfoRowModern('Texto Breve', ordem.textoBreve),
                _buildInfoRowModern('Denominação Local', ordem.denominacaoLocalInstalacao),
                _buildInfoRowModern('Denominação Objeto', ordem.denominacaoObjeto),
                _buildInfoRowModern('Local Instalação', ordem.localInstalacao),
                _buildInfoRowModern('Sala', ordem.sala),
                _buildInfoRowModern('Local', ordem.local),
                if (ordem.tolerancia != null)
                  _buildInfoRowModern('Tolerância', _formatDate(ordem.tolerancia!)),
                _buildInfoRowModern('Código SI', ordem.codigoSI),
                _buildInfoRowModern('GPM', ordem.gpm),
                if (ordem.inicioBase != null)
                  _buildInfoRowModern('Início Base', _formatDate(ordem.inicioBase!)),
                if (ordem.fimBase != null)
                  _buildInfoRowModern('Fim Base', _formatDate(ordem.fimBase!)),
              ],
            ),
          ),
        ],
      ),
    );
  }

  void _mostrarDialogATs(List<AT> ats, Task task) {
    showDialog(
      context: context,
      builder: (context) {
        final colors = context.tfColors;
        return Dialog(
        backgroundColor: colors.surface,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        child: Container(
          width: MediaQuery.of(context).size.width * 0.9,
          constraints: BoxConstraints(maxHeight: MediaQuery.of(context).size.height * 0.8),
          child: Column(
            children: [
              Container(
                padding: const EdgeInsets.all(20),
                decoration: BoxDecoration(
                  color: SapTableStyle.headerNavy(context),
                  borderRadius: const BorderRadius.only(
                    topLeft: Radius.circular(16),
                    topRight: Radius.circular(16),
                  ),
                ),
                child: Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(8),
                      decoration: BoxDecoration(
                        color: Colors.white.withOpacity(0.2),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: const Icon(Icons.assignment, color: Colors.white, size: 24),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            'ATs Vinculadas',
                            style: TextStyle(
                              color: Colors.white,
                              fontSize: 20,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          Text(
                            'Tarefa: ${task.tarefa}',
                            style: TextStyle(
                              color: Colors.white.withOpacity(0.9),
                              fontSize: 14,
                            ),
                          ),
                        ],
                      ),
                    ),
                    IconButton(
                      icon: const Icon(Icons.close, color: Colors.white),
                      onPressed: () => Navigator.of(context).pop(),
                    ),
                  ],
                ),
              ),
              Expanded(
                child: ListView.builder(
                  padding: const EdgeInsets.all(16),
                  itemCount: ats.length,
                  itemBuilder: (context, index) {
                    final at = ats[index];
                    return _buildATCard(at, index);
                  },
                ),
              ),
            ],
          ),
        ),
      );
      },
    );
  }

  Widget _buildATCard(AT at, int index) {
    final colors = context.tfColors;
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      decoration: BoxDecoration(
        color: colors.surface,
        borderRadius: BorderRadius.circular(12),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.08),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
        border: Border.all(color: colors.borderDefault),
      ),
      child: ExpansionTile(
        iconColor: colors.textSecondary,
        collapsedIconColor: colors.textSecondary,
        leading: Container(
          padding: const EdgeInsets.all(8),
          decoration: BoxDecoration(
            color: Colors.purple.withOpacity(0.14),
            borderRadius: BorderRadius.circular(8),
          ),
          child: const Icon(Icons.assignment, color: Colors.purple, size: 20),
        ),
        title: Row(
          children: [
            Expanded(
              child: Text(
                'AT: ${at.autorzTrab}',
                style: TextStyle(
                  fontWeight: FontWeight.bold,
                  fontSize: 16,
                  color: colors.textPrimary,
                ),
              ),
            ),
            IconButton(
              icon: Icon(Icons.copy, size: 18, color: colors.info),
              padding: EdgeInsets.zero,
              constraints: const BoxConstraints(),
              onPressed: () => _copiarParaAreaTransferencia(at.autorzTrab, 'AT copiada!'),
              tooltip: 'Copiar AT',
            ),
          ],
        ),
        subtitle: at.statusSistema != null
            ? Text(
                'Status: ${at.statusSistema}',
                style: TextStyle(color: colors.textSecondary),
              )
            : null,
        children: [
          Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _buildInfoRowModern('Edificação', at.edificacao),
                _buildInfoRowModern('Status Sistema', at.statusSistema),
                _buildInfoRowModern('Status Usuário', at.statusUsuario),
                _buildInfoRowModern('Texto Breve', at.textoBreve),
                _buildInfoRowModern('Local Instalação', at.localInstalacao),
                _buildInfoRowModern('Centro Trabalho', at.cntrTrab),
                _buildInfoRowModern('Cen', at.cen),
                _buildInfoRowModern('SI', at.si),
                if (at.dataInicio != null)
                  _buildInfoRowModern('Data Início', _formatDate(at.dataInicio!)),
                if (at.dataFim != null)
                  _buildInfoRowModern('Data Fim', _formatDate(at.dataFim!)),
              ],
            ),
          ),
        ],
      ),
    );
  }

  void _mostrarDialogSIs(List<SI> sis, Task task) {
    showDialog(
      context: context,
      builder: (context) {
        final colors = context.tfColors;
        return Dialog(
        backgroundColor: colors.surface,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        child: Container(
          width: MediaQuery.of(context).size.width * 0.9,
          constraints: BoxConstraints(maxHeight: MediaQuery.of(context).size.height * 0.8),
          child: Column(
            children: [
              Container(
                padding: const EdgeInsets.all(20),
                decoration: BoxDecoration(
                  color: SapTableStyle.headerNavy(context),
                  borderRadius: const BorderRadius.only(
                    topLeft: Radius.circular(16),
                    topRight: Radius.circular(16),
                  ),
                ),
                child: Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(8),
                      decoration: BoxDecoration(
                        color: Colors.white.withOpacity(0.2),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: const Icon(Icons.info, color: Colors.white, size: 24),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            'SIs Vinculadas',
                            style: TextStyle(
                              color: Colors.white,
                              fontSize: 20,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          Text(
                            'Tarefa: ${task.tarefa}',
                            style: TextStyle(
                              color: Colors.white.withOpacity(0.9),
                              fontSize: 14,
                            ),
                          ),
                        ],
                      ),
                    ),
                    IconButton(
                      icon: const Icon(Icons.close, color: Colors.white),
                      onPressed: () => Navigator.of(context).pop(),
                    ),
                  ],
                ),
              ),
              Expanded(
                child: ListView.builder(
                  padding: const EdgeInsets.all(16),
                  itemCount: sis.length,
                  itemBuilder: (context, index) {
                    final si = sis[index];
                    return _buildSICard(si, index);
                  },
                ),
              ),
            ],
          ),
        ),
      );
      },
    );
  }

  Widget _buildSICard(SI si, int index) {
    final colors = context.tfColors;
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      decoration: BoxDecoration(
        color: colors.surface,
        borderRadius: BorderRadius.circular(12),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.08),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
        border: Border.all(color: colors.borderDefault),
      ),
      child: ExpansionTile(
        iconColor: colors.textSecondary,
        collapsedIconColor: colors.textSecondary,
        leading: Container(
          padding: const EdgeInsets.all(8),
          decoration: BoxDecoration(
            color: Colors.teal.withOpacity(0.14),
            borderRadius: BorderRadius.circular(8),
          ),
          child: const Icon(Icons.info, color: Colors.teal, size: 20),
        ),
        title: Row(
          children: [
            Expanded(
              child: Text(
                'SI: ${si.solicitacao}',
                style: TextStyle(
                  fontWeight: FontWeight.bold,
                  fontSize: 16,
                  color: colors.textPrimary,
                ),
              ),
            ),
            IconButton(
              icon: Icon(Icons.copy, size: 18, color: colors.info),
              padding: EdgeInsets.zero,
              constraints: const BoxConstraints(),
              onPressed: () => _copiarParaAreaTransferencia(si.solicitacao, 'SI copiada!'),
              tooltip: 'Copiar SI',
            ),
          ],
        ),
        subtitle: (si.tipo != null || si.resumoPeriodo != null)
            ? Text(
                [
                  if (si.tipo != null) 'Tipo: ${si.tipo}',
                  if (si.resumoPeriodo != null) si.resumoPeriodo!,
                ].join(' · '),
                style: TextStyle(color: colors.textSecondary),
              )
            : null,
        children: [
          Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _buildInfoRowModern('Tipo', si.tipo),
                _buildInfoRowModern('Status Sistema', si.statusSistema),
                _buildInfoRowModern('Status Usuário', si.statusUsuario),
                _buildInfoRowModern('Texto Breve', si.textoBreve),
                _buildInfoRowModern('Local Instalação', si.localInstalacao),
                _buildInfoRowModern('Criado Por', si.criadoPor),
                _buildInfoRowModern('Centro Trabalho', si.cntrTrab),
                _buildInfoRowModern('Cen', si.cen),
                _buildInfoRowModern('Atrib AT', si.atribAT),
                if (si.dataInicio != null)
                  _buildInfoRowModern('Data Início', _formatDate(si.dataInicio!)),
                if (si.horaInicioFormatada != null)
                  _buildInfoRowModern('Hora Início', si.horaInicioFormatada),
                if (si.dataFim != null)
                  _buildInfoRowModern('Data Fim', _formatDate(si.dataFim!)),
                if (si.horaFimFormatada != null)
                  _buildInfoRowModern('Hora Fim', si.horaFimFormatada),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildInfoRowModern(String label, String? value) {
    if (value == null || value.isEmpty) return const SizedBox.shrink();
    final colors = context.tfColors;
    
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 140,
            child: Text(
              label,
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color: colors.textSecondary,
              ),
            ),
          ),
          Expanded(
            child: Text(
              value,
              style: TextStyle(
                fontSize: 13,
                color: colors.textPrimary,
                height: 1.4,
              ),
              maxLines: label == 'Detalhes' ? null : 3,
              overflow: label == 'Detalhes' ? TextOverflow.visible : TextOverflow.ellipsis,
            ),
          ),
        ],
      ),
    );
  }

  String _formatDate(DateTime date) {
    return '${date.day.toString().padLeft(2, '0')}/${date.month.toString().padLeft(2, '0')}/${date.year}';
  }
}

