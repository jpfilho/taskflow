import 'dart:async';
import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart' show DateFormat;
import '../design_system/theme/taskflow_theme_extension.dart';
import '../design_system/foundations/tf_breakpoints.dart';
import '../design_system/foundations/tf_colors.dart';
import '../design_system/foundations/tf_radius.dart';
import '../design_system/foundations/tf_spacing.dart';
import '../design_system/foundations/tf_typography.dart';
import '../models/nota_sap.dart';
import '../models/nota_sap_analise.dart';
import '../models/nota_sap_similaridade.dart';
import '../services/auth_service_simples.dart';
import '../services/nota_historico_tecnico_service.dart';
import '../services/nota_sap_analise_service.dart';
import '../services/nota_sap_grupo_service.dart';
import '../services/nota_sap_pdf_export_service.dart';
import '../services/nota_sap_service.dart';
import '../services/nota_sap_similaridade_service.dart';
import '../services/pdf_share_service.dart';
import '../services/theme_service.dart';
import '../utils/file_export_helper.dart';
import 'common/pdf_share_dialog.dart';
import 'nota_workspace/nota_workspace_analysis_tab.dart';
import 'nota_workspace/nota_workspace_attachments_tab.dart';
import 'nota_workspace/nota_workspace_discussion_tab.dart';
import 'nota_workspace/nota_workspace_materials_tab.dart';
import 'nota_workspace/nota_workspace_overview_tab.dart';
import 'nota_workspace/nota_similaridade_panel.dart';
import 'nota_workspace/nota_workspace_grupos_tab.dart';
import '../models/nota_sap_tag.dart';
import '../services/nota_sap_tag_service.dart';
import '../services/task_service.dart';
import 'nota_workspace/nota_tag_selector_dialog.dart';
import 'task_view_dialog.dart';

class NotaAnaliseWorkspace extends StatefulWidget {
  final NotaSAP nota;
  final List<NotaSAP>? listaNotas;
  final int? indiceInicial;
  final Set<String>? notasSelecionadasIniciais;
  final ValueChanged<Set<String>>? onNotasSelecionadasMudou;
  final ValueChanged<NotaSAP>? onNotaMudou;
  final VoidCallback? onProgramarTarefa;
  final void Function(NotaSAP nota)? onProgramarTarefaComNota;
  final void Function(List<NotaSAP> notas)? onProgramarMultiplasNotas;
  final VoidCallback? onVincularTarefaExistente;
  final void Function(NotaSAP nota)? onVincularTarefaExistenteComNota;
  final void Function(List<NotaSAP> notas)? onVincularMultiplasNotas;
  final NotaSapAnaliseService? service;
  final NotaSapSimilaridadeService? similaridadeService;
  final NotaSapGrupoService? grupoService;
  final NotaHistoricoTecnicoService? historicoService;
  final NotaSapPdfExportService? pdfExportService;
  final PdfShareService? pdfShareService;
  final PdfExportBytesFn? exportBytesFn;
  final ResultadoSimilaridadeNotaSap? dadosSimilaridadeIniciais;
  final Map<String, List<Map<String, dynamic>>>? tarefasProgramadasPorNota;
  final Future<List<Map<String, dynamic>>> Function(String notaId)?
      tarefasVinculadasLoader;
  final FutureOr<void> Function(String taskId)? onAbrirTarefa;
  final int initialTab;
  final bool readOnly;

  const NotaAnaliseWorkspace({
    super.key,
    required this.nota,
    this.listaNotas,
    this.indiceInicial,
    this.notasSelecionadasIniciais,
    this.onNotasSelecionadasMudou,
    this.onNotaMudou,
    this.onProgramarTarefa,
    this.onProgramarTarefaComNota,
    this.onProgramarMultiplasNotas,
    this.onVincularTarefaExistente,
    this.onVincularTarefaExistenteComNota,
    this.onVincularMultiplasNotas,
    this.service,
    this.similaridadeService,
    this.grupoService,
    this.historicoService,
    this.pdfExportService,
    this.pdfShareService,
    this.exportBytesFn,
    this.dadosSimilaridadeIniciais,
    this.tarefasProgramadasPorNota,
    this.tarefasVinculadasLoader,
    this.onAbrirTarefa,
    this.initialTab = 0,
    this.readOnly = false,
  });

  /// Abre o Workspace de forma responsiva:
  /// - Desktop / Web: Dialog / Painel amplo centralizado (85% a 90% da largura).
  /// - Mobile: Tela inteira via MaterialPageRoute.
  static Future<void> abrir(
    BuildContext context, {
    required NotaSAP nota,
    List<NotaSAP>? listaNotas,
    int? indiceInicial,
    Set<String>? notasSelecionadasIniciais,
    ValueChanged<Set<String>>? onNotasSelecionadasMudou,
    ValueChanged<NotaSAP>? onNotaMudou,
    VoidCallback? onProgramarTarefa,
    void Function(NotaSAP nota)? onProgramarTarefaComNota,
    void Function(List<NotaSAP> notas)? onProgramarMultiplasNotas,
    VoidCallback? onVincularTarefaExistente,
    void Function(NotaSAP nota)? onVincularTarefaExistenteComNota,
    void Function(List<NotaSAP> notas)? onVincularMultiplasNotas,
    NotaSapAnaliseService? service,
    NotaSapSimilaridadeService? similaridadeService,
    NotaSapGrupoService? grupoService,
    NotaHistoricoTecnicoService? historicoService,
    ResultadoSimilaridadeNotaSap? dadosSimilaridadeIniciais,
    Map<String, List<Map<String, dynamic>>>? tarefasProgramadasPorNota,
    Future<List<Map<String, dynamic>>> Function(String notaId)?
        tarefasVinculadasLoader,
    FutureOr<void> Function(String taskId)? onAbrirTarefa,
    int initialTab = 0,
    bool readOnly = false,
  }) async {
    final isWide = MediaQuery.of(context).size.width >= 800;

    if (isWide) {
      await showDialog(
        context: context,
        barrierDismissible: false,
        builder: (ctx) => Dialog(
          insetPadding: const EdgeInsets.symmetric(horizontal: 24, vertical: 20),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
          ),
          clipBehavior: Clip.antiAlias,
          child: ConstrainedBox(
            constraints: () {
              final maxW = math.min(1440.0, MediaQuery.of(context).size.width * 0.96);
              return BoxConstraints(
                maxWidth: maxW,
                maxHeight: MediaQuery.of(context).size.height * 0.94,
                minWidth: math.min(780.0, maxW),
              );
            }(),
            child: NotaAnaliseWorkspace(
              nota: nota,
              listaNotas: listaNotas,
              indiceInicial: indiceInicial,
              notasSelecionadasIniciais: notasSelecionadasIniciais,
              onNotasSelecionadasMudou: onNotasSelecionadasMudou,
              onNotaMudou: onNotaMudou,
              onProgramarTarefa: onProgramarTarefa,
              onProgramarTarefaComNota: onProgramarTarefaComNota,
              onProgramarMultiplasNotas: onProgramarMultiplasNotas,
              onVincularTarefaExistente: onVincularTarefaExistente,
              onVincularTarefaExistenteComNota: onVincularTarefaExistenteComNota,
              onVincularMultiplasNotas: onVincularMultiplasNotas,
              service: service,
              similaridadeService: similaridadeService,
              grupoService: grupoService,
              historicoService: historicoService,
              dadosSimilaridadeIniciais: dadosSimilaridadeIniciais,
              tarefasProgramadasPorNota: tarefasProgramadasPorNota,
              tarefasVinculadasLoader: tarefasVinculadasLoader,
              onAbrirTarefa: onAbrirTarefa,
              initialTab: initialTab,
              readOnly: readOnly,
            ),
          ),
        ),
      );
    } else {
      await Navigator.of(context).push(
        MaterialPageRoute(
          fullscreenDialog: true,
          builder: (ctx) => NotaAnaliseWorkspace(
            nota: nota,
            listaNotas: listaNotas,
            indiceInicial: indiceInicial,
            notasSelecionadasIniciais: notasSelecionadasIniciais,
            onNotasSelecionadasMudou: onNotasSelecionadasMudou,
            onNotaMudou: onNotaMudou,
            onProgramarTarefa: onProgramarTarefa,
            onProgramarTarefaComNota: onProgramarTarefaComNota,
            onProgramarMultiplasNotas: onProgramarMultiplasNotas,
            onVincularTarefaExistente: onVincularTarefaExistente,
            onVincularTarefaExistenteComNota: onVincularTarefaExistenteComNota,
            onVincularMultiplasNotas: onVincularMultiplasNotas,
            service: service,
            similaridadeService: similaridadeService,
            grupoService: grupoService,
            historicoService: historicoService,
            dadosSimilaridadeIniciais: dadosSimilaridadeIniciais,
            tarefasProgramadasPorNota: tarefasProgramadasPorNota,
            tarefasVinculadasLoader: tarefasVinculadasLoader,
            onAbrirTarefa: onAbrirTarefa,
            initialTab: initialTab,
            readOnly: readOnly,
          ),
        ),
      );
    }
  }

  @override
  State<NotaAnaliseWorkspace> createState() => _NotaAnaliseWorkspaceState();
}

