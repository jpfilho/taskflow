import 'package:flutter/material.dart';
import '../../design_system/foundations/tf_breakpoints.dart';
import '../../design_system/foundations/tf_colors.dart';
import '../../design_system/foundations/tf_radius.dart';
import '../../design_system/theme/taskflow_theme_extension.dart';
import '../../models/nota_sap.dart';
import '../../models/nota_sap_grupo.dart';
import '../../services/auth_service_simples.dart';
import '../../services/nota_sap_grupo_service.dart';
import '../../services/nota_sap_service.dart';
import '../../services/nota_sap_similaridade_service.dart';
import '../../services/theme_service.dart';
import '../../services/usuario_service.dart';
import '../nota_analise_workspace.dart';
import '../nota_sap_selection_dialog.dart';

/// Aba "Notas Vinculadas / Grupo" do Workspace Visual da Nota SAP.
///
/// Apresenta e gerencia:
/// - Associação de Notas SAP para futura intervenção conjunta.
/// - Previsão macro de programação (Mês/Ano numéricos, não bloqueante).
/// - Histórico auditável de postergações e alterações de previsão.
/// - Situação de programação derivada dinamicamente de `tasks_notas_sap`.
class NotaWorkspaceGruposTab extends StatefulWidget {
  final NotaSAP nota;
  final NotaSapGrupoService? service;
  final NotaSAPService? notaSapService;
  final Usuario? usuario;
  final VoidCallback? onAtualizacao;

  const NotaWorkspaceGruposTab({
    super.key,
    required this.nota,
    this.service,
    this.notaSapService,
    this.usuario,
    this.onAtualizacao,
  });

  @override
  State<NotaWorkspaceGruposTab> createState() => _NotaWorkspaceGruposTabState();
}

class _NotaWorkspaceGruposTabState extends State<NotaWorkspaceGruposTab> {
  late NotaSapGrupoService _service;
  NotaSAPService? _notaSAPServiceInstance;
  NotaSAPService get _notaSAPService =>
      widget.notaSapService ?? (_notaSAPServiceInstance ??= NotaSAPService());
  NotaSapGrupo? _grupoAtivo;
  List<NotaSapGrupoItem> _itens = [];
  GrupoStatusProgramacao? _statusProgramacao;
  bool _isLoading = true;
  bool _buscandoNotas = false;
  bool _acaoEmAndamento = false;
  int _loadSeq = 0;
  String? _erro;

  @override
  void initState() {
    super.initState();
    _service = widget.service ?? NotaSapGrupoService();
    _carregarDados();
  }

  @override
  void didUpdateWidget(covariant NotaWorkspaceGruposTab oldWidget) {
    super.didUpdateWidget(oldWidget);
    final serviceMudou = widget.service != oldWidget.service;
    if (serviceMudou) {
      _service = widget.service ?? NotaSapGrupoService();
    }
    if (oldWidget.nota.id != widget.nota.id || serviceMudou) {
      _carregarDados();
    }
  }

  List<int> _gerarOpcoesAno(int? anoAtual) {
    final anoCorrente = DateTime.now().year;
    final anos = <int>{
      for (var i = 0; i < 6; i++) anoCorrente + i,
      if (anoAtual != null) anoAtual,
    }.toList()
      ..sort();
    return anos;
  }

  Future<void> _carregarDados() async {
    if (!mounted) return;
    final seq = ++_loadSeq;
    final notaIdAlvo = widget.nota.id;
    setState(() {
      _isLoading = true;
      _erro = null;
    });

    try {
      final grupo = await _service.buscarGrupoAtivoDaNota(notaIdAlvo);
      if (!mounted || seq != _loadSeq || widget.nota.id != notaIdAlvo) return;
      if (grupo != null) {
        final itens = await _service.buscarNotasDoGrupo(grupo.id);
        if (!mounted || seq != _loadSeq || widget.nota.id != notaIdAlvo) {
          return;
        }
        final statusProg = GrupoStatusProgramacao.calcular(itens);
        setState(() {
          _grupoAtivo = grupo;
          _itens = itens;
          _statusProgramacao = statusProg;
          _isLoading = false;
        });
      } else {
        setState(() {
          _grupoAtivo = null;
          _itens = [];
          _statusProgramacao = null;
          _isLoading = false;
        });
      }
    } catch (e) {
      debugPrint('[NotaWorkspaceGruposTab] Erro ao carregar grupo: $e');
      if (!mounted || seq != _loadSeq || widget.nota.id != notaIdAlvo) return;
      setState(() {
        _erro = 'Não foi possível carregar os dados do grupo. Tente novamente.';
        _isLoading = false;
      });
    }
  }

  // ===========================================================================
  // AÇÕES DO GRUPO
  // ===========================================================================