class _NotaAnaliseWorkspaceState extends State<NotaAnaliseWorkspace>
    with SingleTickerProviderStateMixin {
  late final NotaSapAnaliseService _service;
  late final TabController _tabController;

  late NotaSAP _notaAtual;
  late List<NotaSAP> _listaNotas;
  late int _indiceAtual;
  late Set<String> _notasSelecionadas;

  GlobalKey<NotaWorkspaceAnalysisTabState> _analysisTabKey =
      GlobalKey<NotaWorkspaceAnalysisTabState>();

  NotaSapAnalise? _analise;
  bool _isLoadingAnalise = true;
  bool _isSavingAnalise = false;
  bool _hasUnsavedChanges = false;

  late final NotaSapTagService _tagService;
  List<NotaSapTag> _tagsDaNota = [];
  bool _carregandoTags = false;
  List<Map<String, dynamic>> _tarefasProgramadasDaNota = const [];
  int _tarefasLoadSeq = 0;
  bool _abrindoTarefaVinculada = false;
  bool _exportandoPdfNota = false;
  bool _compartilhandoPdfNota = false;
  int _pdfExportSeq = 0;

  NotaAnaliseStatus get _currentStatus =>
      _analise?.statusAnalise ?? NotaAnaliseStatus.naoIniciada;

  @override
  void initState() {
    super.initState();
    _service = widget.service ?? NotaSapAnaliseService();
    _notaAtual = widget.nota;
    _notasSelecionadas = Set<String>.from(widget.notasSelecionadasIniciais ?? {});

    if (widget.listaNotas != null && widget.listaNotas!.isNotEmpty) {
      _listaNotas = List<NotaSAP>.from(widget.listaNotas!);
      final idx = widget.indiceInicial ??
          _listaNotas.indexWhere((n) => n.id == _notaAtual.id);
      if (idx != -1) {
        _indiceAtual = idx;
      } else {
        _listaNotas.insert(0, _notaAtual);
        _indiceAtual = 0;
      }
    } else {
      _listaNotas = [_notaAtual];
      _indiceAtual = 0;
    }

    _tabController = TabController(
      length: 7,
      vsync: this,
      initialIndex: widget.initialTab.clamp(0, 6),
    );
    _tabController.addListener(() {
      if (mounted) setState(() {});
    });
    _tagService = NotaSapTagService();
    _tarefasProgramadasDaNota = List<Map<String, dynamic>>.from(
      widget.tarefasProgramadasPorNota?[_notaAtual.id] ?? const [],
    );
    _carregarAnalise();
    _carregarTags();
    _carregarTarefasProgramadas();
  }

  Future<void> _carregarTarefasProgramadas() async {
    final alvoId = _notaAtual.id;
    final seq = ++_tarefasLoadSeq;
    final preloaded = widget.tarefasProgramadasPorNota?[alvoId];
    if (preloaded != null && mounted) {
      setState(() {
        _tarefasProgramadasDaNota = List<Map<String, dynamic>>.from(preloaded);
      });
    }
    try {
      final loader = widget.tarefasVinculadasLoader ??
          (String id) => NotaSAPService().obterDetalhesTarefasPorNota(id);
      final carregadas = await loader(alvoId);
      if (!mounted || seq != _tarefasLoadSeq || _notaAtual.id != alvoId) {
        return;
      }
      if (carregadas.isNotEmpty || preloaded == null) {
        setState(() {
          _tarefasProgramadasDaNota = carregadas;
        });
      }
    } catch (_) {
      // Ambientes offline ou testes de widget sem Supabase mantêm preloaded/vazio.
    }
  }

  Future<void> _abrirTarefaVinculada(String taskId) async {
    final trimmed = taskId.trim();
    if (trimmed.isEmpty || _abrindoTarefaVinculada) return;
    _abrindoTarefaVinculada = true;
    try {
      if (widget.onAbrirTarefa != null) {
        await widget.onAbrirTarefa!(trimmed);
        if (mounted) {
          _carregarTarefasProgramadas();
        }
        return;
      }

      final task = await TaskService().getTaskById(trimmed);
      if (!mounted) return;
      if (task == null) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Tarefa não encontrada ou fora do seu escopo atual.'),
            backgroundColor: Colors.orange,
          ),
        );
        return;
      }
      await showDialog<void>(
        context: context,
        builder: (_) => TaskViewDialog(
          task: task,
          onUpdated: (_) {
            if (mounted) _carregarTarefasProgramadas();
          },
        ),
      );
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Erro ao abrir tarefa: $e'),
            backgroundColor: Colors.red,
          ),
        );
      }
    } finally {
      _abrindoTarefaVinculada = false;
    }
  }

  Future<void> _carregarAnalise() async {
    setState(() => _isLoadingAnalise = true);
    try {
      final analise = await _service.buscarAnalise(_notaAtual.id);
      if (mounted) {
        setState(() {
          _analise = analise;
          _isLoadingAnalise = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() => _isLoadingAnalise = false);
      }
    }
  }

  Future<void> _salvarAnalise({bool fecharAposSalvar = false}) async {
    final tabState = _analysisTabKey.currentState;
    if (tabState == null) return;

    String userName = 'Analista';
    try {
      final auth = AuthServiceSimples();
      final user = auth.currentUser;
      userName = auth.getUserName() ?? user?.email ?? 'Analista';
    } catch (_) {
      // Fallback em ambientes de teste ou sem auth inicializado
    }

    final payload = tabState.buildAnalisePayload(
      notaSapId: _notaAtual.id,
      numeroNota: _notaAtual.nota,
      analistaId: null,
      analistaNome: userName,
    );

    setState(() => _isSavingAnalise = true);

    try {
      final salva = await _service.salvarAnalise(payload);
      tabState.markClean();

      if (mounted) {
        setState(() {
          _analise = salva;
          _hasUnsavedChanges = false;
          _isSavingAnalise = false;
        });

        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Análise técnica salva com sucesso!'),
            behavior: SnackBarBehavior.floating,
            duration: Duration(seconds: 2),
          ),
        );

        if (fecharAposSalvar) {
          Navigator.of(context).pop();
        }
      }
    } catch (e) {
      if (mounted) {
        setState(() => _isSavingAnalise = false);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Erro ao salvar análise: $e'),
            backgroundColor: Colors.red,
          ),
        );
      }
    }
  }

  /// Navega de forma segura para o índice desejado na lista de notas
  Future<void> _navegarParaIndice(int novoIndice) async {
    if (novoIndice < 0 ||
        novoIndice >= _listaNotas.length ||
        novoIndice == _indiceAtual) {
      return;
    }

    // Se houver alterações não salvas na análise técnica
    if (_hasUnsavedChanges && !widget.readOnly) {
      final colors = context.tfColors;
      final typography = context.tfTypography;

      final decisao = await showDialog<String>(
        context: context,
        builder: (ctx) => AlertDialog(
          backgroundColor: colors.surface,
          title: Text(
            'Alterações não salvas',
            style: typography.sectionTitle.copyWith(color: colors.textPrimary),
          ),
          content: Text(
            'A análise técnica da Nota SAP ${_notaAtual.nota} possui alterações não salvas. O que deseja fazer antes de mudar de nota?',
            style: typography.bodyMedium.copyWith(color: colors.textSecondary),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(ctx).pop('cancelar'),
              child: Text(
                'Permanecer nesta nota',
                style: TextStyle(color: colors.textSecondary),
              ),
            ),
            TextButton(
              onPressed: () => Navigator.of(ctx).pop('descartar'),
              child: Text(
                'Descartar e Avançar',
                style: TextStyle(color: Colors.red.shade700),
              ),
            ),
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: colors.primary,
                foregroundColor: colors.primaryForeground,
              ),
              onPressed: () => Navigator.of(ctx).pop('salvar'),
              child: const Text('Salvar e Avançar'),
            ),
          ],
        ),
      );

      if (decisao == null || decisao == 'cancelar') {
        return;
      }

      if (decisao == 'salvar') {
        await _salvarAnalise(fecharAposSalvar: false);
      }
    }

    final novaNota = _listaNotas[novoIndice];
    setState(() {
      _pdfExportSeq++;
      _exportandoPdfNota = false;
      _compartilhandoPdfNota = false;
      _indiceAtual = novoIndice;
      _notaAtual = novaNota;
      _hasUnsavedChanges = false;
      _analise = null;
      _tarefasProgramadasDaNota = List<Map<String, dynamic>>.from(
        widget.tarefasProgramadasPorNota?[novaNota.id] ?? const [],
      );
      _analysisTabKey = GlobalKey<NotaWorkspaceAnalysisTabState>();
    });

    widget.onNotaMudou?.call(novaNota);
    await _carregarAnalise();
    await _carregarTags();
    await _carregarTarefasProgramadas();
  }

  Future<bool> _tentarFechar() async {
    if (widget.readOnly || !_hasUnsavedChanges) {
      return true;
    }

    final colors = context.tfColors;
    final typography = context.tfTypography;

    final resultado = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: colors.surface,
        title: Text(
          'Alterações não salvas',
          style: typography.sectionTitle.copyWith(color: colors.textPrimary),
        ),
        content: Text(
          'Existem alterações na análise técnica que não foram salvas. Deseja salvar antes de fechar?',
          style: typography.bodyMedium.copyWith(color: colors.textSecondary),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop('descartar'),
            child: Text('Descartar',
                style: TextStyle(color: Colors.red.shade700)),
          ),
          TextButton(
            onPressed: () => Navigator.of(ctx).pop('continuar'),
            child: Text('Continuar editando',
                style: TextStyle(color: colors.textSecondary)),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: colors.primary,
              foregroundColor: colors.primaryForeground,
            ),
            onPressed: () => Navigator.of(ctx).pop('salvar'),
            child: const Text('Salvar e Fechar'),
          ),
        ],
      ),
    );

    if (resultado == 'descartar') {
      return true;
    } else if (resultado == 'salvar') {
      await _salvarAnalise(fecharAposSalvar: false);
      return true;
    }

    return false;
  }

  void _alternarSelecaoNotaAtual() {
    setState(() {
      if (_notasSelecionadas.contains(_notaAtual.id)) {
        _notasSelecionadas.remove(_notaAtual.id);
      } else {
        _notasSelecionadas.add(_notaAtual.id);
      }
    });
    widget.onNotasSelecionadasMudou?.call(_notasSelecionadas);
  }

  void _limparSelecaoNotas() {
    setState(() {
      _notasSelecionadas.clear();
    });
    widget.onNotasSelecionadasMudou?.call(_notasSelecionadas);
  }

  List<NotaSAP> _obterNotasSelecionadasObjetos() {
    if (_notasSelecionadas.isEmpty) {
      return [_notaAtual];
    }
    final lista =
        _listaNotas.where((n) => _notasSelecionadas.contains(n.id)).toList();
    if (lista.isEmpty && _notasSelecionadas.contains(_notaAtual.id)) {
      lista.add(_notaAtual);
    }
    return lista.isNotEmpty ? lista : [_notaAtual];
  }

  void _aoClicarProgramar() {
    final colors = context.tfColors;
    final typography = context.tfTypography;
    final semAnalise = _analise == null;
    final qtdSelecionadas = _notasSelecionadas.length;
    final temMultiplas = qtdSelecionadas > 1;
    final notasParaProgramar = _obterNotasSelecionadasObjetos();
    final notaPrincipal = notasParaProgramar.first;

    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: colors.surface,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: Row(
          children: [
            Icon(Icons.event_available, color: colors.primary, size: 24),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                temMultiplas
                    ? 'Programação de $qtdSelecionadas Notas SAP'
                    : 'Programação da Nota SAP',
                style:
                    typography.sectionTitle.copyWith(color: colors.textPrimary),
              ),
            ),
          ],
        ),
        content: SizedBox(
          width: 480,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (semAnalise && !temMultiplas) ...[
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: Colors.amber.withAlpha(30),
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: Colors.amber.withAlpha(90)),
                  ),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Icon(Icons.info_outline,
                          color: Colors.amber, size: 20),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          'Esta Nota SAP ainda não possui análise técnica prévia. A análise é opcional e você pode prosseguir normalmente.',
                          style: typography.bodyMedium.copyWith(
                              fontSize: 12, color: colors.textPrimary),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 16),
              ],
              Text(
                temMultiplas
                    ? 'Você selecionou $qtdSelecionadas notas para programar em conjunto. Como deseja prosseguir?'
                    : 'Como você deseja programar esta Nota SAP?',
                style: typography.bodyMedium.copyWith(
                  fontWeight: FontWeight.w600,
                  color: colors.textPrimary,
                ),
              ),
              const SizedBox(height: 16),

              // Opção 1: Criar Nova Tarefa
              InkWell(
                onTap: () {
                  Navigator.of(ctx).pop();
                  Navigator.of(context).pop();
                  if (temMultiplas &&
                      widget.onProgramarMultiplasNotas != null) {
                    widget.onProgramarMultiplasNotas!(notasParaProgramar);
                  } else if (widget.onProgramarTarefaComNota != null) {
                    widget.onProgramarTarefaComNota!(notaPrincipal);
                  } else {
                    widget.onProgramarTarefa?.call();
                  }
                },
                borderRadius: BorderRadius.circular(10),
                child: Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    border: Border.all(color: colors.borderDefault),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.all(8),
                        decoration: BoxDecoration(
                          color: colors.primary.withAlpha(25),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Icon(Icons.add_task,
                            color: colors.primary, size: 22),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              temMultiplas
                                  ? 'Criar Nova Tarefa ($qtdSelecionadas notas)'
                                  : 'Criar Nova Tarefa',
                              style: typography.bodyMedium.copyWith(
                                fontWeight: FontWeight.bold,
                                color: colors.textPrimary,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              temMultiplas
                                  ? 'Abre o formulário para criar uma tarefa vinculando as $qtdSelecionadas notas selecionadas.'
                                  : 'Abre o formulário para criar uma tarefa vinculando as notas do grupo.',
                              style: typography.caption
                                  .copyWith(color: colors.textSecondary),
                            ),
                          ],
                        ),
                      ),
                      Icon(Icons.chevron_right, color: colors.textSecondary),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 12),

              // Opção 2: Vincular a Tarefa Existente
              InkWell(
                onTap: () {
                  Navigator.of(ctx).pop();
                  Navigator.of(context).pop();
                  if (temMultiplas &&
                      widget.onVincularMultiplasNotas != null) {
                    widget.onVincularMultiplasNotas!(notasParaProgramar);
                  } else if (widget.onVincularTarefaExistenteComNota != null) {
                    widget.onVincularTarefaExistenteComNota!(notaPrincipal);
                  } else if (widget.onVincularTarefaExistente != null) {
                    widget.onVincularTarefaExistente!.call();
                  } else if (widget.onProgramarTarefaComNota != null) {
                    widget.onProgramarTarefaComNota!(notaPrincipal);
                  } else {
                    widget.onProgramarTarefa?.call();
                  }
                },
                borderRadius: BorderRadius.circular(10),
                child: Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    border: Border.all(color: colors.borderDefault),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.all(8),
                        decoration: BoxDecoration(
                          color: Colors.blue.withAlpha(25),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: const Icon(Icons.link,
                            color: Colors.blue, size: 22),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              temMultiplas
                                  ? 'Vincular a Tarefa Existente ($qtdSelecionadas notas)'
                                  : 'Vincular a Tarefa Existente',
                              style: typography.bodyMedium.copyWith(
                                fontWeight: FontWeight.bold,
                                color: colors.textPrimary,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              temMultiplas
                                  ? 'Adiciona as $qtdSelecionadas notas selecionadas a uma tarefa já cadastrada no sistema.'
                                  : 'Adiciona esta nota a uma tarefa já cadastrada no sistema.',
                              style: typography.caption
                                  .copyWith(color: colors.textSecondary),
                            ),
                          ],
                        ),
                      ),
                      Icon(Icons.chevron_right, color: colors.textSecondary),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child:
                Text('Cancelar', style: TextStyle(color: colors.textSecondary)),
          ),
        ],
      ),
    );
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  Future<void> _exportarPdfDaNota({required bool compartilhar}) async {
    if (_exportandoPdfNota) return;
    final nota = _notaAtual;
    final pedido = ++_pdfExportSeq;
    bool vigente() =>
        mounted && pedido == _pdfExportSeq && _notaAtual.id == nota.id;

    setState(() {
      _exportandoPdfNota = true;
      _compartilhandoPdfNota = compartilhar;
    });

    try {
      List<NotaSapAnexo> anexos = const [];
      try {
        anexos = await _service.listarAnexos(nota.id);
      } catch (_) {}
      if (!vigente()) return;

      final historico = await (widget.historicoService ??
              NotaHistoricoTecnicoService())
          .buscarHistoricoDaSalaParaPdf(nota);
      if (!vigente()) return;

      NotaSapPdfComposicaoResumo? resumoPdf;
      final gerador = widget.pdfExportService ??
          NotaSapPdfExportService(
            lerAnexo: _service.lerBytesAnexo,
            listarAnexosPorNotas: _service.listarAnexosPorNotas,
            onResumoComposicao: (r) => resumoPdf = r,
          );
      final agora = DateTime.now();
      final numero = nota.nota.replaceAll(RegExp(r'[^A-Za-z0-9_-]'), '_');
      final nome =
          'nota_sap_${numero}_${DateFormat('yyyyMMdd_HHmm').format(agora)}';
      final bytes = await gerador.gerarPdfNotaComHistorico(
        notaAtual: nota,
        historicoSala: historico,
        anexosNotaAtual: anexos,
        geradoEm: agora,
      );
      if (!vigente()) return;

      final shareService = widget.pdfShareService ??
          PdfShareService(exportBytesFn: widget.exportBytesFn);
      final companionFiles = [
        for (final m in resumoPdf?.midiasComplementares ??
            const <NotaSapMidiaComplementar>[])
          PdfShareCompanionFile(
            bytes: m.bytes,
            filename: m.filename,
            mimeType: m.mimeType,
            label: m.label,
          ),
      ];
      final sharePayload = PdfSharePayload(
        bytes: bytes,
        filename: '$nome.pdf',
        title: 'Nota SAP ${nota.nota}',
        subject: 'Relatório PDF - Nota SAP ${nota.nota}',
        summary: PdfShareService.buildNotaSapSummary(
          nota: nota,
          filename: '$nome.pdf',
          anexosCount: resumoPdf?.anexosNotaAtualTotal ?? anexos.length,
          historicoCount: historico.notas.length,
          anexosHistoricoCount: resumoPdf?.anexosHistoricoTotal ?? 0,
          videosCount: resumoPdf?.videosTotal ?? 0,
        ),
        companionFiles: companionFiles,
      );

      setState(() => _exportandoPdfNota = false);
      if (!mounted) return;

      if (compartilhar) {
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
        filename: '$nome.pdf',
        mimeType: 'application/pdf',
        subject: 'Nota SAP ${nota.nota}',
      );
      if (!mounted || !vigente()) return;

      if (resultado.success) {
        await FileExportHelper.showExportSuccessDialog(
          context,
          resultado,
          formatName: 'PDF',
          pdfSharePayload: sharePayload,
          pdfShareService: shareService,
        );
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              resultado.errorMessage ??
                  'Não foi possível exportar o PDF da Nota SAP.',
            ),
            backgroundColor: Colors.red,
          ),
        );
      }
    } catch (e) {
      if (mounted && vigente()) {
        setState(() => _exportandoPdfNota = false);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Erro ao gerar PDF da Nota SAP: $e'),
            backgroundColor: Colors.red,
          ),
        );
      }
    } finally {
      if (mounted && pedido == _pdfExportSeq && _exportandoPdfNota) {
        setState(() => _exportandoPdfNota = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return NotaAnaliseWorkspacePresentation(
      notaAtual: _notaAtual,
      indiceAtual: _indiceAtual,
      totalNotas: _listaNotas.length,
      currentStatus: _currentStatus,
      readOnly: widget.readOnly,
      hasUnsavedChanges: _hasUnsavedChanges,
      isSavingAnalise: _isSavingAnalise,
      tagsDaNota: _tagsDaNota,
      carregandoTags: _carregandoTags,
      notasSelecionadas: _notasSelecionadas,
      tarefasProgramadas: _tarefasProgramadasDaNota,
      tabController: _tabController,
      initialTab: widget.initialTab,
      onNavegarAnterior: () => _navegarParaIndice(_indiceAtual - 1),
      onNavegarProxima: () => _navegarParaIndice(_indiceAtual + 1),
      onTentarFechar: _tentarFechar,
      onSalvarAnalise: () => _salvarAnalise(),
      onAlternarSelecaoNotaAtual: _alternarSelecaoNotaAtual,
      onLimparSelecaoNotas: _limparSelecaoNotas,
      onProgramar: _aoClicarProgramar,
      onAbrirTarefa: _abrirTarefaVinculada,
      onAdicionarTag: _adicionarTag,
      onRemoverTag: _removerTag,
      onExportarPdf: () => _exportarPdfDaNota(compartilhar: false),
      onCompartilharPdf: () => _exportarPdfDaNota(compartilhar: true),
      isExportandoPdf: _exportandoPdfNota && !_compartilhandoPdfNota,
      isCompartilhandoPdf: _exportandoPdfNota && _compartilhandoPdfNota,
      tabViews: [
        NotaWorkspaceOverviewTab(
          key: ValueKey('tab_overview_${_notaAtual.id}'),
          nota: _notaAtual,
          tarefasProgramadas: _tarefasProgramadasDaNota,
          onAbrirTarefa: _abrirTarefaVinculada,
          onTagsChanged: () {
            _carregarTags();
            widget.onNotaMudou?.call(_notaAtual);
          },
        ),
        NotaWorkspaceAnalysisTab(
          key: _analysisTabKey,
          analiseInicial: _analise,
          notaSapId: _notaAtual.id,
          nota: _notaAtual,
          isReadOnly: widget.readOnly,
          service: _service,
          isLoading: _isLoadingAnalise,
          isSaving: _isSavingAnalise,
          onAbrirNotaHistorica: widget.readOnly
              ? null
              : (notaHistorica) {
                  NotaAnaliseWorkspace.abrir(
                    context,
                    nota: notaHistorica,
                    readOnly: true,
                  );
                },
          onDirtyChanged: (dirty) {
            if (mounted) setState(() => _hasUnsavedChanges = dirty);
          },
          onSalvar: (a) => _salvarAnalise(),
        ),
        NotaWorkspaceMaterialsTab(
          key: ValueKey('tab_materials_${_notaAtual.id}'),
          notaSapId: _notaAtual.id,
          analiseId: _analise?.id,
          service: _service,
        ),
        NotaWorkspaceAttachmentsTab(
          key: ValueKey('tab_attachments_${_notaAtual.id}'),
          notaSapId: _notaAtual.id,
          service: _service,
          nota: _notaAtual,
          onAbrirNotaHistorica: widget.readOnly
              ? null
              : (notaHistorica) {
                  NotaAnaliseWorkspace.abrir(
                    context,
                    nota: notaHistorica,
                    readOnly: true,
                  );
                },
        ),
        NotaWorkspaceDiscussionTab(
          key: ValueKey('tab_discussion_${_notaAtual.id}'),
          notaSapId: _notaAtual.id,
          service: _service,
        ),
        NotaSapSimilaridadePanel(
          key: ValueKey('tab_similarity_${_notaAtual.id}'),
          nota: _notaAtual,
          service: widget.similaridadeService,
          grupoService: widget.grupoService,
          historicoService: widget.historicoService,
          analiseService: _service,
          dadosIniciais: widget.dadosSimilaridadeIniciais,
          onAbrirNotaHistorica: widget.readOnly
              ? null
              : (notaHistorica) {
                  NotaAnaliseWorkspace.abrir(
                    context,
                    nota: notaHistorica,
                    readOnly: true,
                  );
                },
        ),
        NotaWorkspaceGruposTab(
          key: ValueKey('tab_grupos_${_notaAtual.id}'),
          nota: _notaAtual,
        ),
      ],
    );
  }

  // ---------------------------------------------------------------------------
  // GESTÃO PERSISTENTE DE TAGS EM TODAS AS ABAS DO WORKSPACE
  // ---------------------------------------------------------------------------

  Future<void> _carregarTags() async {
    if (!mounted) return;
    setState(() => _carregandoTags = true);
    try {
      final tags = await _tagService.listarTagsDaNota(_notaAtual.id);
      if (mounted) {
        setState(() {
          _tagsDaNota = tags;
          _carregandoTags = false;
        });
      }
    } catch (e) {
      if (mounted) setState(() => _carregandoTags = false);
    }
  }

  Future<void> _adicionarTag() async {
    final tagEscolhida = await NotaSapTagSelectorDialog.show(
      context,
      notaSapId: _notaAtual.id,
      tagsAtuaisDaNota: _tagsDaNota,
      tagService: _tagService,
    );

    if (!mounted || tagEscolhida == null || tagEscolhida.id == null) return;

    final user = AuthServiceSimples().currentUser;
    if (user == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Nenhum usuário logado para vincular a tag.'),
          backgroundColor: Colors.orange,
        ),
      );
      return;
    }

    try {
      await _tagService.vincularTag(
        notaSapId: _notaAtual.id,
        tagId: tagEscolhida.id!,
        usuario: user,
      );

      await _carregarTags();
      widget.onNotaMudou?.call(_notaAtual);

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Tag "${tagEscolhida.nome}" vinculada à nota.'),
            backgroundColor: Colors.green,
            duration: const Duration(seconds: 2),
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Erro ao vincular tag: $e'),
            backgroundColor: Colors.red,
          ),
        );
      }
    }
  }

  Future<void> _removerTag(NotaSapTag tag) async {
    if (tag.id == null) return;

    final confirmar = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Remover Tag'),
        content: Text('Deseja desvincular a tag "${tag.nome}" desta nota?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Cancelar'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.redAccent,
              foregroundColor: Colors.white,
            ),
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Remover'),
          ),
        ],
      ),
    );

    if (confirmar != true) return;

    try {
      await _tagService.desvincularTag(
        notaSapId: _notaAtual.id,
        tagId: tag.id!,
      );

      await _carregarTags();
      widget.onNotaMudou?.call(_notaAtual);

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Tag "${tag.nome}" removida da nota.'),
            duration: const Duration(seconds: 2),
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Erro ao remover tag: $e'),
            backgroundColor: Colors.red,
          ),
        );
      }
    }
  }
}

class _WorkspaceTabSpec {
  final IconData icon;
  final String label;

  const _WorkspaceTabSpec({
    required this.icon,
    required this.label,
  });
}

const List<_WorkspaceTabSpec> _kWorkspaceTabs = [
  _WorkspaceTabSpec(
    icon: Icons.description_outlined,
    label: 'Visão Geral',
  ),
  _WorkspaceTabSpec(
    icon: Icons.psychology_outlined,
    label: 'Análise Técnica',
  ),
  _WorkspaceTabSpec(
    icon: Icons.inventory_2_outlined,
    label: 'Materiais',
  ),
  _WorkspaceTabSpec(
    icon: Icons.attach_file_outlined,
    label: 'Anexos',
  ),
  _WorkspaceTabSpec(
    icon: Icons.forum_outlined,
    label: 'Discussão Técnica',
  ),
  _WorkspaceTabSpec(
    icon: Icons.history_edu_outlined,
    label: 'Similaridade & Histórico',
  ),
  _WorkspaceTabSpec(
    icon: Icons.hub_outlined,
    label: 'Vínculo & Previsão',
  ),
];

/// Ponto de apresentação do shell do Workspace de Notas SAP (cabeçalho, abas
/// principais, barras persistentes, TabBarView e rodapé), chamado diretamente
/// por [NotaAnaliseWorkspace] e reutilizável em testes sem instanciar Supabase.
class NotaAnaliseWorkspacePresentation extends StatefulWidget {
  final NotaSAP notaAtual;
  final int indiceAtual;
  final int totalNotas;
  final NotaAnaliseStatus currentStatus;
  final bool readOnly;
  final bool hasUnsavedChanges;
  final bool isSavingAnalise;
  final List<NotaSapTag> tagsDaNota;
  final bool carregandoTags;
  final Set<String> notasSelecionadas;
  final List<Map<String, dynamic>> tarefasProgramadas;
  final TabController? tabController;
  final int initialTab;
  final List<Widget> tabViews;
  final VoidCallback? onNavegarAnterior;
  final VoidCallback? onNavegarProxima;
  final Future<bool> Function()? onTentarFechar;
  final VoidCallback? onSalvarAnalise;
  final VoidCallback? onAlternarSelecaoNotaAtual;
  final VoidCallback? onLimparSelecaoNotas;
  final VoidCallback? onProgramar;
  final FutureOr<void> Function(String taskId)? onAbrirTarefa;
  final VoidCallback? onAdicionarTag;
  final ValueChanged<NotaSapTag>? onRemoverTag;
  final VoidCallback? onExportarPdf;
  final VoidCallback? onCompartilharPdf;
  final bool isExportandoPdf;
  final bool isCompartilhandoPdf;

  const NotaAnaliseWorkspacePresentation({
    super.key,
    required this.notaAtual,
    this.indiceAtual = 0,
    this.totalNotas = 1,
    this.currentStatus = NotaAnaliseStatus.naoIniciada,
    this.readOnly = false,
    this.hasUnsavedChanges = false,
    this.isSavingAnalise = false,
    this.tagsDaNota = const [],
    this.carregandoTags = false,
    this.notasSelecionadas = const {},
    this.tarefasProgramadas = const [],
    this.tabController,
    this.initialTab = 0,
    required this.tabViews,
    this.onNavegarAnterior,
    this.onNavegarProxima,
    this.onTentarFechar,
    this.onSalvarAnalise,
    this.onAlternarSelecaoNotaAtual,
    this.onLimparSelecaoNotas,
    this.onProgramar,
    this.onAbrirTarefa,
    this.onAdicionarTag,
    this.onRemoverTag,
    this.onExportarPdf,
    this.onCompartilharPdf,
    this.isExportandoPdf = false,
    this.isCompartilhandoPdf = false,
  }) : assert(tabViews.length == 7);

  @override
  State<NotaAnaliseWorkspacePresentation> createState() =>
      _NotaAnaliseWorkspacePresentationState();
}