  Future<void> _abrirDialogCriarGrupo() async {
    if (_acaoEmAndamento) return;

    final nomeController = TextEditingController(
      text: widget.nota.equipamento != null
          ? 'Intervenção ${widget.nota.equipamento}'
          : 'Grupo Nota ${widget.nota.nota}',
    );
    final motivoController = TextEditingController();
    int? mesSelecionado;
    int? anoSelecionado;
    final opcoesAno = _gerarOpcoesAno(null);

    bool? criou;
    try {
      criou = await showDialog<bool>(
        context: context,
        builder: (ctx) {
          String? erroNome;
          return StatefulBuilder(
            builder: (dlgContext, setDialogState) {
              final dlgColors = dlgContext.tfColors;
              final campoMes = DropdownButtonFormField<int?>(
                isExpanded: true,
                initialValue: mesSelecionado,
                decoration: const InputDecoration(
                  labelText: 'Mês',
                  border: OutlineInputBorder(),
                ),
                items: [
                  const DropdownMenuItem(
                    value: null,
                    child: Text('Sem previsão', overflow: TextOverflow.ellipsis),
                  ),
                  ...List.generate(12, (i) {
                    const meses = [
                      '01 - Janeiro',
                      '02 - Fevereiro',
                      '03 - Março',
                      '04 - Abril',
                      '05 - Maio',
                      '06 - Junho',
                      '07 - Julho',
                      '08 - Agosto',
                      '09 - Setembro',
                      '10 - Outubro',
                      '11 - Novembro',
                      '12 - Dezembro',
                    ];
                    return DropdownMenuItem(
                      value: i + 1,
                      child: Text(meses[i], overflow: TextOverflow.ellipsis),
                    );
                  }),
                ],
                onChanged: (val) {
                  setDialogState(() {
                    mesSelecionado = val;
                    if (mesSelecionado != null && anoSelecionado == null) {
                      anoSelecionado = DateTime.now().year;
                    } else if (mesSelecionado == null) {
                      anoSelecionado = null;
                    }
                  });
                },
              );
              final campoAno = DropdownButtonFormField<int?>(
                isExpanded: true,
                initialValue: anoSelecionado,
                decoration: const InputDecoration(
                  labelText: 'Ano',
                  border: OutlineInputBorder(),
                ),
                items: [
                  const DropdownMenuItem(value: null, child: Text('—')),
                  ...opcoesAno.map((ano) {
                    return DropdownMenuItem(
                      value: ano,
                      child: Text(ano.toString()),
                    );
                  }),
                ],
                onChanged: mesSelecionado == null
                    ? null
                    : (val) => setDialogState(() => anoSelecionado = val),
              );

              return AlertDialog(
                backgroundColor: dlgColors.surface,
                title: Row(
                  children: [
                    Icon(Icons.hub_outlined, color: dlgColors.primary),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        'Criar Grupo de Programação Conjunta',
                        style: TextStyle(color: dlgColors.textPrimary),
                      ),
                    ),
                  ],
                ),
                content: ConstrainedBox(
                  constraints: BoxConstraints(
                    maxWidth: 480,
                    maxHeight: MediaQuery.sizeOf(dlgContext).height * 0.75,
                  ),
                  child: SizedBox(
                    width: double.maxFinite,
                    child: SingleChildScrollView(
                      child: LayoutBuilder(
                        builder: (_, box) {
                          final empilhar = box.maxWidth < 360;
                          return Column(
                            mainAxisSize: MainAxisSize.min,
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              Text(
                                'Agrupe esta Nota com outras para planejamento de intervenção conjunta.',
                                style: TextStyle(
                                  fontSize: 13,
                                  color: dlgColors.textSecondary,
                                ),
                              ),
                              const SizedBox(height: 16),
                              TextField(
                                controller: nomeController,
                                onChanged: (_) {
                                  if (erroNome != null) {
                                    setDialogState(() => erroNome = null);
                                  }
                                },
                                decoration: InputDecoration(
                                  labelText: 'Nome do Grupo *',
                                  hintText: 'Ex: Intervenção Disjuntor 12T2',
                                  errorText: erroNome,
                                  border: const OutlineInputBorder(),
                                ),
                              ),
                              const SizedBox(height: 12),
                              TextField(
                                controller: motivoController,
                                maxLines: 2,
                                decoration: const InputDecoration(
                                  labelText: 'Motivo do Agrupamento',
                                  hintText:
                                      'Ex: Aproveitar mesmo desligamento do barramento',
                                  border: OutlineInputBorder(),
                                ),
                              ),
                              const SizedBox(height: 16),
                              Text(
                                'Previsão Macro de Programação (Opcional):',
                                style: TextStyle(
                                  fontSize: 13,
                                  fontWeight: FontWeight.w600,
                                  color: dlgColors.textPrimary,
                                ),
                              ),
                              const SizedBox(height: 8),
                              if (empilhar) ...[
                                campoMes,
                                const SizedBox(height: 12),
                                campoAno,
                              ] else
                                Row(
                                  children: [
                                    Expanded(child: campoMes),
                                    const SizedBox(width: 12),
                                    Expanded(child: campoAno),
                                  ],
                                ),
                            ],
                          );
                        },
                      ),
                    ),
                  ),
                ),
                actions: [
                  TextButton(
                    onPressed: () => Navigator.of(ctx).pop(false),
                    child: const Text('Cancelar'),
                  ),
                  ElevatedButton(
                    onPressed: () {
                      if (nomeController.text.trim().isEmpty) {
                        setDialogState(
                          () => erroNome = 'Informe o nome do grupo',
                        );
                        return;
                      }
                      Navigator.of(ctx).pop(true);
                    },
                    style: ElevatedButton.styleFrom(
                      backgroundColor: dlgColors.primary,
                      foregroundColor: dlgColors.primaryForeground,
                    ),
                    child: const Text('Criar Grupo'),
                  ),
                ],
              );
            },
          );
        },
      );

      if (!mounted || criou != true) return;
      final colors = context.tfColors;
      setState(() => _acaoEmAndamento = true);
      try {
        final user = widget.usuario ?? AuthServiceSimples().currentUser;
        final novo = await _service.criarGrupo(
          nome: nomeController.text.trim(),
          motivo: motivoController.text.trim().isEmpty
              ? null
              : motivoController.text.trim(),
          localInstalacao: widget.nota.localInstalacao,
          equipamento: widget.nota.equipamento,
          centroTrabalhoResponsavel: widget.nota.centroTrabalhoResponsavel,
          mesProgramacaoPrevisto: mesSelecionado,
          anoProgramacaoPrevisto:
              mesSelecionado == null ? null : anoSelecionado,
          motivoPrevisao: motivoController.text.trim().isEmpty
              ? null
              : motivoController.text.trim(),
          usuarioId: user?.id,
          usuarioNome: user?.nome ?? user?.email,
        );

        await _service.adicionarNotaAoGrupo(
          grupoId: novo.id,
          notaSapId: widget.nota.id,
          motivoVinculo: 'Nota de abertura do grupo',
          usuarioId: user?.id,
          usuarioNome: user?.nome ?? user?.email,
        );

        if (!mounted) return;
        await _carregarDados();
        if (!mounted) return;
        widget.onAtualizacao?.call();
      } catch (e) {
        debugPrint('[NotaWorkspaceGruposTab] Erro ao criar grupo: $e');
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(
                'Não foi possível criar o grupo. Tente novamente.',
                style: TextStyle(color: colors.dangerForeground),
              ),
              backgroundColor: colors.danger,
            ),
          );
        }
      } finally {
        if (mounted) {
          setState(() => _acaoEmAndamento = false);
        }
      }
    } finally {
      nomeController.dispose();
      motivoController.dispose();
    }
  }

  Future<void> _abrirDialogVincularGrupoExistente() async {
    if (_acaoEmAndamento) return;
    final colors = context.tfColors;
    List<NotaSapGrupo> grupos;
    try {
      grupos = await _service.listarGruposAtivos();
    } catch (e) {
      debugPrint('[NotaWorkspaceGruposTab] Erro ao listar grupos ativos: $e');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              'Não foi possível listar os grupos ativos. Tente novamente.',
              style: TextStyle(color: colors.dangerForeground),
            ),
            backgroundColor: colors.danger,
          ),
        );
      }
      return;
    }
    if (!mounted) return;

    if (grupos.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Nenhum grupo ativo disponível. Crie um novo grupo.',
          ),
        ),
      );
      return;
    }

    String? grupoEscolhidoId;

    final vinculou = await showDialog<bool>(
      context: context,
      builder: (ctx) {
        return StatefulBuilder(
          builder: (dlgContext, setDialogState) {
            final dlgColors = dlgContext.tfColors;
            return AlertDialog(
              backgroundColor: dlgColors.surface,
              title: Text(
                'Vincular a Grupo Existente',
                style: TextStyle(color: dlgColors.textPrimary),
              ),
              content: ConstrainedBox(
                constraints: BoxConstraints(
                  maxWidth: 480,
                  maxHeight: MediaQuery.sizeOf(dlgContext).height * 0.72,
                ),
                child: SizedBox(
                  width: double.maxFinite,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text(
                        'Selecione o grupo ativo ao qual deseja associar esta Nota SAP:',
                        style: TextStyle(
                          fontSize: 13,
                          color: dlgColors.textSecondary,
                        ),
                      ),
                      const SizedBox(height: 12),
                      DropdownButtonFormField<String>(
                        isExpanded: true,
                        decoration: const InputDecoration(
                          labelText: 'Grupo de Destino',
                          border: OutlineInputBorder(),
                        ),
                        items: grupos.map((g) {
                          return DropdownMenuItem(
                            value: g.id,
                            child: Text(
                              '${g.nome} (${g.previsaoCompacta})',
                              overflow: TextOverflow.ellipsis,
                            ),
                          );
                        }).toList(),
                        onChanged: (val) =>
                            setDialogState(() => grupoEscolhidoId = val),
                      ),
                    ],
                  ),
                ),
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.of(ctx).pop(false),
                  child: const Text('Cancelar'),
                ),
                ElevatedButton(
                  onPressed: grupoEscolhidoId != null
                      ? () => Navigator.of(ctx).pop(true)
                      : null,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: dlgColors.primary,
                    foregroundColor: dlgColors.primaryForeground,
                  ),
                  child: const Text('Vincular Nota'),
                ),
              ],
            );
          },
        );
      },
    );

    if (!mounted) return;
    if (vinculou == true && grupoEscolhidoId != null) {
      setState(() => _acaoEmAndamento = true);
      try {
        final user = widget.usuario ?? AuthServiceSimples().currentUser;
        await _service.adicionarNotaAoGrupo(
          grupoId: grupoEscolhidoId!,
          notaSapId: widget.nota.id,
          motivoVinculo: 'Vinculada via workspace da Nota',
          usuarioId: user?.id,
          usuarioNome: user?.nome ?? user?.email,
        );
        if (!mounted) return;
        await _carregarDados();
        if (!mounted) return;
        widget.onAtualizacao?.call();
      } catch (e) {
        debugPrint('[NotaWorkspaceGruposTab] Erro ao vincular nota ao grupo: $e');
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(
                'Não foi possível vincular a nota ao grupo. Tente novamente.',
                style: TextStyle(color: colors.dangerForeground),
              ),
              backgroundColor: colors.danger,
            ),
          );
        }
      } finally {
        if (mounted) {
          setState(() => _acaoEmAndamento = false);
        }
      }
    }
  }

  Set<String> _obterLocaisFiltro() {
    final locais = <String>{};
    if (widget.nota.local != null && widget.nota.local!.trim().isNotEmpty) {
      locais.add(widget.nota.local!.trim().toLowerCase());
    }
    final prefixo8 = NotaSapSimilaridadeService.extrairPrefixoInstalacao8(widget.nota.localInstalacao);
    if (prefixo8 != null && prefixo8.trim().isNotEmpty) {
      locais.add(prefixo8.trim().toLowerCase());
    }
    if (widget.nota.localInstalacao != null && widget.nota.localInstalacao!.trim().isNotEmpty) {
      final partes = widget.nota.localInstalacao!.trim().split('-');
      if (partes.length >= 3) {
        locais.add(partes[2].trim().toLowerCase());
      }
      locais.add(widget.nota.localInstalacao!.trim().toLowerCase());
    }
    return locais;
  }

  Future<void> _abrirDialogAdicionarNotaAoGrupo() async {
    final grupo = _grupoAtivo;
    if (_acaoEmAndamento || _buscandoNotas || grupo == null) return;

    final colors = context.tfColors;
    setState(() {
      _buscandoNotas = true;
    });

    try {
      // 1. Buscar todas as notas abertas disponíveis
      final todasNotas = await _notaSAPService.getAllNotas(
        filtroTipoNota: 'abertas',
        limit: 1000,
      );
      if (!mounted) return;

      // 2. Filtrar notas que já estão no grupo ou são a nota em análise
      final idsExcluir = <String>{
        widget.nota.id,
        widget.nota.nota,
        ..._itens.map((i) => i.notaSapId),
        ..._itens.where((i) => i.nota != null).map((i) => i.nota!.id),
        ..._itens.where((i) => i.nota != null).map((i) => i.nota!.nota),
      };

      var notasDisponiveis = todasNotas.where((n) {
        if (idsExcluir.contains(n.id) || idsExcluir.contains(n.nota)) {
          return false;
        }
        final status = n.statusSistema?.toUpperCase() ?? '';
        if (status.contains('MSEN') ||
            status.contains('CONC') ||
            status.contains('ENCE') ||
            status.contains('CANC')) {
          return false;
        }
        return true;
      }).toList();

      // 3. Restringir ao mesmo local da nota, seguindo o padrão de vincular nota à tarefa
      final locaisFiltro = _obterLocaisFiltro();
      if (locaisFiltro.isNotEmpty) {
        final notasDoMesmoLocal = notasDisponiveis.where((n) {
          final nLocalRaw = (n.local ?? '').trim().toLowerCase();
          final nInstalacaoRaw = (n.localInstalacao ?? '').trim().toLowerCase();
          final nPrefixo8 = NotaSapSimilaridadeService.extrairPrefixoInstalacao8(n.localInstalacao)?.toLowerCase();

          return locaisFiltro.any((loc) =>
              (nPrefixo8 != null && (nPrefixo8 == loc || nPrefixo8.contains(loc) || loc.contains(nPrefixo8))) ||
              (nLocalRaw.isNotEmpty && (nLocalRaw.contains(loc) || loc.contains(nLocalRaw))) ||
              (nInstalacaoRaw.isNotEmpty && (nInstalacaoRaw.contains(loc) || loc.contains(nInstalacaoRaw))));
        }).toList();

        if (notasDoMesmoLocal.isNotEmpty) {
          notasDisponiveis = notasDoMesmoLocal;
        } else {
          notasDisponiveis = [];
        }
      }

      if (mounted) {
        setState(() {
          _buscandoNotas = false;
        });
      }

      if (notasDisponiveis.isEmpty) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(
                'Todas as notas já estão vinculadas ou não há notas disponíveis para este local',
                style: TextStyle(color: colors.warningForeground),
              ),
              backgroundColor: colors.warning,
            ),
          );
        }
        return;
      }

      if (!mounted) return;

      // 4. Mostrar o diálogo com opções filtradas de notas
      final notasSelecionadas = await showDialog<List<NotaSAP>>(
        context: context,
        builder: (context) => NotaSAPSelectionDialog(
          notas: notasDisponiveis,
          title: 'Adicionar Nota ao Grupo',
          taskTarefa: 'Nota ${widget.nota.nota}${widget.nota.local != null ? ' - ${widget.nota.local}' : ''}',
        ),
      );

      if (!mounted) return;
      if (notasSelecionadas != null && notasSelecionadas.isNotEmpty) {
        setState(() => _acaoEmAndamento = true);
        try {
          final user = widget.usuario ?? AuthServiceSimples().currentUser;
          var sucesso = 0;
          final falhas = <String>[];

          for (final notaSel in notasSelecionadas) {
            try {
              await _service.adicionarNotaAoGrupo(
                grupoId: grupo.id,
                notaSapId: notaSel.id,
                motivoVinculo: 'Intervenção conjunta programada',
                usuarioId: user?.id,
                usuarioNome: user?.nome ?? user?.email,
              );
              sucesso++;
            } catch (e) {
              debugPrint(
                '[NotaWorkspaceGruposTab] Erro ao adicionar nota ${notaSel.nota}: $e',
              );
              falhas.add('Nota ${notaSel.nota}');
            }
          }

          if (!mounted) return;
          await _carregarDados();
          if (!mounted) return;
          widget.onAtualizacao?.call();

          if (sucesso > 0) {
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(
                content: Text(
                  sucesso == 1
                      ? 'Nota ${notasSelecionadas.first.nota} vinculada com sucesso'
                      : '$sucesso notas vinculadas com sucesso',
                  style: TextStyle(color: colors.successForeground),
                ),
                backgroundColor: colors.success,
              ),
            );
          }
          if (falhas.isNotEmpty) {
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(
                content: Text(
                  'Não foi possível vincular: ${falhas.join(", ")}.',
                  style: TextStyle(color: colors.warningForeground),
                ),
                backgroundColor: colors.warning,
              ),
            );
          }
        } finally {
          if (mounted) {
            setState(() => _acaoEmAndamento = false);
          }
        }
      }
    } catch (e) {
      debugPrint('[NotaWorkspaceGruposTab] Erro ao buscar notas disponíveis: $e');
      if (mounted) {
        setState(() {
          _buscandoNotas = false;
        });
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              'Não foi possível buscar notas disponíveis. Tente novamente.',
              style: TextStyle(color: colors.dangerForeground),
            ),
            backgroundColor: colors.danger,
          ),
        );
      }
    }
  }

  Future<void> _abrirDialogAlterarPrevisao() async {
    final grupo = _grupoAtivo;
    if (_acaoEmAndamento || grupo == null) return;
    final colors = context.tfColors;
    int? mes = grupo.mesProgramacaoPrevisto;
    int? ano = mes == null
        ? null
        : (grupo.anoProgramacaoPrevisto ?? DateTime.now().year);
    final opcoesAno = _gerarOpcoesAno(ano);
    final motivoController =
        TextEditingController(text: grupo.motivoPrevisao ?? '');

    bool? alterou;
    try {
      alterou = await showDialog<bool>(
        context: context,
        builder: (ctx) {
          return StatefulBuilder(
            builder: (dlgContext, setDialogState) {
              final dlgColors = dlgContext.tfColors;
              final campoMes = DropdownButtonFormField<int?>(
                isExpanded: true,
                initialValue: mes,
                decoration: const InputDecoration(
                  labelText: 'Mês Previsto',
                  border: OutlineInputBorder(),
                ),
                items: [
                  const DropdownMenuItem(
                    value: null,
                    child: Text('Sem previsão', overflow: TextOverflow.ellipsis),
                  ),
                  ...List.generate(12, (i) {
                    const meses = [
                      '01 - Jan',
                      '02 - Fev',
                      '03 - Mar',
                      '04 - Abr',
                      '05 - Mai',
                      '06 - Jun',
                      '07 - Jul',
                      '08 - Ago',
                      '09 - Set',
                      '10 - Out',
                      '11 - Nov',
                      '12 - Dez',
                    ];
                    return DropdownMenuItem(
                      value: i + 1,
                      child: Text(meses[i], overflow: TextOverflow.ellipsis),
                    );
                  }),
                ],
                onChanged: (val) {
                  setDialogState(() {
                    mes = val;
                    if (mes != null && ano == null) {
                      ano = DateTime.now().year;
                    } else if (mes == null) {
                      ano = null;
                    }
                  });
                },
              );
              final campoAno = DropdownButtonFormField<int?>(
                isExpanded: true,
                initialValue: ano,
                decoration: const InputDecoration(
                  labelText: 'Ano',
                  border: OutlineInputBorder(),
                ),
                items: [
                  const DropdownMenuItem(value: null, child: Text('—')),
                  ...opcoesAno.map((a) {
                    return DropdownMenuItem(
                      value: a,
                      child: Text(a.toString()),
                    );
                  }),
                ],
                onChanged:
                    mes == null ? null : (val) => setDialogState(() => ano = val),
              );

              return AlertDialog(
                backgroundColor: dlgColors.surface,
                title: Row(
                  children: [
                    Icon(Icons.calendar_month_outlined, color: dlgColors.primary),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        'Alterar Previsão de Programação',
                        style: TextStyle(color: dlgColors.textPrimary),
                      ),
                    ),
                  ],
                ),
                content: ConstrainedBox(
                  constraints: BoxConstraints(
                    maxWidth: 440,
                    maxHeight: MediaQuery.sizeOf(dlgContext).height * 0.72,
                  ),
                  child: SizedBox(
                    width: double.maxFinite,
                    child: SingleChildScrollView(
                      child: LayoutBuilder(
                        builder: (_, box) {
                          final empilhar = box.maxWidth < 340;
                          return Column(
                            mainAxisSize: MainAxisSize.min,
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              Text(
                                'A previsão é um planejamento macro (Mês/Ano) e não afeta a criação de tarefas.',
                                style: TextStyle(
                                  fontSize: 12,
                                  color: dlgColors.textSecondary,
                                ),
                              ),
                              const SizedBox(height: 16),
                              if (empilhar) ...[
                                campoMes,
                                const SizedBox(height: 12),
                                campoAno,
                              ] else
                                Row(
                                  children: [
                                    Expanded(child: campoMes),
                                    const SizedBox(width: 12),
                                    Expanded(child: campoAno),
                                  ],
                                ),
                              const SizedBox(height: 12),
                              TextField(
                                controller: motivoController,
                                decoration: const InputDecoration(
                                  labelText: 'Motivo da Previsão / Alteração',
                                  hintText:
                                      'Ex: Janela operacional em desligamento',
                                  border: OutlineInputBorder(),
                                ),
                              ),
                            ],
                          );
                        },
                      ),
                    ),
                  ),
                ),
                actions: [
                  TextButton(
                    onPressed: () => Navigator.of(ctx).pop(false),
                    child: const Text('Cancelar'),
                  ),
                  ElevatedButton(
                    onPressed: () => Navigator.of(ctx).pop(true),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: dlgColors.primary,
                      foregroundColor: dlgColors.primaryForeground,
                    ),
                    child: const Text('Salvar Previsão'),
                  ),
                ],
              );
            },
          );
        },
      );

      if (!mounted || alterou != true) return;
      setState(() => _acaoEmAndamento = true);
      try {
        final user = widget.usuario ?? AuthServiceSimples().currentUser;
        await _service.alterarPrevisao(
          grupoId: grupo.id,
          mes: mes,
          ano: mes == null ? null : ano,
          motivo: motivoController.text.trim().isEmpty
              ? null
              : motivoController.text.trim(),
          usuarioId: user?.id,
          usuarioNome: user?.nome ?? user?.email,
        );
        if (!mounted) return;
        await _carregarDados();
        if (!mounted) return;
        widget.onAtualizacao?.call();
      } catch (e) {
        debugPrint('[NotaWorkspaceGruposTab] Erro ao alterar previsão: $e');
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(
                'Não foi possível alterar a previsão. Tente novamente.',
                style: TextStyle(color: colors.dangerForeground),
              ),
              backgroundColor: colors.danger,
            ),
          );
        }
      } finally {
        if (mounted) {
          setState(() => _acaoEmAndamento = false);
        }
      }
    } finally {
      motivoController.dispose();
    }
  }

  Future<void> _abrirDialogHistoricoPrevisoes() async {
    final grupo = _grupoAtivo;
    if (_acaoEmAndamento || grupo == null) return;
    final colors = context.tfColors;

    List<NotaSapGrupoPrevisaoHist> hist;
    try {
      hist = await _service.buscarHistoricoPrevisao(grupo.id);
    } catch (e) {
      debugPrint(
        '[NotaWorkspaceGruposTab] Erro ao buscar histórico de previsões: $e',
      );
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              'Não foi possível carregar o histórico de previsões. Tente novamente.',
              style: TextStyle(color: colors.dangerForeground),
            ),
            backgroundColor: colors.danger,
          ),
        );
      }
      return;
    }
    if (!mounted) return;

    await showDialog<void>(
      context: context,
      builder: (ctx) {
        final dlgColors = ctx.tfColors;
        return AlertDialog(
          backgroundColor: dlgColors.surface,
          title: Row(
            children: [
              Icon(Icons.history_outlined, color: dlgColors.primary),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  'Histórico de Previsões',
                  style: TextStyle(color: dlgColors.textPrimary),
                ),
              ),
            ],
          ),
          content: ConstrainedBox(
            constraints: BoxConstraints(
              maxWidth: 480,
              maxHeight: (MediaQuery.sizeOf(ctx).height * 0.6).clamp(160.0, 360.0),
            ),
            child: SizedBox(
              width: double.maxFinite,
              child: hist.isEmpty
                  ? Padding(
                      padding: const EdgeInsets.all(24.0),
                      child: Text(
                        'Nenhuma reprogramação registrada.',
                        textAlign: TextAlign.center,
                        style: TextStyle(color: dlgColors.textSecondary),
                      ),
                    )
                  : ListView.separated(
                      shrinkWrap: true,
                      itemCount: hist.length,
                      separatorBuilder: (_, __) => Divider(
                        height: 1,
                        color: dlgColors.borderSubtle,
                      ),
                      itemBuilder: (context, i) {
                        final h = hist[i];
                        return ListTile(
                          dense: true,
                          leading: Icon(
                            Icons.change_circle_outlined,
                            size: 20,
                            color: dlgColors.primary,
                          ),
                          title: Text(
                            h.transicaoTexto,
                            style: TextStyle(
                              fontWeight: FontWeight.w600,
                              fontSize: 13,
                              color: dlgColors.textPrimary,
                            ),
                          ),
                          subtitle: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              if (h.motivo != null)
                                Text(
                                  'Motivo: ${h.motivo}',
                                  style: TextStyle(
                                    fontSize: 11,
                                    color: dlgColors.textSecondary,
                                  ),
                                ),
                              if (h.alteradoEm != null)
                                Text(
                                  '${h.alteradoEm!.day.toString().padLeft(2, '0')}/${h.alteradoEm!.month.toString().padLeft(2, '0')}/${h.alteradoEm!.year}',
                                  style: TextStyle(
                                    fontSize: 10,
                                    color: dlgColors.textSecondary,
                                  ),
                                ),
                            ],
                          ),
                        );
                      },
                    ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(),
              child: const Text('Fechar'),
            ),
          ],
        );
      },
    );
  }

  Future<void> _removerNota(NotaSapGrupoItem item) async {
    final grupo = _grupoAtivo;
    if (_acaoEmAndamento || grupo == null) return;
    final colors = context.tfColors;

    final conf = await showDialog<bool>(
      context: context,
      builder: (ctx) {
        final dlgColors = ctx.tfColors;
        return AlertDialog(
          backgroundColor: dlgColors.surface,
          title: Text(
            'Remover Nota do Grupo',
            style: TextStyle(color: dlgColors.textPrimary),
          ),
          content: Text(
            'Deseja desvincular a Nota ${item.nota?.nota ?? item.notaSapId} deste grupo?',
            style: TextStyle(color: dlgColors.textSecondary),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(false),
              child: const Text('Cancelar'),
            ),
            ElevatedButton(
              onPressed: () => Navigator.of(ctx).pop(true),
              style: ElevatedButton.styleFrom(
                backgroundColor: dlgColors.danger,
                foregroundColor: dlgColors.dangerForeground,
              ),
              child: const Text('Remover'),
            ),
          ],
        );
      },
    );

    if (!mounted || conf != true) return;
    setState(() => _acaoEmAndamento = true);
    try {
      await _service.removerNotaDoGrupo(
        grupoId: grupo.id,
        notaSapId: item.notaSapId,
      );
      if (!mounted) return;
      await _carregarDados();
      if (!mounted) return;
      widget.onAtualizacao?.call();
    } catch (e) {
      debugPrint('[NotaWorkspaceGruposTab] Erro ao remover nota: $e');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              'Não foi possível remover a nota do grupo. Tente novamente.',
              style: TextStyle(color: colors.dangerForeground),
            ),
            backgroundColor: colors.danger,
          ),
        );
      }
    } finally {
      if (mounted) {
        setState(() => _acaoEmAndamento = false);
      }
    }
  }

  Future<void> _encerrarGrupo() async {
    final grupo = _grupoAtivo;
    if (_acaoEmAndamento || grupo == null) return;
    final colors = context.tfColors;

    final conf = await showDialog<bool>(
      context: context,
      builder: (ctx) {
        final dlgColors = ctx.tfColors;
        return AlertDialog(
          backgroundColor: dlgColors.surface,
          title: Text(
            'Encerrar Grupo',
            style: TextStyle(color: dlgColors.textPrimary),
          ),
          content: Text(
            'Deseja marcar este grupo como encerrado? Ele deixará de ser ativo e suas notas poderão ser associadas a outros grupos futuros.',
            style: TextStyle(color: dlgColors.textSecondary),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(false),
              child: const Text('Cancelar'),
            ),
            ElevatedButton(
              onPressed: () => Navigator.of(ctx).pop(true),
              style: ElevatedButton.styleFrom(
                backgroundColor: dlgColors.primary,
                foregroundColor: dlgColors.primaryForeground,
              ),
              child: const Text('Encerrar'),
            ),
          ],
        );
      },
    );

    if (!mounted || conf != true) return;
    setState(() => _acaoEmAndamento = true);
    try {
      await _service.encerrarGrupo(grupo.id);
      if (!mounted) return;
      await _carregarDados();
      if (!mounted) return;
      widget.onAtualizacao?.call();
    } catch (e) {
      debugPrint('[NotaWorkspaceGruposTab] Erro ao encerrar grupo: $e');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              'Não foi possível encerrar o grupo. Tente novamente.',
              style: TextStyle(color: colors.dangerForeground),
            ),
            backgroundColor: colors.danger,
          ),
        );
      }
    } finally {
      if (mounted) {
        setState(() => _acaoEmAndamento = false);
      }
    }
  }

  // ===========================================================================
  // CONSTRUÇÃO VISUAL
  // ===========================================================================

  @override
  Widget build(BuildContext context) {
    final colors = context.tfColors;
    if (_isLoading) {
      return Center(child: CircularProgressIndicator(color: colors.primary));
    }

    if (_erro != null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24.0),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.error_outline, size: 36, color: colors.warning),
              const SizedBox(height: 12),
              Text(
                _erro!,
                textAlign: TextAlign.center,
                style: TextStyle(color: colors.textPrimary),
              ),
              const SizedBox(height: 16),
              ElevatedButton(
                onPressed: _carregarDados,
                style: ElevatedButton.styleFrom(
                  backgroundColor: colors.primary,
                  foregroundColor: colors.primaryForeground,
                ),
                child: const Text('Tentar Novamente'),
              ),
            ],
          ),
        ),
      );
    }

    if (_grupoAtivo == null) {
      return _buildEstadoSemGrupo(context);
    }

    return _buildEstadoComGrupo(context);
  }

  Widget _buildEstadoSemGrupo(BuildContext context) {
    final colors = context.tfColors;
    return SingleChildScrollView(
      padding: const EdgeInsets.all(24),
      child: Center(
        child: Container(
          constraints: const BoxConstraints(maxWidth: 640),
          padding: const EdgeInsets.all(24),
          decoration: BoxDecoration(
            color: colors.surface,
            borderRadius: BorderRadius.circular(TFRadius.r12),
            border: Border.all(color: colors.borderSubtle),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: colors.primary.withValues(alpha: 0.08),
                  shape: BoxShape.circle,
                ),
                child: Icon(Icons.hub_outlined, size: 40, color: colors.primary),
              ),
              const SizedBox(height: 16),
              Text(
                'Nota Sem Vínculo de Programação Conjunta',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.bold,
                  color: colors.textPrimary,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                'O vínculo agrupa Notas SAP de um mesmo ativo ou local para intervenção unificada, permitindo registrar a previsão macro de programação (Mês/Ano).',
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 13, color: colors.textSecondary),
              ),
              const SizedBox(height: 24),
              Wrap(
                alignment: WrapAlignment.center,
                spacing: 12,
                runSpacing: 12,
                children: [
                  ElevatedButton.icon(
                    onPressed: _acaoEmAndamento ? null : _abrirDialogCriarGrupo,
                    icon: const Icon(Icons.add, size: 16),
                    label: const Text('Criar Novo Grupo'),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: colors.primary,
                      foregroundColor: colors.primaryForeground,
                    ),
                  ),
                  OutlinedButton.icon(
                    onPressed: _acaoEmAndamento
                        ? null
                        : _abrirDialogVincularGrupoExistente,
                    icon: const Icon(Icons.link, size: 16),
                    label: const Text('Vincular a Grupo Existente'),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildEstadoComGrupo(BuildContext context) {
    final g = _grupoAtivo!;
    final isAtrasada = g.isPrevisaoUltrapassada();
    final colors = context.tfColors;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final warningText = isDark ? colors.warning : TFPrimitiveColors.amber700;
    final successText = isDark ? colors.success : TFPrimitiveColors.green700;

    return LayoutBuilder(
      builder: (context, constraints) {
        final isNarrowLight =
            ThemeService.getCurrentTheme() == AppTheme.light &&
            constraints.maxWidth < TFBreakpoints.xs;

        return SingleChildScrollView(
          padding: EdgeInsets.all(isNarrowLight ? 16 : 24),
          child: Center(
            child: Container(
              constraints: const BoxConstraints(maxWidth: 800),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  // Cabeçalho Principal: Grupo
                  Container(
                    padding: EdgeInsets.all(isNarrowLight ? 16 : 20),
                    decoration: BoxDecoration(
                      color: colors.surface,
                      borderRadius: BorderRadius.circular(TFRadius.r12),
                      border: Border.all(color: colors.borderSubtle),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        if (isNarrowLight)
                          Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Padding(
                                    padding: const EdgeInsets.only(top: 2),
                                    child: Icon(
                                      Icons.hub_outlined,
                                      color: colors.primary,
                                      size: 24,
                                    ),
                                  ),
                                  const SizedBox(width: 10),
                                  Expanded(
                                    child: Text(
                                      'GRUPO: ${g.nome.toUpperCase()}',
                                      style: TextStyle(
                                        fontSize: 16,
                                        fontWeight: FontWeight.bold,
                                        color: colors.textPrimary,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 8),
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 10,
                                  vertical: 4,
                                ),
                                decoration: BoxDecoration(
                                  color: colors.successBackground,
                                  borderRadius: BorderRadius.circular(6),
                                  border: Border.all(
                                    color: colors.success.withValues(alpha: 0.45),
                                  ),
                                ),
                                child: Text(
                                  g.statusGrupo.label,
                                  style: TextStyle(
                                    fontSize: 11,
                                    fontWeight: FontWeight.w700,
                                    color: successText,
                                  ),
                                ),
                              ),
                            ],
                          )
                        else
                          Row(
                            children: [
                              Icon(
                                Icons.hub_outlined,
                                color: colors.primary,
                                size: 24,
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: Text(
                                  'GRUPO: ${g.nome.toUpperCase()}',
                                  style: TextStyle(
                                    fontSize: 16,
                                    fontWeight: FontWeight.bold,
                                    color: colors.textPrimary,
                                  ),
                                ),
                              ),
                              const SizedBox(width: 8),
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 10,
                                  vertical: 4,
                                ),
                                decoration: BoxDecoration(
                                  color: colors.successBackground,
                                  borderRadius: BorderRadius.circular(6),
                                  border: Border.all(
                                    color: colors.success.withValues(alpha: 0.45),
                                  ),
                                ),
                                child: Text(
                                  g.statusGrupo.label,
                                  style: TextStyle(
                                    fontSize: 11,
                                    fontWeight: FontWeight.w700,
                                    color: successText,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        if (g.descricao != null && g.descricao!.isNotEmpty) ...[
                          const SizedBox(height: 8),
                          Text(
                            g.descricao!,
                            style: TextStyle(
                              fontSize: 13,
                              color: colors.textSecondary,
                            ),
                          ),
                        ],
                        if (g.motivo != null && g.motivo!.isNotEmpty) ...[
                          const SizedBox(height: 4),
                          Text(
                            g.motivo!,
                            style: TextStyle(
                              fontSize: 12,
                              color: colors.textSecondary,
                            ),
                          ),
                        ],
                        const SizedBox(height: 16),
                        Divider(height: 1, color: colors.borderSubtle),
                        const SizedBox(height: 16),

                        // Bloco Previsão de Programação
                        if (isNarrowLight)
                          Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              Text(
                                'PREVISÃO DE PROGRAMAÇÃO',
                                style: TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w700,
                                  color: colors.textSecondary,
                                ),
                              ),
                              const SizedBox(height: 4),
                              Wrap(
                                crossAxisAlignment: WrapCrossAlignment.center,
                                spacing: 8,
                                runSpacing: 6,
                                children: [
                                  Text(
                                    g.previsaoFormatada.toUpperCase(),
                                    style: TextStyle(
                                      fontSize: 16,
                                      fontWeight: FontWeight.w800,
                                      color: g.temPrevisao
                                          ? colors.primary
                                          : colors.textSecondary,
                                    ),
                                  ),
                                  if (isAtrasada)
                                    Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 8,
                                        vertical: 2,
                                      ),
                                      decoration: BoxDecoration(
                                        color: colors.warningBackground,
                                        borderRadius: BorderRadius.circular(6),
                                        border: Border.all(
                                          color: colors.warning
                                              .withValues(alpha: 0.45),
                                        ),
                                      ),
                                      child: Row(
                                        mainAxisSize: MainAxisSize.min,
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Padding(
                                            padding:
                                                const EdgeInsets.only(top: 2),
                                            child: Icon(
                                              Icons.warning_amber_rounded,
                                              size: 12,
                                              color: warningText,
                                            ),
                                          ),
                                          const SizedBox(width: 4),
                                          Flexible(
                                            child: Text(
                                              'Previsão ultrapassada',
                                              style: TextStyle(
                                                fontSize: 10,
                                                fontWeight: FontWeight.w600,
                                                color: isNarrowLight
                                                    ? const Color(0xFF1E293B)
                                                    : colors.textPrimary,
                                              ),
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                ],
                              ),
                              if (isAtrasada) ...[
                                const SizedBox(height: 4),
                                Text(
                                  'Mês previsto já decorrido sem programação completa',
                                  style: TextStyle(
                                    fontSize: 11,
                                    color: isNarrowLight
                                        ? const Color(0xFF1E293B)
                                        : colors.textPrimary,
                                    fontWeight: FontWeight.w500,
                                  ),
                                ),
                              ],
                              if (g.motivoPrevisao != null) ...[
                                const SizedBox(height: 4),
                                Text(
                                  'Motivo: ${g.motivoPrevisao}',
                                  style: TextStyle(
                                    fontSize: 12,
                                    color: colors.textSecondary,
                                    fontStyle: FontStyle.italic,
                                  ),
                                ),
                              ],
                              const SizedBox(height: 12),
                              Row(
                                children: [
                                  Expanded(
                                    child: OutlinedButton.icon(
                                      onPressed: _acaoEmAndamento
                                          ? null
                                          : _abrirDialogAlterarPrevisao,
                                      icon: const Icon(
                                        Icons.edit_calendar_outlined,
                                        size: 14,
                                      ),
                                      label: Text(
                                        g.temPrevisao
                                            ? 'Alterar Previsão'
                                            : 'Definir Previsão',
                                        softWrap: true,
                                        textAlign: TextAlign.center,
                                      ),
                                      style: OutlinedButton.styleFrom(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 10,
                                          vertical: 10,
                                        ),
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  IconButton(
                                    onPressed: _abrirDialogHistoricoPrevisoes,
                                    icon: const Icon(Icons.history, size: 18),
                                    tooltip: 'Histórico de Previsões',
                                  ),
                                ],
                              ),
                            ],
                          )
                        else
                          Wrap(
                            alignment: WrapAlignment.spaceBetween,
                            crossAxisAlignment: WrapCrossAlignment.center,
                            spacing: 12,
                            runSpacing: 12,
                            children: [
                              Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    'PREVISÃO DE PROGRAMAÇÃO',
                                    style: TextStyle(
                                      fontSize: 11,
                                      fontWeight: FontWeight.w700,
                                      color: colors.textSecondary,
                                    ),
                                  ),
                                  const SizedBox(height: 4),
                                  Wrap(
                                    crossAxisAlignment:
                                        WrapCrossAlignment.center,
                                    spacing: 8,
                                    runSpacing: 4,
                                    children: [
                                      Text(
                                        g.previsaoFormatada.toUpperCase(),
                                        style: TextStyle(
                                          fontSize: 16,
                                          fontWeight: FontWeight.w800,
                                          color: g.temPrevisao
                                              ? colors.primary
                                              : colors.textSecondary,
                                        ),
                                      ),
                                      if (isAtrasada)
                                        Container(
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 8,
                                            vertical: 2,
                                          ),
                                          decoration: BoxDecoration(
                                            color: colors.warningBackground,
                                            borderRadius:
                                                BorderRadius.circular(6),
                                            border: Border.all(
                                              color: colors.warning
                                                  .withValues(alpha: 0.45),
                                            ),
                                          ),
                                          child: Row(
                                            mainAxisSize: MainAxisSize.min,
                                            children: [
                                              Icon(
                                                Icons.warning_amber_rounded,
                                                size: 12,
                                                color: warningText,
                                              ),
                                              const SizedBox(width: 4),
                                              Flexible(
                                                child: Text(
                                                  'Previsão ultrapassada',
                                                  style: TextStyle(
                                                    fontSize: 10,
                                                    fontWeight: FontWeight.w600,
                                                    color: warningText,
                                                  ),
                                                ),
                                              ),
                                            ],
                                          ),
                                        ),
                                    ],
                                  ),
                                  if (isAtrasada) ...[
                                    const SizedBox(height: 2),
                                    Text(
                                      'Mês previsto já decorrido sem programação completa',
                                      style: TextStyle(
                                        fontSize: 11,
                                        color: warningText,
                                        fontWeight: FontWeight.w500,
                                      ),
                                    ),
                                  ],
                                  if (g.motivoPrevisao != null) ...[
                                    const SizedBox(height: 4),
                                    Text(
                                      'Motivo: ${g.motivoPrevisao}',
                                      style: TextStyle(
                                        fontSize: 12,
                                        color: colors.textSecondary,
                                        fontStyle: FontStyle.italic,
                                      ),
                                    ),
                                  ],
                                ],
                              ),
                              Wrap(
                                spacing: 8,
                                runSpacing: 8,
                                crossAxisAlignment: WrapCrossAlignment.center,
                                children: [
                                  OutlinedButton.icon(
                                    onPressed: _acaoEmAndamento
                                        ? null
                                        : _abrirDialogAlterarPrevisao,
                                    icon: const Icon(
                                      Icons.edit_calendar_outlined,
                                      size: 14,
                                    ),
                                    label: Text(
                                      g.temPrevisao
                                          ? 'Alterar Previsão'
                                          : 'Definir Previsão',
                                    ),
                                  ),
                                  IconButton(
                                    onPressed: _abrirDialogHistoricoPrevisoes,
                                    icon: const Icon(Icons.history, size: 18),
                                    tooltip: 'Histórico de Previsões',
                                  ),
                                ],
                              ),
                            ],
                          ),

                        const SizedBox(height: 16),
                        Divider(height: 1, color: colors.borderSubtle),
                        const SizedBox(height: 16),

                        // Situação Derivada de Programação
                        if (_statusProgramacao != null)
                          isNarrowLight
                              ? Column(
                                  crossAxisAlignment:
                                      CrossAxisAlignment.stretch,
                                  children: [
                                    Row(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Padding(
                                          padding:
                                              const EdgeInsets.only(top: 2),
                                          child: Icon(
                                            Icons.checklist_rtl_outlined,
                                            size: 18,
                                            color: colors.primary,
                                          ),
                                        ),
                                        const SizedBox(width: 8),
                                        Expanded(
                                          child: Text(
                                            _statusProgramacao!.resumoFormatado,
                                            style: TextStyle(
                                              fontSize: 13,
                                              fontWeight: FontWeight.w600,
                                              color: colors.textPrimary,
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                    const SizedBox(height: 8),
                                    Align(
                                      alignment: Alignment.centerLeft,
                                      child: TextButton(
                                        onPressed: _acaoEmAndamento
                                            ? null
                                            : _encerrarGrupo,
                                        style: TextButton.styleFrom(
                                          foregroundColor: colors.textSecondary,
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 12,
                                            vertical: 8,
                                          ),
                                        ),
                                        child: const Text(
                                          'Encerrar Grupo',
                                          softWrap: true,
                                        ),
                                      ),
                                    ),
                                  ],
                                )
                              : Row(
                                  children: [
                                    Icon(
                                      Icons.checklist_rtl_outlined,
                                      size: 18,
                                      color: colors.primary,
                                    ),
                                    const SizedBox(width: 8),
                                    Expanded(
                                      child: Text(
                                        _statusProgramacao!.resumoFormatado,
                                        style: TextStyle(
                                          fontSize: 13,
                                          fontWeight: FontWeight.w600,
                                          color: colors.textPrimary,
                                        ),
                                      ),
                                    ),
                                    const SizedBox(width: 8),
                                    TextButton(
                                      onPressed: _acaoEmAndamento
                                          ? null
                                          : _encerrarGrupo,
                                      style: TextButton.styleFrom(
                                        foregroundColor: colors.textSecondary,
                                      ),
                                      child: const Text('Encerrar Grupo'),
                                    ),
                                  ],
                                ),
                      ],
                    ),
                  ),

                  SizedBox(height: isNarrowLight ? 20 : 24),

                  // Seção: NOTAS VINCULADAS PARA PROGRAMAÇÃO
                  if (isNarrowLight)
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Expanded(
                              child: Text(
                                'NOTAS VINCULADAS PARA PROGRAMAÇÃO',
                                style: TextStyle(
                                  fontSize: 14,
                                  fontWeight: FontWeight.w700,
                                  color: colors.textPrimary,
                                ),
                              ),
                            ),
                            const SizedBox(width: 8),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 8,
                                vertical: 2,
                              ),
                              decoration: BoxDecoration(
                                color: colors.surfaceSecondary,
                                borderRadius: BorderRadius.circular(10),
                                border: Border.all(color: colors.borderSubtle),
                              ),
                              child: Text(
                                '${_itens.length}',
                                style: TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w700,
                                  color: colors.textPrimary,
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 10),
                        SizedBox(
                          width: double.infinity,
                          child: ElevatedButton.icon(
                            onPressed: _buscandoNotas || _acaoEmAndamento
                                ? null
                                : _abrirDialogAdicionarNotaAoGrupo,
                            icon: _buscandoNotas
                                ? SizedBox(
                                    width: 14,
                                    height: 14,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2,
                                      color: colors.primaryForeground,
                                    ),
                                  )
                                : const Icon(Icons.add, size: 14),
                            label: Text(
                              _buscandoNotas
                                  ? 'Buscando...'
                                  : 'Adicionar Nota',
                              softWrap: true,
                              textAlign: TextAlign.center,
                            ),
                            style: ElevatedButton.styleFrom(
                              backgroundColor: colors.primary,
                              foregroundColor: colors.primaryForeground,
                              padding: const EdgeInsets.symmetric(
                                horizontal: 14,
                                vertical: 10,
                              ),
                            ),
                          ),
                        ),
                      ],
                    )
                  else
                    Row(
                      children: [
                        Expanded(
                          child: Row(
                            children: [
                              Flexible(
                                child: Text(
                                  'NOTAS VINCULADAS PARA PROGRAMAÇÃO',
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    fontSize: 14,
                                    fontWeight: FontWeight.w700,
                                    color: colors.textPrimary,
                                  ),
                                ),
                              ),
                              const SizedBox(width: 8),
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 8,
                                  vertical: 2,
                                ),
                                decoration: BoxDecoration(
                                  color: colors.surfaceSecondary,
                                  borderRadius: BorderRadius.circular(10),
                                  border: Border.all(color: colors.borderSubtle),
                                ),
                                child: Text(
                                  '${_itens.length}',
                                  style: TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w700,
                                    color: colors.textPrimary,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 8),
                        ElevatedButton.icon(
                          onPressed: _buscandoNotas || _acaoEmAndamento
                              ? null
                              : _abrirDialogAdicionarNotaAoGrupo,
                          icon: _buscandoNotas
                              ? SizedBox(
                                  width: 14,
                                  height: 14,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                    color: colors.primaryForeground,
                                  ),
                                )
                              : const Icon(Icons.add, size: 14),
                          label: Text(
                            _buscandoNotas ? 'Buscando...' : 'Adicionar Nota',
                          ),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: colors.primary,
                            foregroundColor: colors.primaryForeground,
                            visualDensity: VisualDensity.compact,
                          ),
                        ),
                      ],
                    ),

                  const SizedBox(height: 12),

                  // Lista de Cards das Notas Vinculadas
                  ..._itens.map(
                    (item) => _buildCardNotaItem(
                      context,
                      item,
                      isNarrowLight: isNarrowLight,
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _buildCardNotaItem(
    BuildContext context,
    NotaSapGrupoItem item, {
    bool isNarrowLight = false,
  }) {
    final nota = item.nota;
    final isAtual = item.notaSapId == widget.nota.id;
    final isProg = item.isProgramada;
    final colors = context.tfColors;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final successText = isDark ? colors.success : TFPrimitiveColors.green700;
    final infoText = colors.info;
    final cardBg = isAtual
        ? colors.primary.withValues(alpha: isDark ? 0.14 : 0.06)
        : colors.surface;
    final naoProgramadaTextColor = isNarrowLight
        ? const Color(0xFF1E293B)
        : (isDark ? colors.warning : TFPrimitiveColors.amber700);

    if (isNarrowLight) {
      return Container(
        margin: const EdgeInsets.only(bottom: 10),
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: cardBg,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(
            color: isAtual
                ? colors.primary.withValues(alpha: 0.5)
                : colors.borderSubtle,
            width: isAtual ? 1.5 : 1.0,
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: isProg
                        ? colors.successBackground
                        : colors.surfaceSecondary,
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Icon(
                    isProg ? Icons.task_alt : Icons.description_outlined,
                    size: 20,
                    color: isProg ? successText : colors.primary,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    'Nota ${nota?.nota ?? item.notaSapId}',
                    style: TextStyle(
                      fontWeight: FontWeight.bold,
                      fontSize: 13,
                      color: colors.textPrimary,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                if (isAtual)
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 6,
                      vertical: 2,
                    ),
                    decoration: BoxDecoration(
                      color: colors.primary,
                      borderRadius: BorderRadius.circular(4),
                    ),
                    child: Text(
                      'Nota Atual',
                      style: TextStyle(
                        fontSize: 10,
                        color: colors.primaryForeground,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                if (isProg && item.tarefasVinculadas.isNotEmpty)
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 6,
                      vertical: 2,
                    ),
                    decoration: BoxDecoration(
                      color: colors.infoBackground,
                      borderRadius: BorderRadius.circular(4),
                      border: Border.all(
                        color: colors.info.withValues(alpha: 0.4),
                      ),
                    ),
                    child: Text(
                      'Tarefa #${item.tarefasVinculadas.first.id}',
                      style: TextStyle(
                        fontSize: 10,
                        fontWeight: FontWeight.w700,
                        color: infoText,
                      ),
                    ),
                  ),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 2,
                  ),
                  decoration: BoxDecoration(
                    color: isProg
                        ? colors.successBackground
                        : colors.warningBackground,
                    borderRadius: BorderRadius.circular(4),
                    border: Border.all(
                      color: (isProg ? colors.success : colors.warning)
                          .withValues(alpha: 0.45),
                    ),
                  ),
                  child: Text(
                    isProg ? 'Programada' : 'Ainda não programada',
                    style: TextStyle(
                      fontSize: 10,
                      fontWeight: FontWeight.w700,
                      color: isProg ? successText : naoProgramadaTextColor,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Text(
              nota?.descricao ?? 'Carregando descrição...',
              style: TextStyle(fontSize: 12, color: colors.textPrimary),
            ),
            if (nota?.equipamento != null || nota?.localInstalacao != null) ...[
              const SizedBox(height: 8),
              if (nota?.equipamento != null)
                Text(
                  'Ativo: ${nota!.equipamento}',
                  style: TextStyle(fontSize: 11, color: colors.textSecondary),
                ),
              if (nota?.equipamento != null && nota?.localInstalacao != null)
                const SizedBox(height: 2),
              if (nota?.localInstalacao != null)
                Text(
                  nota!.localInstalacao!,
                  style: TextStyle(fontSize: 11, color: colors.textSecondary),
                ),
            ],
            const SizedBox(height: 8),
            Divider(height: 1, color: colors.borderSubtle),
            const SizedBox(height: 4),
            if (!isAtual && nota != null)
              Wrap(
                alignment: WrapAlignment.spaceBetween,
                crossAxisAlignment: WrapCrossAlignment.center,
                spacing: 8,
                runSpacing: 4,
                children: [
                  TextButton.icon(
                    onPressed: () => _abrirDetalhesNota(nota),
                    icon: const Icon(Icons.open_in_new, size: 14),
                    label: const Text('Abrir Nota', softWrap: true),
                    style: TextButton.styleFrom(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 8,
                      ),
                      textStyle: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                  IconButton(
                    onPressed:
                        _acaoEmAndamento ? null : () => _removerNota(item),
                    icon: Icon(
                      Icons.link_off,
                      size: 18,
                      color: colors.danger,
                    ),
                    tooltip: 'Remover esta Nota do grupo',
                  ),
                ],
              )
            else
              Align(
                alignment: Alignment.centerRight,
                child: IconButton(
                  onPressed: _acaoEmAndamento ? null : () => _removerNota(item),
                  icon: Icon(
                    Icons.link_off,
                    size: 18,
                    color: colors.danger,
                  ),
                  tooltip: 'Remover esta Nota do grupo',
                ),
              ),
          ],
        ),
      );
    }

    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: cardBg,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(
          color: isAtual
              ? colors.primary.withValues(alpha: 0.5)
              : colors.borderSubtle,
          width: isAtual ? 1.5 : 1.0,
        ),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color:
                  isProg ? colors.successBackground : colors.surfaceSecondary,
              borderRadius: BorderRadius.circular(8),
            ),
            child: Icon(
              isProg ? Icons.task_alt : Icons.description_outlined,
              size: 20,
              color: isProg ? successText : colors.primary,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    Text(
                      'Nota ${nota?.nota ?? item.notaSapId}',
                      style: TextStyle(
                        fontWeight: FontWeight.bold,
                        fontSize: 13,
                        color: colors.textPrimary,
                      ),
                    ),
                    if (isAtual)
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 6,
                          vertical: 2,
                        ),
                        decoration: BoxDecoration(
                          color: colors.primary,
                          borderRadius: BorderRadius.circular(4),
                        ),
                        child: Text(
                          'Nota Atual',
                          style: TextStyle(
                            fontSize: 10,
                            color: colors.primaryForeground,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                    if (isProg && item.tarefasVinculadas.isNotEmpty)
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 6,
                          vertical: 2,
                        ),
                        decoration: BoxDecoration(
                          color: colors.infoBackground,
                          borderRadius: BorderRadius.circular(4),
                          border: Border.all(
                            color: colors.info.withValues(alpha: 0.4),
                          ),
                        ),
                        child: Text(
                          'Tarefa #${item.tarefasVinculadas.first.id}',
                          style: TextStyle(
                            fontSize: 10,
                            fontWeight: FontWeight.w700,
                            color: infoText,
                          ),
                        ),
                      ),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 2,
                      ),
                      decoration: BoxDecoration(
                        color: isProg
                            ? colors.successBackground
                            : colors.warningBackground,
                        borderRadius: BorderRadius.circular(4),
                        border: Border.all(
                          color: (isProg ? colors.success : colors.warning)
                              .withValues(alpha: 0.45),
                        ),
                      ),
                      child: Text(
                        isProg ? 'Programada' : 'Ainda não programada',
                        style: TextStyle(
                          fontSize: 10,
                          fontWeight: FontWeight.w700,
                          color: isProg ? successText : naoProgramadaTextColor,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 4),
                Text(
                  nota?.descricao ?? 'Carregando descrição...',
                  style: TextStyle(fontSize: 12, color: colors.textPrimary),
                ),
                const SizedBox(height: 6),
                Row(
                  children: [
                    if (nota?.equipamento != null) ...[
                      Flexible(
                        child: Text(
                          'Ativo: ${nota!.equipamento}',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 11,
                            color: colors.textSecondary,
                          ),
                        ),
                      ),
                      const SizedBox(width: 12),
                    ],
                    if (nota?.localInstalacao != null)
                      Expanded(
                        child: Text(
                          nota!.localInstalacao!,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 11,
                            color: colors.textSecondary,
                          ),
                        ),
                      ),
                    if (!isAtual && nota != null) ...[
                      const SizedBox(width: 8),
                      TextButton.icon(
                        onPressed: () => _abrirDetalhesNota(nota),
                        icon: const Icon(Icons.open_in_new, size: 12),
                        label: const Text('Abrir Nota'),
                        style: TextButton.styleFrom(
                          visualDensity: VisualDensity.compact,
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 4,
                          ),
                          textStyle: const TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(width: 12),
          IconButton(
            onPressed: _acaoEmAndamento ? null : () => _removerNota(item),
            icon: Icon(Icons.link_off, size: 18, color: colors.danger),
            tooltip: 'Remover esta Nota do grupo',
          ),
        ],
      ),
    );
  }

  void _abrirDetalhesNota(NotaSAP nota) {
    NotaAnaliseWorkspace.abrir(
      context,
      nota: nota,
    ).then((_) {
      if (!mounted) return;
      _carregarDados();
      widget.onAtualizacao?.call();
    });
  }
}