class _NotaAnaliseWorkspacePresentationState
    extends State<NotaAnaliseWorkspacePresentation>
    with SingleTickerProviderStateMixin {
  TabController? _ownedTabController;
  final GlobalKey<NestedScrollViewState> _nestedScrollKey =
      GlobalKey<NestedScrollViewState>();
  final FocusNode _tabBodyFocusNode = FocusNode(
    debugLabel: 'NotaWorkspaceTabBodyFocus',
  );
  bool _contextoCompactoExpandido = false;
  double _ultimoViewInsetsBottom = 0.0;

  TabController get _effectiveTabController =>
      widget.tabController ?? _ownedTabController!;

  bool get _temNavegacao => widget.totalNotas > 1;
  bool get _temAnterior => widget.indiceAtual > 0;
  bool get _temProxima => widget.indiceAtual < widget.totalNotas - 1;
  bool get _notaAtualEstaSelecionada =>
      widget.notasSelecionadas.contains(widget.notaAtual.id);

  void _onOwnedTabChanged() {
    if (mounted) setState(() {});
  }

  @override
  void initState() {
    super.initState();
    if (widget.tabController == null) {
      _ownedTabController = TabController(
        length: _kWorkspaceTabs.length,
        vsync: this,
        initialIndex: widget.initialTab.clamp(0, _kWorkspaceTabs.length - 1),
      );
      _ownedTabController!.addListener(_onOwnedTabChanged);
    }
  }

  @override
  void didUpdateWidget(covariant NotaAnaliseWorkspacePresentation oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.tabController != widget.tabController) {
      if (widget.tabController != null) {
        _ownedTabController?.removeListener(_onOwnedTabChanged);
        _ownedTabController?.dispose();
        _ownedTabController = null;
      } else if (_ownedTabController == null) {
        _ownedTabController = TabController(
          length: _kWorkspaceTabs.length,
          vsync: this,
          initialIndex: widget.initialTab.clamp(0, _kWorkspaceTabs.length - 1),
        );
        _ownedTabController!.addListener(_onOwnedTabChanged);
      }
    }
  }

  @override
  void dispose() {
    _tabBodyFocusNode.dispose();
    _ownedTabController?.removeListener(_onOwnedTabChanged);
    _ownedTabController?.dispose();
    super.dispose();
  }

  Future<bool> _tentarFechar() async {
    if (widget.onTentarFechar != null) {
      return widget.onTentarFechar!();
    }
    return widget.readOnly || !widget.hasUnsavedChanges;
  }

  Color _getStatusColor(NotaAnaliseStatus s) {
    switch (s) {
      case NotaAnaliseStatus.naoIniciada:
        return Colors.grey.shade600;
      case NotaAnaliseStatus.emAnalise:
        return Colors.blue.shade600;
      case NotaAnaliseStatus.concluida:
        return Colors.green.shade600;
      case NotaAnaliseStatus.aguardandoInformacao:
        return Colors.orange.shade700;
      case NotaAnaliseStatus.cancelada:
        return Colors.red.shade600;
    }
  }

  String _buildInfoDataCabecalho() {
    final notaAtual = widget.notaAtual;
    if (notaAtual.estaConcluida && notaAtual.dataConclusao != null) {
      final dt = notaAtual.dataConclusao!;
      final dia = dt.day.toString().padLeft(2, '0');
      final mes = dt.month.toString().padLeft(2, '0');
      return ' • Concluída em: $dia/$mes/${dt.year}';
    } else if (notaAtual.criadoEm != null) {
      final dt = notaAtual.criadoEm!;
      final dia = dt.day.toString().padLeft(2, '0');
      final mes = dt.month.toString().padLeft(2, '0');
      return ' • Criada em: $dia/$mes/${dt.year}';
    }
    return '';
  }

  /// Monta o texto de Local e Sala que antecede a descrição da Nota SAP no cabeçalho
  String _buildPrefixoLocalESala() {
    final notaAtual = widget.notaAtual;
    final partes = <String>[];
    final local = (notaAtual.local ?? notaAtual.localInstalacao ?? '').trim();
    final sala = (notaAtual.sala ?? '').trim();

    if (local.isNotEmpty) partes.add(local);
    if (sala.isNotEmpty) partes.add('Sala: $sala');

    return partes.join(' • ');
  }

  /// Retorna o texto completo (Local, Sala e Descrição) para tooltip
  String _buildTextoCompletoNota() {
    final prefixo = _buildPrefixoLocalESala();
    final desc = (widget.notaAtual.descricao ?? '').trim();
    if (prefixo.isNotEmpty && desc.isNotEmpty) {
      return '$prefixo — $desc';
    } else if (prefixo.isNotEmpty) {
      return prefixo;
    }
    return desc;
  }

  String _buildResumoMetadadosCabecalho() {
    final notaAtual = widget.notaAtual;
    return '${notaAtual.localInstalacao ?? notaAtual.local ?? 'Local não inf.'}${notaAtual.sala != null && notaAtual.sala!.trim().isNotEmpty ? ' • Sala: ${notaAtual.sala!.trim()}' : ''} • ${notaAtual.equipamento ?? 'Sem equip.'} • Prioridade: ${notaAtual.textPrioridade ?? 'Normal'}${notaAtual.statusSistema != null && notaAtual.statusSistema!.trim().isNotEmpty ? ' • Sis: ${notaAtual.statusSistema!.trim()}' : ''}${notaAtual.statusUsuario != null && notaAtual.statusUsuario!.trim().isNotEmpty ? ' • Usu: ${notaAtual.statusUsuario!.trim()}' : ''}${_buildInfoDataCabecalho()}';
  }

  void _copiarNumeroNota(BuildContext context) {
    Clipboard.setData(ClipboardData(text: widget.notaAtual.nota));
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('Nota copiada!'),
        duration: Duration(seconds: 1),
      ),
    );
  }

  List<Map<String, dynamic>> _extractHeaderScheduledTasks() {
    final result = <Map<String, dynamic>>[];
    final seenTaskIds = <String>{};

    for (final entry in widget.tarefasProgramadas) {
      final rawTask = entry['tarefa'];
      final map = rawTask is Map
          ? rawTask.map((k, v) => MapEntry(k.toString(), v))
          : entry;
      final id = (map['id'] ?? entry['task_id'] ?? '').toString().trim();
      final nome = (map['tarefa'] ?? '').toString().trim();
      if (id.isEmpty && nome.isEmpty) continue;
      if (id.isNotEmpty && !seenTaskIds.add(id)) continue;
      result.add(map);
    }

    if (result.isEmpty &&
        widget.notaAtual.tarefaId != null &&
        widget.notaAtual.tarefaId!.trim().isNotEmpty) {
      result.add({
        'id': widget.notaAtual.tarefaId!.trim(),
        'tarefa':
            widget.notaAtual.tarefaNome ?? widget.notaAtual.tarefaId!.trim(),
        'status': widget.notaAtual.tarefaStatus ?? '',
      });
    }
    return result;
  }

  String _formatHeaderTaskShortDate(dynamic raw, {bool includeYear = false}) {
    if (raw == null) return '';
    final dt = raw is DateTime ? raw : DateTime.tryParse(raw.toString());
    if (dt == null) return '';
    final d = dt.day.toString().padLeft(2, '0');
    final m = dt.month.toString().padLeft(2, '0');
    return includeYear ? '$d/$m/${dt.year}' : '$d/$m';
  }

  void _mostrarDialogTarefasProgramadas(
    BuildContext context,
    List<Map<String, dynamic>> tarefas,
  ) {
    final colors = context.tfColors;
    final typography = context.tfTypography;
    final spacing = context.tfSpacing;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final accentGreen =
        isDark ? const Color(0xFF4ADE80) : TFPrimitiveColors.green700;

    showDialog<void>(
      context: context,
      builder: (dlgCtx) => Dialog(
        backgroundColor: colors.surface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(TFRadius.r12),
        ),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 560),
          child: Padding(
            padding: EdgeInsets.all(spacing.lg),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    Icon(
                      Icons.event_available_rounded,
                      color: accentGreen,
                      size: 20,
                    ),
                    SizedBox(width: spacing.sm),
                    Expanded(
                      child: Text(
                        tarefas.length == 1
                            ? 'Tarefa Programada — Nota ${widget.notaAtual.nota}'
                            : 'Tarefas Programadas (${tarefas.length}) — Nota ${widget.notaAtual.nota}',
                        style: typography.sectionTitle.copyWith(
                          color: colors.textPrimary,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                    IconButton(
                      icon: Icon(Icons.close, color: colors.textSecondary),
                      tooltip: 'Fechar',
                      onPressed: () => Navigator.of(dlgCtx).pop(),
                    ),
                  ],
                ),
                SizedBox(height: spacing.md),
                Flexible(
                  child: SingleChildScrollView(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        for (var i = 0; i < tarefas.length; i++) ...[
                          if (i > 0) SizedBox(height: spacing.sm),
                          Builder(
                            builder: (_) {
                              final t = tarefas[i];
                              final taskId =
                                  (t['id'] ?? '').toString().trim();
                              final canOpenTask = taskId.isNotEmpty &&
                                  widget.onAbrirTarefa != null;
                              final titulo = (t['tarefa'] ??
                                      t['id'] ??
                                      'Tarefa sem título')
                                  .toString()
                                  .trim();
                              final status =
                                  (t['status'] ?? '').toString().trim();
                              final local =
                                  (t['local'] ?? '').toString().trim();
                              final ini = _formatHeaderTaskShortDate(
                                t['data_inicio'],
                                includeYear: true,
                              );
                              final fim = _formatHeaderTaskShortDate(
                                t['data_fim'],
                                includeYear: true,
                              );
                              final periodo = ini.isNotEmpty && fim.isNotEmpty
                                  ? (ini == fim ? ini : '$ini a $fim')
                                  : (ini.isNotEmpty ? ini : fim);
                              final equipes = (t['lista_equipes'] is List)
                                  ? (t['lista_equipes'] as List)
                                      .map((e) => e.toString().trim())
                                      .where((e) => e.isNotEmpty)
                                      .join(', ')
                                  : '';
                              final executores = (t['lista_executores'] is List)
                                  ? (t['lista_executores'] as List)
                                      .map((e) => e.toString().trim())
                                      .where((e) => e.isNotEmpty)
                                      .join(', ')
                                  : '';

                              return Container(
                                padding: EdgeInsets.all(spacing.md),
                                decoration: BoxDecoration(
                                  color: colors.surfaceSecondary,
                                  borderRadius:
                                      BorderRadius.circular(TFRadius.r8),
                                  border:
                                      Border.all(color: colors.borderDefault),
                                ),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Row(
                                      children: [
                                        Expanded(
                                          child: Text(
                                            titulo,
                                            style:
                                                typography.bodyMedium.copyWith(
                                              color: colors.textPrimary,
                                              fontWeight: FontWeight.w700,
                                            ),
                                          ),
                                        ),
                                        if (status.isNotEmpty)
                                          Container(
                                            padding: const EdgeInsets.symmetric(
                                              horizontal: 8,
                                              vertical: 2,
                                            ),
                                            decoration: BoxDecoration(
                                              color: accentGreen.withValues(
                                                alpha: 0.14,
                                              ),
                                              borderRadius:
                                                  BorderRadius.circular(6),
                                            ),
                                            child: Text(
                                              status,
                                              style: TextStyle(
                                                color: accentGreen,
                                                fontSize: 11,
                                                fontWeight: FontWeight.w700,
                                              ),
                                            ),
                                          ),
                                        if (canOpenTask) ...[
                                          SizedBox(width: spacing.xs),
                                          ElevatedButton.icon(
                                            key: ValueKey(
                                              'nota_header_modal_ir_para_tarefa_$taskId',
                                            ),
                                            onPressed: () {
                                              Navigator.of(dlgCtx).pop();
                                              widget.onAbrirTarefa?.call(taskId);
                                            },
                                            icon: const Icon(
                                              Icons.open_in_new_rounded,
                                              size: 14,
                                            ),
                                            label: const Text('Ir para Tarefa'),
                                            style: ElevatedButton.styleFrom(
                                              backgroundColor: isDark
                                                  ? TFPrimitiveColors.blue700
                                                  : TFPrimitiveColors.navy800,
                                              foregroundColor: Colors.white,
                                              elevation: 0,
                                              visualDensity:
                                                  VisualDensity.compact,
                                              padding:
                                                  const EdgeInsets.symmetric(
                                                horizontal: 10,
                                                vertical: 6,
                                              ),
                                              textStyle: const TextStyle(
                                                fontSize: 12,
                                                fontWeight: FontWeight.w600,
                                              ),
                                            ),
                                          ),
                                        ],
                                      ],
                                    ),
                                    if (periodo.isNotEmpty) ...[
                                      const SizedBox(height: 6),
                                      Text(
                                        'Período: $periodo',
                                        style: typography.caption.copyWith(
                                          color: colors.textPrimary,
                                          fontWeight: FontWeight.w600,
                                        ),
                                      ),
                                    ],
                                    if (local.isNotEmpty) ...[
                                      const SizedBox(height: 2),
                                      Text(
                                        'Local: $local',
                                        style: typography.caption.copyWith(
                                          color: colors.textSecondary,
                                        ),
                                      ),
                                    ],
                                    if (equipes.isNotEmpty) ...[
                                      const SizedBox(height: 2),
                                      Text(
                                        'Equipe: $equipes',
                                        style: typography.caption.copyWith(
                                          color: colors.textSecondary,
                                        ),
                                      ),
                                    ],
                                    if (executores.isNotEmpty) ...[
                                      const SizedBox(height: 2),
                                      Text(
                                        'Executores: $executores',
                                        style: typography.caption.copyWith(
                                          color: colors.textSecondary,
                                        ),
                                      ),
                                    ],
                                  ],
                                ),
                              );
                            },
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
                SizedBox(height: spacing.md),
                Align(
                  alignment: Alignment.centerRight,
                  child: ElevatedButton(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: isDark
                          ? TFPrimitiveColors.blue700
                          : TFPrimitiveColors.navy800,
                      foregroundColor: Colors.white,
                    ),
                    onPressed: () => Navigator.of(dlgCtx).pop(),
                    child: const Text('Fechar'),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildProgramadaHeaderBadge(
    BuildContext context, {
    required bool allowWrap,
  }) {
    final tarefas = _extractHeaderScheduledTasks();
    if (tarefas.isEmpty) return const SizedBox.shrink();

    final isDark = Theme.of(context).brightness == Brightness.dark;
    final bg = isDark
        ? TFPrimitiveColors.green500.withValues(alpha: 0.16)
        : TFPrimitiveColors.green50;
    final border = isDark
        ? TFPrimitiveColors.green500.withValues(alpha: 0.45)
        : TFPrimitiveColors.green600;
    final fg = isDark ? const Color(0xFF4ADE80) : TFPrimitiveColors.green700;

    final first = tarefas.first;
    final titulo = (first['tarefa'] ?? first['id'] ?? 'Tarefa')
        .toString()
        .trim();
    final status = (first['status'] ?? '').toString().trim();
    final ini = _formatHeaderTaskShortDate(first['data_inicio']);
    final fim = _formatHeaderTaskShortDate(first['data_fim']);
    final periodo = ini.isNotEmpty && fim.isNotEmpty
        ? (ini == fim ? ini : '$ini a $fim')
        : (ini.isNotEmpty ? ini : fim);

    final metaParts = <String>[
      if (periodo.isNotEmpty) periodo,
      if (status.isNotEmpty) status,
    ];
    final metaSuffix =
        metaParts.isNotEmpty ? ' (${metaParts.join(" · ")})' : '';
    final label = tarefas.length == 1
        ? 'Programada: $titulo$metaSuffix'
        : 'Programada (${tarefas.length}): $titulo +${tarefas.length - 1}';

    final tooltipLines = <String>[
      for (final t in tarefas)
        '• ${(t['tarefa'] ?? t['id'] ?? 'Tarefa').toString().trim()}'
            '${(t['status'] ?? '').toString().trim().isNotEmpty ? ' [${t['status']}]' : ''}',
      'Clique para ver os detalhes da tarefa programada',
    ];

    return Tooltip(
      message: tooltipLines.join('\n'),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          key: const ValueKey('nota_workspace_header_programada_badge'),
          borderRadius: BorderRadius.circular(TFRadius.r8),
          onTap: () => _mostrarDialogTarefasProgramadas(context, tarefas),
          child: ConstrainedBox(
            constraints: BoxConstraints(
              maxWidth: allowWrap ? 320 : 380,
            ),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
              decoration: BoxDecoration(
                color: bg,
                borderRadius: BorderRadius.circular(TFRadius.r8),
                border: Border.all(color: border),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(Icons.event_available_rounded, size: 13, color: fg),
                  const SizedBox(width: 4),
                  Flexible(
                    child: Text(
                      label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 11,
                        color: fg,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildIrParaTarefaHeaderButton(BuildContext context) {
    final tarefas = _extractHeaderScheduledTasks();
    if (tarefas.isEmpty || widget.onAbrirTarefa == null) {
      return const SizedBox.shrink();
    }
    final firstId = (tarefas.first['id'] ?? '').toString().trim();
    if (tarefas.length == 1 && firstId.isEmpty) {
      return const SizedBox.shrink();
    }
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final bg = isDark ? TFPrimitiveColors.blue700 : TFPrimitiveColors.navy800;

    return Tooltip(
      message: tarefas.length == 1
          ? 'Abrir tarefa programada'
          : 'Escolher tarefa programada para abrir',
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          key: const ValueKey('nota_workspace_header_ir_para_tarefa_btn'),
          borderRadius: BorderRadius.circular(TFRadius.r8),
          onTap: () {
            if (tarefas.length == 1 && firstId.isNotEmpty) {
              widget.onAbrirTarefa!(firstId);
            } else {
              _mostrarDialogTarefasProgramadas(context, tarefas);
            }
          },
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3.5),
            decoration: BoxDecoration(
              color: bg,
              borderRadius: BorderRadius.circular(TFRadius.r8),
            ),
            child: const Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  Icons.open_in_new_rounded,
                  size: 12,
                  color: Colors.white,
                ),
                SizedBox(width: 4),
                Text(
                  'Ir para Tarefa',
                  style: TextStyle(
                    fontSize: 11,
                    color: Colors.white,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildStatusBadge({
    required Color backgroundColor,
    required Color borderColor,
    required Widget leading,
    required double gap,
    required String label,
    required TextStyle textStyle,
    bool allowWrap = false,
  }) {
    final textWidget = Text(
      label,
      style: textStyle,
      softWrap: allowWrap,
    );

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: backgroundColor,
        borderRadius: BorderRadius.circular(TFRadius.r8),
        border: Border.all(color: borderColor),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          leading,
          SizedBox(width: gap),
          if (allowWrap) Flexible(child: textWidget) else textWidget,
        ],
      ),
    );
  }

  /// Constrói os botões de navegação para a Nota Anterior e Nota Seguinte
  Widget _buildNavegacaoNotas(
    TFSemanticColors colors,
    TFTypography typography,
    TFSpacing spacing, {
    bool? isNarrowOverride,
    bool fullWidthCompact = false,
  }) {
    if (!_temNavegacao) return const SizedBox.shrink();

    if (fullWidthCompact) {
      return Container(
        decoration: BoxDecoration(
          color: colors.surfaceSecondary,
          borderRadius: BorderRadius.circular(TFRadius.r8),
          border: Border.all(color: colors.borderSubtle),
        ),
        child: Row(
          children: [
            Tooltip(
              message: _temAnterior
                  ? 'Nota Anterior (Alt+←)'
                  : 'Primeira nota da lista',
              child: Semantics(
                button: true,
                enabled: _temAnterior,
                label: _temAnterior
                    ? 'Nota Anterior'
                    : 'Primeira nota da lista',
                child: InkWell(
                  borderRadius: const BorderRadius.horizontal(
                    left: Radius.circular(TFRadius.r8),
                  ),
                  onTap: _temAnterior ? widget.onNavegarAnterior : null,
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(
                      minWidth: 44,
                      minHeight: 40,
                    ),
                    child: Padding(
                      padding: EdgeInsets.symmetric(
                        horizontal: spacing.sm,
                        vertical: spacing.xs,
                      ),
                      child: Icon(
                        Icons.chevron_left,
                        size: 20,
                        color: _temAnterior
                            ? colors.primary
                            : colors.textSecondary.withAlpha(90),
                      ),
                    ),
                  ),
                ),
              ),
            ),
            Container(
              height: 20,
              width: 1,
              color: colors.borderSubtle,
            ),
            Expanded(
              child: Padding(
                padding: EdgeInsets.symmetric(
                  horizontal: spacing.sm,
                  vertical: spacing.xs,
                ),
                child: Center(
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          '${widget.indiceAtual + 1}',
                          style: typography.caption.copyWith(
                            fontWeight: FontWeight.bold,
                            color: colors.primary,
                          ),
                        ),
                        Text(
                          ' / ${widget.totalNotas}',
                          style: typography.caption.copyWith(
                            color: colors.textSecondary,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
            Container(
              height: 20,
              width: 1,
              color: colors.borderSubtle,
            ),
            Tooltip(
              message: _temProxima
                  ? 'Próxima Nota (Alt+→)'
                  : 'Última nota da lista',
              child: Semantics(
                button: true,
                enabled: _temProxima,
                label: _temProxima
                    ? 'Próxima Nota'
                    : 'Última nota da lista',
                child: InkWell(
                  borderRadius: const BorderRadius.horizontal(
                    right: Radius.circular(TFRadius.r8),
                  ),
                  onTap: _temProxima ? widget.onNavegarProxima : null,
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(
                      minWidth: 44,
                      minHeight: 40,
                    ),
                    child: Padding(
                      padding: EdgeInsets.symmetric(
                        horizontal: spacing.sm,
                        vertical: spacing.xs,
                      ),
                      child: Icon(
                        Icons.chevron_right,
                        size: 20,
                        color: _temProxima
                            ? colors.primary
                            : colors.textSecondary.withAlpha(90),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      );
    }

    final isNarrow = isNarrowOverride ?? MediaQuery.of(context).size.width < 640;

    return Container(
      margin: const EdgeInsets.only(right: 6),
      decoration: BoxDecoration(
        color: colors.surfaceSecondary,
        borderRadius: BorderRadius.circular(TFRadius.r8),
        border: Border.all(color: colors.borderSubtle),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Tooltip(
            message: _temAnterior
                ? 'Nota Anterior (Alt+←)'
                : 'Primeira nota da lista',
            child: InkWell(
              borderRadius: const BorderRadius.horizontal(
                left: Radius.circular(TFRadius.r8),
              ),
              onTap: _temAnterior ? widget.onNavegarAnterior : null,
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      Icons.chevron_left,
                      size: 20,
                      color: _temAnterior
                          ? colors.primary
                          : colors.textSecondary.withAlpha(90),
                    ),
                    if (!isNarrow) ...[
                      const SizedBox(width: 2),
                      Text(
                        'Anterior',
                        style: typography.caption.copyWith(
                          fontSize: 12.0,
                          fontWeight: FontWeight.w600,
                          color: _temAnterior
                              ? colors.textPrimary
                              : colors.textSecondary.withAlpha(90),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ),
          Container(
            height: 18,
            width: 1,
            color: colors.borderSubtle,
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  '${widget.indiceAtual + 1}',
                  style: typography.caption.copyWith(
                    fontWeight: FontWeight.bold,
                    color: colors.primary,
                  ),
                ),
                Text(
                  ' / ${widget.totalNotas}',
                  style: typography.caption.copyWith(
                    color: colors.textSecondary,
                  ),
                ),
              ],
            ),
          ),
          Container(
            height: 18,
            width: 1,
            color: colors.borderSubtle,
          ),
          Tooltip(
            message: _temProxima
                ? 'Próxima Nota (Alt+→)'
                : 'Última nota da lista',
            child: InkWell(
              borderRadius: const BorderRadius.horizontal(
                right: Radius.circular(TFRadius.r8),
              ),
              onTap: _temProxima ? widget.onNavegarProxima : null,
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (!isNarrow) ...[
                      Text(
                        'Próxima',
                        style: typography.caption.copyWith(
                          fontSize: 12.0,
                          fontWeight: FontWeight.w600,
                          color: _temProxima
                              ? colors.textPrimary
                              : colors.textSecondary.withAlpha(90),
                        ),
                      ),
                      const SizedBox(width: 2),
                    ],
                    Icon(
                      Icons.chevron_right,
                      size: 20,
                      color: _temProxima
                          ? colors.primary
                          : colors.textSecondary.withAlpha(90),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildCabecalhoBadgesEstreito(
    TFSemanticColors colors,
    TFTypography typography,
    TFSpacing spacing, {
    required Color statusColor,
  }) {
    final notaAtual = widget.notaAtual;
    return Wrap(
      crossAxisAlignment: WrapCrossAlignment.center,
      spacing: spacing.xs,
      runSpacing: spacing.xs,
      children: [
        _buildStatusBadge(
          backgroundColor: statusColor.withAlpha(30),
          borderColor: statusColor.withAlpha(100),
          leading: Container(
            width: 6,
            height: 6,
            decoration: BoxDecoration(
              color: statusColor,
              shape: BoxShape.circle,
            ),
          ),
          gap: spacing.xs,
          label: widget.currentStatus.label,
          textStyle: typography.labelSmall.copyWith(
            color: statusColor,
            fontWeight: FontWeight.bold,
          ),
          allowWrap: true,
        ),
        if (notaAtual.statusSistema != null &&
            notaAtual.statusSistema!.trim().isNotEmpty)
          Builder(builder: (context) {
            final sis = notaAtual.statusSistema!.toUpperCase();
            final isConcluida = sis.contains('ENCE') ||
                sis.contains('ENTE') ||
                sis.contains('MSEN');
            final bg = isConcluida
                ? const Color(0xFFF0FDF4)
                : const Color(0xFFFFF7ED);
            final border = isConcluida
                ? const Color(0xFF86EFAC)
                : const Color(0xFFFDBA74);
            final textCol = isConcluida
                ? const Color(0xFF15803D)
                : const Color(0xFFC2410C);
            return _buildStatusBadge(
              backgroundColor: bg,
              borderColor: border,
              leading: Icon(
                Icons.settings_suggest_outlined,
                size: 12,
                color: textCol,
              ),
              gap: spacing.xs,
              label: 'Sis: ${notaAtual.statusSistema!.trim()}',
              textStyle: typography.labelSmall.copyWith(
                color: textCol,
                fontWeight: FontWeight.bold,
              ),
              allowWrap: true,
            );
          }),
        if (notaAtual.statusUsuario != null &&
            notaAtual.statusUsuario!.trim().isNotEmpty)
          _buildStatusBadge(
            backgroundColor: const Color(0xFFF5F3FF),
            borderColor: const Color(0xFFDDD6FE),
            leading: const Icon(
              Icons.person_outline_rounded,
              size: 12,
              color: Color(0xFF6D28D9),
            ),
            gap: spacing.xs,
            label: 'Usu: ${notaAtual.statusUsuario!.trim()}',
            textStyle: typography.labelSmall.copyWith(
              color: const Color(0xFF6D28D9),
              fontWeight: FontWeight.bold,
            ),
            allowWrap: true,
          ),
        if (widget.readOnly)
          _buildStatusBadge(
            backgroundColor: Colors.blueGrey.withAlpha(30),
            borderColor: Colors.blueGrey.withAlpha(100),
            leading: const Icon(
              Icons.visibility_outlined,
              size: 12,
              color: Colors.blueGrey,
            ),
            gap: spacing.xs,
            label: 'Modo Consulta',
            textStyle: typography.labelSmall.copyWith(
              color: Colors.blueGrey,
              fontWeight: FontWeight.bold,
            ),
            allowWrap: true,
          ),
        if (_extractHeaderScheduledTasks().isNotEmpty) ...[
          _buildProgramadaHeaderBadge(context, allowWrap: true),
          _buildIrParaTarefaHeaderButton(context),
        ],
      ],
    );
  }

  Widget _buildBotaoContextoCompacto(
    TFSemanticColors colors,
    TFTypography typography,
    TFSpacing spacing, {
    required Color statusColor,
  }) {
    final rotulo = _contextoCompactoExpandido
        ? 'Ocultar detalhes da nota'
        : 'Detalhes da nota';

    return Container(
      decoration: BoxDecoration(
        color: colors.surfaceSecondary,
        border: Border(
          bottom: BorderSide(color: colors.borderSubtle, width: 1),
        ),
      ),
      child: Semantics(
        button: true,
        expanded: _contextoCompactoExpandido,
        label: 'Detalhes, observações e tags da nota',
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            onTap: () {
              setState(() {
                _contextoCompactoExpandido = !_contextoCompactoExpandido;
              });
            },
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 44),
              child: Padding(
                padding: EdgeInsets.symmetric(
                  horizontal: spacing.md,
                  vertical: spacing.xs,
                ),
                child: Row(
                  children: [
                    Container(
                      width: 8,
                      height: 8,
                      decoration: BoxDecoration(
                        color: statusColor,
                        shape: BoxShape.circle,
                      ),
                    ),
                    SizedBox(width: spacing.xs),
                    Expanded(
                      child: Text(
                        rotulo,
                        softWrap: true,
                        style: typography.caption.copyWith(
                          color: colors.primary,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                    SizedBox(width: spacing.xs),
                    Icon(
                      _contextoCompactoExpandido
                          ? Icons.expand_less
                          : Icons.expand_more,
                      size: 18,
                      color: colors.primary,
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildContextoCompactoExpandido(
    TFSemanticColors colors,
    TFTypography typography,
    TFSpacing spacing, {
    required Color statusColor,
    required String prefixoLocalSala,
    required bool temDescricao,
  }) {
    final notaAtual = widget.notaAtual;
    return Container(
      decoration: BoxDecoration(
        color: colors.surface,
        border: Border(
          bottom: BorderSide(color: colors.borderSubtle, width: 1),
        ),
      ),
      padding: EdgeInsets.symmetric(
        horizontal: spacing.md,
        vertical: spacing.sm,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          _buildCabecalhoBadgesEstreito(
            colors,
            typography,
            spacing,
            statusColor: statusColor,
          ),
          if (temDescricao) ...[
            SizedBox(height: spacing.xs),
            Text.rich(
              TextSpan(
                children: [
                  if (prefixoLocalSala.isNotEmpty) ...[
                    TextSpan(
                      text: prefixoLocalSala,
                      style: typography.bodyMedium.copyWith(
                        color: colors.primary,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    if (notaAtual.descricao != null &&
                        notaAtual.descricao!.trim().isNotEmpty)
                      TextSpan(
                        text: ' — ',
                        style: typography.bodyMedium.copyWith(
                          color: colors.textSecondary,
                          fontWeight: FontWeight.normal,
                        ),
                      ),
                  ],
                  if (notaAtual.descricao != null &&
                      notaAtual.descricao!.trim().isNotEmpty)
                    TextSpan(
                      text: notaAtual.descricao!.trim(),
                      style: typography.bodyMedium.copyWith(
                        color: colors.textPrimary,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                ],
              ),
              softWrap: true,
            ),
          ],
          SizedBox(height: spacing.xxs),
          Text(
            _buildResumoMetadadosCabecalho(),
            style: typography.caption.copyWith(
              color: colors.textSecondary,
            ),
            softWrap: true,
          ),
        ],
      ),
    );
  }

  Widget _buildCabecalho(
    BuildContext context,
    TFSemanticColors colors,
    TFTypography typography,
    TFSpacing spacing, {
    required Color statusColor,
    required String prefixoLocalSala,
    required bool temDescricao,
    required bool isLightTheme,
    required bool isClaroEstreito,
    bool isClaroAlturaCompacta = false,
    required double localWidth,
  }) {
    final notaAtual = widget.notaAtual;

    if (isClaroEstreito) {
      return Padding(
        padding: EdgeInsets.symmetric(
          horizontal: isClaroAlturaCompacta ? spacing.sm : spacing.md,
          vertical: isClaroAlturaCompacta ? spacing.xs : spacing.sm,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  padding: EdgeInsets.all(
                    isClaroAlturaCompacta ? spacing.xs : spacing.sm,
                  ),
                  decoration: BoxDecoration(
                    color: colors.primary.withAlpha(25),
                    borderRadius: BorderRadius.circular(TFRadius.r8),
                  ),
                  child: Icon(
                    Icons.assignment,
                    color: colors.primary,
                    size: isClaroAlturaCompacta ? 18 : 22,
                  ),
                ),
                SizedBox(width: spacing.sm),
                Expanded(
                  child: Wrap(
                    crossAxisAlignment: WrapCrossAlignment.center,
                    spacing: spacing.xs,
                    runSpacing: spacing.xs,
                    children: [
                      if (notaAtual.tipo != null &&
                          notaAtual.tipo!.trim().isNotEmpty)
                        Container(
                          padding: EdgeInsets.symmetric(
                            horizontal: spacing.sm,
                            vertical: spacing.xxs,
                          ),
                          decoration: BoxDecoration(
                            color: const Color(0xFF1E3A5F),
                            borderRadius: BorderRadius.circular(TFRadius.r4),
                          ),
                          child: Text(
                            notaAtual.tipo!.trim(),
                            style: typography.labelMedium.copyWith(
                              fontWeight: FontWeight.bold,
                              color: colors.textInverse,
                              letterSpacing: 0.3,
                            ),
                          ),
                        ),
                      Text(
                        'Nota SAP: ${notaAtual.nota}',
                        style: typography.sectionTitle.copyWith(
                          fontWeight: FontWeight.bold,
                          color: colors.textPrimary,
                        ),
                      ),
                      IconButton(
                        icon: Icon(Icons.copy,
                            size: 16, color: colors.textSecondary),
                        padding: EdgeInsets.zero,
                        constraints: const BoxConstraints(
                          minWidth: 32,
                          minHeight: 32,
                        ),
                        visualDensity: VisualDensity.compact,
                        tooltip: 'Copiar número da nota',
                        onPressed: () => _copiarNumeroNota(context),
                      ),
                    ],
                  ),
                ),
                SizedBox(width: spacing.xs),
                IconButton(
                  icon: const Icon(Icons.close),
                  tooltip: 'Fechar',
                  color: colors.textSecondary,
                  onPressed: () async {
                    final podeFechar = await _tentarFechar();
                    if (podeFechar && context.mounted) {
                      Navigator.of(context).pop();
                    }
                  },
                ),
              ],
            ),
            if (!isClaroAlturaCompacta) ...[
              SizedBox(height: spacing.xs),
              _buildCabecalhoBadgesEstreito(
                colors,
                typography,
                spacing,
                statusColor: statusColor,
              ),
              if (temDescricao) ...[
                SizedBox(height: spacing.xs),
                Tooltip(
                  message: _buildTextoCompletoNota(),
                  waitDuration: const Duration(milliseconds: 500),
                  child: Text.rich(
                    TextSpan(
                      children: [
                        if (prefixoLocalSala.isNotEmpty) ...[
                          TextSpan(
                            text: prefixoLocalSala,
                            style: typography.bodyMedium.copyWith(
                              color: colors.primary,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          if (notaAtual.descricao != null &&
                              notaAtual.descricao!.trim().isNotEmpty)
                            TextSpan(
                              text: ' — ',
                              style: typography.bodyMedium.copyWith(
                                color: colors.textSecondary,
                                fontWeight: FontWeight.normal,
                              ),
                            ),
                        ],
                        if (notaAtual.descricao != null &&
                            notaAtual.descricao!.trim().isNotEmpty)
                          TextSpan(
                            text: notaAtual.descricao!.trim(),
                            style: typography.bodyMedium.copyWith(
                              color: colors.textPrimary,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                      ],
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ],
              SizedBox(height: spacing.xxs),
              Text(
                _buildResumoMetadadosCabecalho(),
                style: typography.caption.copyWith(
                  color: colors.textSecondary,
                ),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ],
            if (_temNavegacao) ...[
              SizedBox(height: isClaroAlturaCompacta ? spacing.xs : spacing.sm),
              _buildNavegacaoNotas(
                colors,
                typography,
                spacing,
                isNarrowOverride: true,
                fullWidthCompact: true,
              ),
            ],
          ],
        ),
      );
    }

    return Padding(
      padding: EdgeInsets.symmetric(
        horizontal: spacing.md,
        vertical: spacing.sm,
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: colors.primary.withAlpha(25),
              borderRadius: BorderRadius.circular(TFRadius.r8),
            ),
            child: Icon(Icons.assignment, color: colors.primary, size: 22),
          ),
          SizedBox(width: spacing.md),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Wrap(
                  crossAxisAlignment: WrapCrossAlignment.center,
                  spacing: spacing.xs,
                  runSpacing: 2,
                  children: [
                    if (notaAtual.tipo != null &&
                        notaAtual.tipo!.trim().isNotEmpty) ...[
                      Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 7, vertical: 2),
                        decoration: BoxDecoration(
                          color: const Color(0xFF1E3A5F),
                          borderRadius: BorderRadius.circular(TFRadius.r4),
                        ),
                        child: Text(
                          notaAtual.tipo!.trim(),
                          style: const TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.bold,
                            color: Colors.white,
                            letterSpacing: 0.3,
                          ),
                        ),
                      ),
                      SizedBox(width: spacing.xs / 2.0),
                    ],
                    Text(
                      'Nota SAP: ${notaAtual.nota}',
                      style: typography.sectionTitle.copyWith(
                        fontSize: 16.0,
                        fontWeight: FontWeight.bold,
                        color: colors.textPrimary,
                      ),
                    ),
                    IconButton(
                      icon: Icon(Icons.copy,
                          size: 15, color: colors.textSecondary),
                      padding: EdgeInsets.zero,
                      constraints: const BoxConstraints(),
                      tooltip: 'Copiar número da nota',
                      onPressed: () => _copiarNumeroNota(context),
                    ),
                    SizedBox(width: spacing.sm),
                    _buildStatusBadge(
                      backgroundColor: statusColor.withAlpha(30),
                      borderColor: statusColor.withAlpha(100),
                      leading: Container(
                        width: 6,
                        height: 6,
                        decoration: BoxDecoration(
                          color: statusColor,
                          shape: BoxShape.circle,
                        ),
                      ),
                      gap: spacing.xs,
                      label: widget.currentStatus.label,
                      textStyle: TextStyle(
                        fontSize: 11,
                        color: statusColor,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    if (notaAtual.statusSistema != null &&
                        notaAtual.statusSistema!.trim().isNotEmpty) ...[
                      SizedBox(width: spacing.xs),
                      Builder(builder: (context) {
                        final sis = notaAtual.statusSistema!.toUpperCase();
                        final isConcluida = sis.contains('ENCE') ||
                            sis.contains('ENTE') ||
                            sis.contains('MSEN');
                        final bg = isConcluida
                            ? const Color(0xFFF0FDF4)
                            : const Color(0xFFFFF7ED);
                        final border = isConcluida
                            ? const Color(0xFF86EFAC)
                            : const Color(0xFFFDBA74);
                        final textCol = isConcluida
                            ? const Color(0xFF15803D)
                            : const Color(0xFFC2410C);
                        return _buildStatusBadge(
                          backgroundColor: bg,
                          borderColor: border,
                          leading: Icon(
                            Icons.settings_suggest_outlined,
                            size: 12,
                            color: textCol,
                          ),
                          gap: 4,
                          label: 'Sis: ${notaAtual.statusSistema!.trim()}',
                          textStyle: TextStyle(
                            fontSize: 11,
                            color: textCol,
                            fontWeight: FontWeight.bold,
                          ),
                        );
                      }),
                    ],
                    if (notaAtual.statusUsuario != null &&
                        notaAtual.statusUsuario!.trim().isNotEmpty) ...[
                      SizedBox(width: spacing.xs),
                      _buildStatusBadge(
                        backgroundColor: const Color(0xFFF5F3FF),
                        borderColor: const Color(0xFFDDD6FE),
                        leading: const Icon(
                          Icons.person_outline_rounded,
                          size: 12,
                          color: Color(0xFF6D28D9),
                        ),
                        gap: 4,
                        label: 'Usu: ${notaAtual.statusUsuario!.trim()}',
                        textStyle: const TextStyle(
                          fontSize: 11,
                          color: Color(0xFF6D28D9),
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ],
                    if (widget.readOnly) ...[
                      SizedBox(width: spacing.xs),
                      _buildStatusBadge(
                        backgroundColor: Colors.blueGrey.withAlpha(30),
                        borderColor: Colors.blueGrey.withAlpha(100),
                        leading: const Icon(Icons.visibility_outlined,
                            size: 12, color: Colors.blueGrey),
                        gap: spacing.xs,
                        label: 'Modo Consulta',
                        textStyle: const TextStyle(
                          fontSize: 11,
                          color: Colors.blueGrey,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ],
                    if (_extractHeaderScheduledTasks().isNotEmpty) ...[
                      SizedBox(width: spacing.xs),
                      _buildProgramadaHeaderBadge(context, allowWrap: false),
                      _buildIrParaTarefaHeaderButton(context),
                    ],
                  ],
                ),
                const SizedBox(height: 2),
                if (temDescricao) ...[
                  Tooltip(
                    message: _buildTextoCompletoNota(),
                    waitDuration: const Duration(milliseconds: 500),
                    child: Text.rich(
                      TextSpan(
                        children: [
                          if (prefixoLocalSala.isNotEmpty) ...[
                            TextSpan(
                              text: prefixoLocalSala,
                              style: typography.bodyMedium.copyWith(
                                color: colors.primary,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                            if (notaAtual.descricao != null &&
                                notaAtual.descricao!.trim().isNotEmpty)
                              TextSpan(
                                text: ' — ',
                                style: typography.bodyMedium.copyWith(
                                  color: colors.textSecondary,
                                  fontWeight: FontWeight.normal,
                                ),
                              ),
                          ],
                          if (notaAtual.descricao != null &&
                              notaAtual.descricao!.trim().isNotEmpty)
                            TextSpan(
                              text: notaAtual.descricao!.trim(),
                              style: typography.bodyMedium.copyWith(
                                color: colors.textPrimary,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                        ],
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  const SizedBox(height: 2),
                ],
                Text(
                  _buildResumoMetadadosCabecalho(),
                  style: typography.caption.copyWith(
                    color: colors.textSecondary,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ],
            ),
          ),
          if (_temNavegacao) ...[
            _buildNavegacaoNotas(
              colors,
              typography,
              spacing,
              isNarrowOverride: isLightTheme ? localWidth < 640 : null,
            ),
            const SizedBox(width: 4),
          ],
          IconButton(
            icon: const Icon(Icons.close),
            tooltip: 'Fechar',
            color: colors.textSecondary,
            onPressed: () async {
              final podeFechar = await _tentarFechar();
              if (podeFechar && context.mounted) {
                Navigator.of(context).pop();
              }
            },
          ),
        ],
      ),
    );
  }

  Widget _buildTabBar(
    BuildContext context,
    TFSemanticColors colors,
    TFTypography typography,
    TFSpacing spacing, {
    required bool isClaroEstreito,
    bool isClaroAlturaCompacta = false,
    required double localWidth,
  }) {
    if (isClaroEstreito) {
      final scaledTabFontSize = MediaQuery.textScalerOf(context).scale(13.0);

      if (isClaroAlturaCompacta) {
        final compactRowTabHeight =
            math.max(48.0, (scaledTabFontSize * 2.4) + 12.0);
        final maxTabLabelWidth = math.max(
          120.0,
          math.min(240.0, localWidth - (spacing.md * 4.0) - 24.0),
        );

        return TabBar(
          controller: _effectiveTabController,
          isScrollable: true,
          tabAlignment: TabAlignment.start,
          labelPadding: EdgeInsets.symmetric(horizontal: spacing.sm),
          labelColor: colors.primary,
          unselectedLabelColor: colors.textSecondary,
          indicatorColor: colors.primary,
          indicatorWeight: 3.0,
          labelStyle: typography.bodyMedium.copyWith(
            fontSize: 13.0,
            fontWeight: FontWeight.w600,
            height: 1.15,
          ),
          tabs: _kWorkspaceTabs
              .map(
                (tab) => Tab(
                  height: compactRowTabHeight,
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(tab.icon, size: 18.0),
                      SizedBox(width: spacing.xs),
                      ConstrainedBox(
                        constraints: BoxConstraints(maxWidth: maxTabLabelWidth),
                        child: Text(
                          tab.label,
                          maxLines: 2,
                          softWrap: true,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ],
                  ),
                ),
              )
              .toList(),
        );
      }

      final compactTabHeight = math.max(72.0, 38.0 + scaledTabFontSize * 2.6);
      final maxTabLabelWidth = math.max(
        120.0,
        math.min(260.0, localWidth - (spacing.md * 4.0)),
      );

      return TabBar(
        controller: _effectiveTabController,
        isScrollable: true,
        tabAlignment: TabAlignment.start,
        labelPadding: EdgeInsets.symmetric(horizontal: spacing.md),
        labelColor: colors.primary,
        unselectedLabelColor: colors.textSecondary,
        indicatorColor: colors.primary,
        indicatorWeight: 3.0,
        labelStyle: typography.bodyMedium.copyWith(
          fontSize: 13.0,
          fontWeight: FontWeight.w600,
          height: 1.2,
        ),
        tabs: _kWorkspaceTabs
            .map(
              (tab) => Tab(
                height: compactTabHeight,
                iconMargin: EdgeInsets.only(bottom: spacing.xs),
                icon: Icon(tab.icon, size: 18.0),
                child: ConstrainedBox(
                  constraints: BoxConstraints(maxWidth: maxTabLabelWidth),
                  child: Text(
                    tab.label,
                    textAlign: TextAlign.center,
                    maxLines: 2,
                    softWrap: true,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ),
            )
            .toList(),
      );
    }

    return TabBar(
      controller: _effectiveTabController,
      isScrollable: true,
      labelColor: colors.primary,
      unselectedLabelColor: colors.textSecondary,
      indicatorColor: colors.primary,
      indicatorWeight: 3.0,
      labelStyle: const TextStyle(fontSize: 13.0, fontWeight: FontWeight.w600),
      tabs: _kWorkspaceTabs
          .map(
            (tab) => Tab(
              icon: Icon(tab.icon, size: 18.0),
              text: tab.label,
            ),
          )
          .toList(),
    );
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.tfColors;
    final typography = context.tfTypography;
    final spacing = context.tfSpacing;

    final statusColor = _getStatusColor(widget.currentStatus);
    final prefixoLocalSala = _buildPrefixoLocalESala();
    final temDescricao = prefixoLocalSala.isNotEmpty ||
        (widget.notaAtual.descricao != null &&
            widget.notaAtual.descricao!.trim().isNotEmpty);

    return PopScope(
      canPop: !widget.hasUnsavedChanges,
      onPopInvokedWithResult: (didPop, result) async {
        if (didPop) return;
        final podeFechar = await _tentarFechar();
        if (podeFechar && context.mounted) {
          Navigator.of(context).pop();
        }
      },
      child: CallbackShortcuts(
        bindings: <ShortcutActivator, VoidCallback>{
          const SingleActivator(LogicalKeyboardKey.arrowLeft, alt: true): () {
            if (_temAnterior) widget.onNavegarAnterior?.call();
          },
          const SingleActivator(LogicalKeyboardKey.arrowRight, alt: true): () {
            if (_temProxima) widget.onNavegarProxima?.call();
          },
          const SingleActivator(LogicalKeyboardKey.keyS, control: true): () {
            if (widget.hasUnsavedChanges && !widget.isSavingAnalise) {
              widget.onSalvarAnalise?.call();
            }
          },
          const SingleActivator(LogicalKeyboardKey.keyS, meta: true): () {
            if (widget.hasUnsavedChanges && !widget.isSavingAnalise) {
              widget.onSalvarAnalise?.call();
            }
          },
          const SingleActivator(LogicalKeyboardKey.escape): () async {
            if (widget.hasUnsavedChanges) {
              final podeFechar = await _tentarFechar();
              if (podeFechar && context.mounted) {
                Navigator.of(context).pop();
              }
            }
          },
        },
        child: Focus(
          autofocus: true,
          child: LayoutBuilder(
            builder: (context, outerConstraints) {
              final localWidth = outerConstraints.maxWidth.isFinite
                  ? outerConstraints.maxWidth
                  : MediaQuery.sizeOf(context).width;
              final outerHeight = outerConstraints.maxHeight.isFinite
                  ? outerConstraints.maxHeight
                  : MediaQuery.sizeOf(context).height;
              final viewInsetsBottom = MediaQuery.viewInsetsOf(context).bottom;
              final isLightTheme =
                  ThemeService.getCurrentTheme() == AppTheme.light;
              final isClaroEstreito =
                  isLightTheme && localWidth < TFBreakpoints.xs;
              final ocultarRodapeComTeclado =
                  isClaroEstreito && viewInsetsBottom > 0;

              if (isClaroEstreito &&
                  viewInsetsBottom > 0 &&
                  viewInsetsBottom > _ultimoViewInsetsBottom) {
                WidgetsBinding.instance.addPostFrameCallback((_) {
                  if (!mounted) return;
                  final outer = _nestedScrollKey.currentState?.outerController;
                  if (outer != null &&
                      outer.hasClients &&
                      _tabBodyFocusNode.hasFocus) {
                    final target = outer.position.maxScrollExtent;
                    if (outer.offset < target) {
                      outer.jumpTo(target);
                    }
                  }
                });
              }
              _ultimoViewInsetsBottom = viewInsetsBottom;

              return Scaffold(
                backgroundColor: colors.surface,
                body: LayoutBuilder(
                  builder: (context, constraints) {
                    final bodyWidth = constraints.maxWidth.isFinite
                        ? constraints.maxWidth
                        : localWidth;
                    final bodyHeight = constraints.maxHeight.isFinite
                        ? constraints.maxHeight
                        : math.max(0.0, outerHeight - viewInsetsBottom);
                    final isClaroAlturaCompacta = isClaroEstreito &&
                        (bodyHeight < 640.0 || viewInsetsBottom > 0);
                    final notificador = widget.notaAtual.notificacao?.trim();

                    final headerContainer = Container(
                      decoration: BoxDecoration(
                        color: colors.surface,
                        border: Border(
                          bottom: BorderSide(color: colors.borderSubtle),
                        ),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          _buildCabecalho(
                            context,
                            colors,
                            typography,
                            spacing,
                            statusColor: statusColor,
                            prefixoLocalSala: prefixoLocalSala,
                            temDescricao: temDescricao,
                            isLightTheme: isLightTheme,
                            isClaroEstreito: isClaroEstreito,
                            isClaroAlturaCompacta: isClaroAlturaCompacta,
                            localWidth: bodyWidth,
                          ),
                          Padding(
                            padding: EdgeInsets.fromLTRB(
                              spacing.md, 0, spacing.md, spacing.xs,
                            ),
                            child: Text(
                              notificador == null || notificador.isEmpty
                                  ? 'Notificador não informado'
                                  : 'Notificador: $notificador',
                              style: typography.caption.copyWith(
                                color: colors.textPrimary,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                          _buildTabBar(
                            context,
                            colors,
                            typography,
                            spacing,
                            isClaroEstreito: isClaroEstreito,
                            isClaroAlturaCompacta: isClaroAlturaCompacta,
                            localWidth: bodyWidth,
                          ),
                        ],
                      ),
                    );
                    final painelObservacoes = _buildPainelObservacoesPersistente(
                      colors,
                      typography,
                      spacing,
                      isClaroEstreito: isClaroEstreito,
                    );
                    final barraTags = _buildBarraDeTagsPersistente(
                      colors,
                      typography,
                    );
                    final tabBarView = Focus(
                      focusNode: _tabBodyFocusNode,
                      canRequestFocus: false,
                      skipTraversal: true,
                      child: TabBarView(
                        controller: _effectiveTabController,
                        children: widget.tabViews,
                      ),
                    );

                    if (isClaroEstreito) {
                      return NestedScrollView(
                        key: _nestedScrollKey,
                        headerSliverBuilder: (context, innerBoxIsScrolled) => [
                          SliverToBoxAdapter(child: headerContainer),
                          if (isClaroAlturaCompacta) ...[
                            SliverToBoxAdapter(
                              child: _buildBotaoContextoCompacto(
                                colors,
                                typography,
                                spacing,
                                statusColor: statusColor,
                              ),
                            ),
                            if (_contextoCompactoExpandido) ...[
                              SliverToBoxAdapter(
                                child: _buildContextoCompactoExpandido(
                                  colors,
                                  typography,
                                  spacing,
                                  statusColor: statusColor,
                                  prefixoLocalSala: prefixoLocalSala,
                                  temDescricao: temDescricao,
                                ),
                              ),
                              SliverToBoxAdapter(child: painelObservacoes),
                              SliverToBoxAdapter(child: barraTags),
                            ],
                          ] else ...[
                            SliverToBoxAdapter(child: painelObservacoes),
                            SliverToBoxAdapter(child: barraTags),
                          ],
                        ],
                        body: tabBarView,
                      );
                    }

                    return Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        headerContainer,
                        painelObservacoes,
                        barraTags,
                        Expanded(child: tabBarView),
                      ],
                    );
                  },
                ),
                bottomNavigationBar: ocultarRodapeComTeclado
                    ? null
                    : Container(
              padding: EdgeInsets.symmetric(
                horizontal: spacing.md,
                vertical: spacing.sm,
              ),
              decoration: BoxDecoration(
                color: colors.surface,
                border: Border(top: BorderSide(color: colors.borderSubtle)),
              ),
              child: LayoutBuilder(
                builder: (context, constraints) {
                  final isCompact = constraints.maxWidth < 850;
                  final showStatusText = constraints.maxWidth >= 800;

                  return Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      if (showStatusText)
                        Expanded(
                          child: widget.hasUnsavedChanges
                              ? Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Icon(Icons.warning_amber_rounded,
                                        size: 16, color: Colors.amber.shade800),
                                    SizedBox(width: spacing.xs),
                                    Flexible(
                                      child: Text(
                                        'Alterações não salvas na análise',
                                        overflow: TextOverflow.ellipsis,
                                        style: typography.caption.copyWith(
                                          color: Colors.amber.shade900,
                                          fontWeight: FontWeight.w600,
                                        ),
                                      ),
                                    ),
                                  ],
                                )
                              : Text(
                                  widget.readOnly
                                      ? 'Consulta Técnica • Apenas visualização de dados'
                                      : 'TaskFlow • Análise Prévia SAP',
                                  overflow: TextOverflow.ellipsis,
                                  style: typography.caption.copyWith(
                                    color: colors.textSecondary.withAlpha(180),
                                  ),
                                ),
                        ),
                      if (!widget.readOnly) ...[
                        Flexible(
                          fit: FlexFit.loose,
                          child: SingleChildScrollView(
                            scrollDirection: Axis.horizontal,
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                if (widget.notasSelecionadas.isNotEmpty) ...[
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                        horizontal: 8, vertical: 6),
                                    decoration: BoxDecoration(
                                      color: colors.primary.withAlpha(20),
                                      borderRadius:
                                          BorderRadius.circular(TFRadius.r8),
                                      border: Border.all(
                                          color: colors.primary.withAlpha(80)),
                                    ),
                                    child: Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        Icon(Icons.check_circle,
                                            size: 16, color: colors.primary),
                                        const SizedBox(width: 5),
                                        Text(
                                          '${widget.notasSelecionadas.length} selecionada${widget.notasSelecionadas.length > 1 ? 's' : ''}',
                                          style: typography.caption.copyWith(
                                            fontWeight: FontWeight.bold,
                                            color: colors.primary,
                                          ),
                                        ),
                                        const SizedBox(width: 4),
                                        InkWell(
                                          borderRadius: BorderRadius.circular(
                                              TFRadius.rFull),
                                          onTap: widget.onLimparSelecaoNotas,
                                          child: Padding(
                                            padding: const EdgeInsets.all(2),
                                            child: Icon(Icons.close,
                                                size: 14,
                                                color: colors.primary),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                  SizedBox(width: spacing.xs),
                                ],
                                if (_effectiveTabController.index == 1 ||
                                    widget.hasUnsavedChanges) ...[
                                  OutlinedButton.icon(
                                    style: OutlinedButton.styleFrom(
                                      foregroundColor: colors.primary,
                                      side: BorderSide(
                                        color: widget.hasUnsavedChanges
                                            ? colors.primary
                                            : colors.borderSubtle,
                                      ),
                                      padding: EdgeInsets.symmetric(
                                        horizontal:
                                            isCompact ? spacing.sm : spacing.md,
                                        vertical: spacing.sm,
                                      ),
                                    ),
                                    icon: widget.isSavingAnalise
                                        ? const SizedBox(
                                            width: 14,
                                            height: 14,
                                            child: CircularProgressIndicator(
                                                strokeWidth: 2),
                                          )
                                        : const Icon(Icons.save_outlined,
                                            size: 16),
                                    label: const Text('Salvar Análise'),
                                    onPressed: widget.isSavingAnalise
                                        ? null
                                        : widget.onSalvarAnalise,
                                  ),
                                  SizedBox(width: spacing.sm),
                                ],
                                if (_effectiveTabController.index != 3 &&
                                    widget.onExportarPdf != null) ...[
                                  OutlinedButton.icon(
                                    key: const ValueKey(
                                        'nota-workspace-footer-export-pdf'),
                                    style: OutlinedButton.styleFrom(
                                      foregroundColor: colors.textPrimary,
                                      side: BorderSide(
                                          color: colors.borderSubtle),
                                      padding: EdgeInsets.symmetric(
                                        horizontal:
                                            isCompact ? spacing.sm : spacing.md,
                                        vertical: spacing.sm,
                                      ),
                                    ),
                                    icon: widget.isExportandoPdf
                                        ? const SizedBox(
                                            width: 14,
                                            height: 14,
                                            child: CircularProgressIndicator(
                                                strokeWidth: 2),
                                          )
                                        : const Icon(
                                            Icons.picture_as_pdf_outlined,
                                            size: 16),
                                    label: Text(widget.isExportandoPdf
                                        ? 'Gerando PDF...'
                                        : 'Exportar PDF'),
                                    onPressed: (widget.isExportandoPdf ||
                                            widget.isCompartilhandoPdf)
                                        ? null
                                        : widget.onExportarPdf,
                                  ),
                                  SizedBox(width: spacing.xs),
                                ],
                                if (_effectiveTabController.index != 3 &&
                                    widget.onCompartilharPdf != null) ...[
                                  OutlinedButton.icon(
                                    key: const ValueKey(
                                        'nota-workspace-footer-share-pdf'),
                                    style: OutlinedButton.styleFrom(
                                      foregroundColor: colors.textPrimary,
                                      side: BorderSide(
                                          color: colors.borderSubtle),
                                      padding: EdgeInsets.symmetric(
                                        horizontal:
                                            isCompact ? spacing.sm : spacing.md,
                                        vertical: spacing.sm,
                                      ),
                                    ),
                                    icon: widget.isCompartilhandoPdf
                                        ? const SizedBox(
                                            width: 14,
                                            height: 14,
                                            child: CircularProgressIndicator(
                                                strokeWidth: 2),
                                          )
                                        : const Icon(Icons.share_outlined,
                                            size: 16),
                                    label: Text(widget.isCompartilhandoPdf
                                        ? 'Preparando...'
                                        : 'Compartilhar PDF'),
                                    onPressed: (widget.isExportandoPdf ||
                                            widget.isCompartilhandoPdf)
                                        ? null
                                        : widget.onCompartilharPdf,
                                  ),
                                  SizedBox(width: spacing.xs),
                                ],
                                OutlinedButton.icon(
                                  style: OutlinedButton.styleFrom(
                                    foregroundColor: _notaAtualEstaSelecionada
                                        ? colors.primary
                                        : colors.textPrimary,
                                    backgroundColor: _notaAtualEstaSelecionada
                                        ? colors.primary.withAlpha(25)
                                        : Colors.transparent,
                                    side: BorderSide(
                                      color: _notaAtualEstaSelecionada
                                          ? colors.primary
                                          : colors.borderSubtle,
                                      width: _notaAtualEstaSelecionada
                                          ? 1.5
                                          : 1.0,
                                    ),
                                    padding: EdgeInsets.symmetric(
                                      horizontal:
                                          isCompact ? spacing.sm : spacing.md,
                                      vertical: spacing.sm,
                                    ),
                                  ),
                                  icon: Icon(
                                    _notaAtualEstaSelecionada
                                        ? Icons.check_box
                                        : Icons.check_box_outline_blank,
                                    size: 18,
                                    color: _notaAtualEstaSelecionada
                                        ? colors.primary
                                        : colors.textSecondary,
                                  ),
                                  label: Text(
                                    _notaAtualEstaSelecionada
                                        ? 'Selecionada'
                                        : 'Selecionar',
                                    style: TextStyle(
                                      fontWeight: _notaAtualEstaSelecionada
                                          ? FontWeight.bold
                                          : FontWeight.normal,
                                    ),
                                  ),
                                  onPressed: widget.onAlternarSelecaoNotaAtual,
                                ),
                                SizedBox(width: spacing.xs),
                                ElevatedButton.icon(
                                  style: ElevatedButton.styleFrom(
                                    backgroundColor: colors.primary,
                                    foregroundColor: colors.primaryForeground,
                                    padding: EdgeInsets.symmetric(
                                      horizontal:
                                          isCompact ? spacing.md : spacing.lg,
                                      vertical: spacing.sm,
                                    ),
                                  ),
                                  icon: const Icon(Icons.event_available,
                                      size: 18),
                                  label: Text(
                                    widget.notasSelecionadas.length > 1
                                        ? 'Programar Tarefas (${widget.notasSelecionadas.length})'
                                        : 'Programar Tarefa',
                                    style: const TextStyle(
                                        fontWeight: FontWeight.bold),
                                  ),
                                  onPressed: widget.onProgramar,
                                ),
                              ],
                            ),
                          ),
                        ),
                      ] else ...[
                        Flexible(
                          fit: FlexFit.loose,
                          child: SingleChildScrollView(
                            scrollDirection: Axis.horizontal,
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                if (_effectiveTabController.index != 3 &&
                                    widget.onExportarPdf != null) ...[
                                  OutlinedButton.icon(
                                    style: OutlinedButton.styleFrom(
                                      foregroundColor: colors.textPrimary,
                                      side: BorderSide(
                                          color: colors.borderSubtle),
                                      padding: EdgeInsets.symmetric(
                                        horizontal: spacing.sm,
                                        vertical: spacing.sm,
                                      ),
                                    ),
                                    icon: widget.isExportandoPdf
                                        ? const SizedBox(
                                            width: 14,
                                            height: 14,
                                            child: CircularProgressIndicator(
                                                strokeWidth: 2),
                                          )
                                        : const Icon(
                                            Icons.picture_as_pdf_outlined,
                                            size: 16),
                                    label: Text(widget.isExportandoPdf
                                        ? 'Gerando PDF...'
                                        : 'Exportar PDF'),
                                    onPressed: (widget.isExportandoPdf ||
                                            widget.isCompartilhandoPdf)
                                        ? null
                                        : widget.onExportarPdf,
                                  ),
                                  SizedBox(width: spacing.xs),
                                ],
                                if (_effectiveTabController.index != 3 &&
                                    widget.onCompartilharPdf != null) ...[
                                  OutlinedButton.icon(
                                    style: OutlinedButton.styleFrom(
                                      foregroundColor: colors.textPrimary,
                                      side: BorderSide(
                                          color: colors.borderSubtle),
                                      padding: EdgeInsets.symmetric(
                                        horizontal: spacing.sm,
                                        vertical: spacing.sm,
                                      ),
                                    ),
                                    icon: widget.isCompartilhandoPdf
                                        ? const SizedBox(
                                            width: 14,
                                            height: 14,
                                            child: CircularProgressIndicator(
                                                strokeWidth: 2),
                                          )
                                        : const Icon(Icons.share_outlined,
                                            size: 16),
                                    label: Text(widget.isCompartilhandoPdf
                                        ? 'Preparando...'
                                        : 'Compartilhar PDF'),
                                    onPressed: (widget.isExportandoPdf ||
                                            widget.isCompartilhandoPdf)
                                        ? null
                                        : widget.onCompartilharPdf,
                                  ),
                                  SizedBox(width: spacing.xs),
                                ],
                                ElevatedButton.icon(
                                  style: ElevatedButton.styleFrom(
                                    backgroundColor: colors.primary,
                                    foregroundColor: colors.primaryForeground,
                                    padding: EdgeInsets.symmetric(
                                      horizontal: spacing.md,
                                      vertical: spacing.sm,
                                    ),
                                  ),
                                  icon: const Icon(Icons.close, size: 16),
                                  label: const Text('Fechar'),
                                  onPressed: () => Navigator.of(context).pop(),
                                ),
                              ],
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
            },
          ),
        ),
      ),
    );
  }

  Color _corDaTag(String? hex) {
    if (hex == null || hex.isEmpty) return Colors.blueGrey;
    try {
      final cleaned = hex.replaceAll('#', '');
      return Color(int.parse('0xFF$cleaned'));
    } catch (_) {
      return Colors.blueGrey;
    }
  }

  Widget _buildPainelObservacoesPersistente(
    TFSemanticColors colors,
    TFTypography typography,
    TFSpacing spacing, {
    required bool isClaroEstreito,
  }) {
    final detalhes = widget.notaAtual.detalhes?.trim();
    final temDetalhes = detalhes != null && detalhes.isNotEmpty;
    final textoExibicao = temDetalhes
        ? detalhes
        : 'Nenhuma observação detalhada cadastrada para esta nota no SAP.';
    final possuiTexto = temDetalhes;

    return Container(
      decoration: BoxDecoration(
        color: colors.surfaceSecondary,
        border: Border(
          bottom: BorderSide(color: colors.borderSubtle, width: 1),
        ),
      ),
      padding: EdgeInsets.symmetric(
        horizontal: spacing.md,
        vertical: 8,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            children: [
              Icon(Icons.notes_rounded, size: 16, color: colors.primary),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  'Descrição Detalhada / Observações SAP',
                  style: typography.caption.copyWith(
                    fontWeight: FontWeight.bold,
                    color: colors.primary,
                    fontSize: 12.0,
                  ),
                ),
              ),
              if (possuiTexto)
                IconButton(
                  icon: Icon(Icons.copy, size: 14, color: colors.textSecondary),
                  padding: EdgeInsets.zero,
                  constraints: const BoxConstraints(),
                  tooltip: 'Copiar texto das observações',
                  onPressed: () {
                    Clipboard.setData(ClipboardData(text: textoExibicao));
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(
                        content: Text('Descrição/observação SAP copiada!'),
                        duration: Duration(seconds: 1),
                      ),
                    );
                  },
                ),
            ],
          ),
          const SizedBox(height: 4),
          ConstrainedBox(
            constraints: BoxConstraints(
              maxHeight: isClaroEstreito ? 72.0 : 110.0,
            ),
            child: SingleChildScrollView(
              primary: false,
              child: SelectableText(
                textoExibicao,
                style: typography.bodySmall.copyWith(
                  color: possuiTexto
                      ? colors.textPrimary
                      : colors.textMuted,
                  fontStyle: possuiTexto ? FontStyle.normal : FontStyle.italic,
                  height: 1.35,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildBarraDeTagsPersistente(
    TFSemanticColors colors,
    TFTypography typography,
  ) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
      decoration: BoxDecoration(
        color: colors.surface,
        border: Border(
          bottom: BorderSide(color: colors.borderSubtle, width: 1),
        ),
      ),
      child: Row(
        children: [
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.label_outlined, size: 16, color: colors.textSecondary),
              const SizedBox(width: 6),
              Text(
                'Tags:',
                style: typography.caption.copyWith(
                  fontWeight: FontWeight.bold,
                  color: colors.textSecondary,
                ),
              ),
              const SizedBox(width: 8),
            ],
          ),
          Expanded(
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: [
                  if (widget.carregandoTags) ...[
                    const SizedBox(
                      width: 14,
                      height: 14,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    ),
                    const SizedBox(width: 8),
                  ],
                  if (!widget.carregandoTags && widget.tagsDaNota.isEmpty) ...[
                    Text(
                      'Nenhuma tag vinculada a esta nota',
                      style: typography.caption.copyWith(
                        fontStyle: FontStyle.italic,
                        color: colors.textSecondary.withAlpha(180),
                      ),
                    ),
                    const SizedBox(width: 8),
                  ],
                  ...widget.tagsDaNota.map((tag) {
                    final cor = _corDaTag(tag.cor);
                    return Container(
                      margin: const EdgeInsets.only(right: 6),
                      padding: const EdgeInsets.symmetric(
                          horizontal: 8, vertical: 3),
                      decoration: BoxDecoration(
                        color: cor.withAlpha(20),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: cor.withAlpha(90)),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Container(
                            width: 8,
                            height: 8,
                            decoration: BoxDecoration(
                              color: cor,
                              shape: BoxShape.circle,
                            ),
                          ),
                          const SizedBox(width: 6),
                          Text(
                            tag.nome,
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                              color: cor.computeLuminance() > 0.6
                                  ? Colors.black87
                                  : cor,
                            ),
                          ),
                          const SizedBox(width: 4),
                          Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 4, vertical: 1),
                            decoration: BoxDecoration(
                              color: Colors.black.withAlpha(15),
                              borderRadius: BorderRadius.circular(4),
                            ),
                            child: Text(
                              tag.escopoTipo.descricao,
                              style: TextStyle(
                                fontSize: 9,
                                color: colors.textSecondary,
                              ),
                            ),
                          ),
                          if (!widget.readOnly) ...[
                            const SizedBox(width: 4),
                            InkWell(
                              onTap: () => widget.onRemoverTag?.call(tag),
                              borderRadius: BorderRadius.circular(10),
                              child: Padding(
                                padding: const EdgeInsets.all(2),
                                child: Icon(
                                  Icons.close,
                                  size: 13,
                                  color: colors.textSecondary,
                                ),
                              ),
                            ),
                          ],
                        ],
                      ),
                    );
                  }),
                  if (!widget.readOnly)
                    InkWell(
                      onTap: widget.onAdicionarTag,
                      borderRadius: BorderRadius.circular(12),
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 8, vertical: 4),
                        decoration: BoxDecoration(
                          color: colors.primary.withAlpha(15),
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(
                            color: colors.primary.withAlpha(80),
                            style: BorderStyle.solid,
                          ),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(Icons.add, size: 14, color: colors.primary),
                            const SizedBox(width: 4),
                            Text(
                              'Adicionar Tag',
                              style: TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.bold,
                                color: colors.primary,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
