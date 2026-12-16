import 'package:flutter/material.dart';
import '../../design_system/foundations/tf_colors.dart';
import '../../design_system/theme/taskflow_theme_extension.dart';
import '../../models/nota_sap_tag.dart';
import '../../models/regional.dart';
import '../../models/divisao.dart';
import '../../models/segmento.dart';
import '../../services/auth_service_simples.dart';
import '../../services/nota_sap_tag_service.dart';
import '../../services/regional_service.dart';
import '../../services/divisao_service.dart';
import '../../services/segmento_service.dart';
import '../../services/usuario_service.dart';

/// Diálogo de Administração do Catálogo de Tags das Notas SAP.
///
/// Restrito a usuários com `isRoot == true`.
class NotaSapTagsAdminDialog extends StatefulWidget {
  final NotaSapTagService? tagService;
  final RegionalService? regionalService;
  final DivisaoService? divisaoService;
  final SegmentoService? segmentoService;
  final Usuario? usuario;

  const NotaSapTagsAdminDialog({
    super.key,
    this.tagService,
    this.regionalService,
    this.divisaoService,
    this.segmentoService,
    this.usuario,
  });

  static Future<void> show(
    BuildContext context, {
    NotaSapTagService? tagService,
    RegionalService? regionalService,
    DivisaoService? divisaoService,
    SegmentoService? segmentoService,
    Usuario? usuario,
  }) {
    return showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (context) => NotaSapTagsAdminDialog(
        tagService: tagService,
        regionalService: regionalService,
        divisaoService: divisaoService,
        segmentoService: segmentoService,
        usuario: usuario,
      ),
    );
  }

  @override
  State<NotaSapTagsAdminDialog> createState() => _NotaSapTagsAdminDialogState();
}

class _NotaSapTagsAdminDialogState extends State<NotaSapTagsAdminDialog> {
  late NotaSapTagService _tagService;
  late RegionalService _regionalService;
  late DivisaoService _divisaoService;
  late SegmentoService _segmentoService;

  bool _carregando = true;
  bool _acessoNegado = false;
  int _loadSeq = 0;
  String? _erro;
  List<NotaSapTag> _todasTags = [];
  Map<String, int> _contagemNotas = {};
  final Set<String> _togglingTagIds = {};

  List<Regional> _regionais = [];
  List<Divisao> _divisoes = [];
  List<Segmento> _segmentos = [];

  String _filtroTexto = '';
  NotaSapTagEscopo? _filtroEscopo;

  Usuario? get _currentUser {
    if (widget.usuario != null) return widget.usuario;
    try {
      return AuthServiceSimples().currentUser;
    } catch (_) {
      return null;
    }
  }

  @override
  void initState() {
    super.initState();
    _tagService = widget.tagService ?? NotaSapTagService();
    _regionalService = widget.regionalService ?? RegionalService();
    _divisaoService = widget.divisaoService ?? DivisaoService();
    _segmentoService = widget.segmentoService ?? SegmentoService();
    _carregarDados();
  }

  @override
  void didUpdateWidget(covariant NotaSapTagsAdminDialog oldWidget) {
    super.didUpdateWidget(oldWidget);
    final mudou = widget.tagService != oldWidget.tagService ||
        widget.regionalService != oldWidget.regionalService ||
        widget.divisaoService != oldWidget.divisaoService ||
        widget.segmentoService != oldWidget.segmentoService ||
        widget.usuario != oldWidget.usuario;
    if (mudou) {
      _tagService = widget.tagService ?? NotaSapTagService();
      _regionalService = widget.regionalService ?? RegionalService();
      _divisaoService = widget.divisaoService ?? DivisaoService();
      _segmentoService = widget.segmentoService ?? SegmentoService();
      _carregarDados();
    }
  }

  @override
  void dispose() {
    _loadSeq++;
    super.dispose();
  }

  Future<void> _carregarDados() async {
    if (!mounted) return;
    final user = _currentUser;
    if (user == null || !user.isRoot) {
      setState(() {
        _acessoNegado = true;
        _erro = null;
        _carregando = false;
      });
      return;
    }

    final seq = ++_loadSeq;
    setState(() {
      _acessoNegado = false;
      _carregando = true;
      _erro = null;
    });

    try {
      final tags = await _tagService.listarCatalogoCompletoAdmin(usuario: user);
      if (!mounted || seq != _loadSeq) return;

      final results = await Future.wait([
        _regionalService.getAllRegionais(),
        _divisaoService.getAllDivisoes(),
        _segmentoService.getAllSegmentos(),
      ]);
      if (!mounted || seq != _loadSeq) return;

      final regionais = results[0] as List<Regional>;
      final divisoes = results[1] as List<Divisao>;
      final segmentos = results[2] as List<Segmento>;

      final Map<String, int> counts = {};
      for (final t in tags) {
        if (!mounted || seq != _loadSeq) return;
        if (t.id != null) {
          counts[t.id!] = await _tagService.contarNotasComTag(t.id!);
          if (!mounted || seq != _loadSeq) return;
        }
      }

      setState(() {
        _regionais = regionais;
        _divisoes = divisoes;
        _segmentos = segmentos;
        _todasTags = tags;
        _contagemNotas = counts;
        _carregando = false;
      });
    } catch (e) {
      debugPrint('[NotaSapTagsAdminDialog] Erro ao carregar catálogo: $e');
      if (!mounted || seq != _loadSeq) return;
      setState(() {
        _erro =
            'Não foi possível carregar os dados do catálogo de tags. Tente novamente.';
        _carregando = false;
      });
    }
  }

  String _nomeAlvoEscopo(NotaSapTag tag) {
    switch (tag.escopoTipo) {
      case NotaSapTagEscopo.global:
        return 'Corporativo';
      case NotaSapTagEscopo.regional:
        final reg = _regionais.where((r) => r.id == tag.regionalId).firstOrNull;
        return reg != null ? reg.regional : (tag.regionalId ?? '-');
      case NotaSapTagEscopo.divisao:
        final div = _divisoes.where((d) => d.id == tag.divisaoId).firstOrNull;
        return div != null ? div.divisao : (tag.divisaoId ?? '-');
      case NotaSapTagEscopo.segmento:
        final seg = _segmentos.where((s) => s.id == tag.segmentoId).firstOrNull;
        return seg != null ? seg.segmento : (tag.segmentoId ?? '-');
    }
  }

  Color _corDaTag(BuildContext context, String? hex) {
    final fallback = context.tfColors.textSecondary;
    if (hex == null || hex.isEmpty) return fallback;
    try {
      final cleaned = hex.replaceAll('#', '');
      return Color(int.parse('0xFF$cleaned'));
    } catch (_) {
      return fallback;
    }
  }

  Future<void> _abrirFormularioTag([NotaSapTag? tagExistente]) async {
    final user = _currentUser;
    if (user == null || !user.isRoot) return;

    final resultado = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (context) => _TagFormDialog(
        tagExistente: tagExistente,
        tagService: _tagService,
        regionais: _regionais,
        divisoes: _divisoes,
        segmentos: _segmentos,
        usuario: user,
      ),
    );

    if (!mounted) return;
    if (resultado == true) {
      _carregarDados();
    }
  }

  Future<void> _toggleAtivo(NotaSapTag tag) async {
    final user = _currentUser;
    final tagId = tag.id;
    if (user == null || tagId == null) return;
    if (_togglingTagIds.contains(tagId)) return;

    final colors = context.tfColors;
    setState(() => _togglingTagIds.add(tagId));
    try {
      if (tag.ativo) {
        await _tagService.desativarTagCatalogo(tagId: tagId, usuario: user);
      } else {
        await _tagService.reativarTagCatalogo(tagId: tagId, usuario: user);
      }
      if (!mounted) return;
      await _carregarDados();
    } catch (e) {
      debugPrint('[NotaSapTagsAdminDialog] Erro ao alterar status da tag: $e');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              'Não foi possível alterar o status da tag. Tente novamente.',
              style: TextStyle(color: colors.dangerForeground),
            ),
            backgroundColor: colors.danger,
          ),
        );
      }
    } finally {
      if (mounted) {
        setState(() => _togglingTagIds.remove(tagId));
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.tfColors;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final user = _currentUser;
    final isRoot = user?.isRoot ?? false;
    final size = MediaQuery.sizeOf(context);
    final isCompact = size.width < 680;
    final maxDialogWidth = (size.width - (isCompact ? 16 : 48)).clamp(280.0, 950.0);
    final maxDialogHeight = (size.height - (isCompact ? 24 : 48)).clamp(300.0, 680.0);

    final tagsFiltradas = _todasTags.where((t) {
      final matchesTexto = _filtroTexto.isEmpty ||
          t.nome.toLowerCase().contains(_filtroTexto.toLowerCase()) ||
          (t.categoria?.toLowerCase().contains(_filtroTexto.toLowerCase()) ??
              false);
      final matchesEscopo =
          _filtroEscopo == null || t.escopoTipo == _filtroEscopo;
      return matchesTexto && matchesEscopo;
    }).toList();

    return Dialog(
      backgroundColor: colors.surface,
      insetPadding: EdgeInsets.symmetric(
        horizontal: isCompact ? 8 : 24,
        vertical: isCompact ? 12 : 24,
      ),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(color: colors.borderSubtle),
      ),
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxWidth: maxDialogWidth,
          maxHeight: maxDialogHeight,
        ),
        child: Padding(
          padding: EdgeInsets.all(isCompact ? 14 : 20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Cabeçalho responsivo
              Wrap(
                alignment: WrapAlignment.spaceBetween,
                crossAxisAlignment: WrapCrossAlignment.center,
                spacing: 10,
                runSpacing: 10,
                children: [
                  ConstrainedBox(
                    constraints: BoxConstraints(
                      maxWidth: isCompact ? maxDialogWidth - 36 : 520,
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          Icons.sell_outlined,
                          color: colors.primary,
                          size: 26,
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Catálogo de Tags das Notas SAP',
                                style: TextStyle(
                                  fontSize: 18,
                                  fontWeight: FontWeight.bold,
                                  color: colors.textPrimary,
                                ),
                              ),
                              Text(
                                'Gestão hierárquica por perfil organizacional (Apenas Root)',
                                style: TextStyle(
                                  fontSize: 12,
                                  color: colors.textSecondary,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (isRoot)
                        ElevatedButton.icon(
                          onPressed: _carregando ? null : () => _abrirFormularioTag(),
                          icon: const Icon(Icons.add, size: 18),
                          label: const Text('Nova Tag'),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: colors.primary,
                            foregroundColor: colors.primaryForeground,
                          ),
                        ),
                      const SizedBox(width: 8),
                      IconButton(
                        icon: Icon(Icons.close, color: colors.textSecondary),
                        tooltip: 'Fechar',
                        onPressed: () => Navigator.of(context).pop(),
                      ),
                    ],
                  ),
                ],
              ),
              Divider(height: 24, color: colors.borderSubtle),

              if (!isRoot || _acessoNegado)
                Expanded(
                  child: Center(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          Icons.lock_outline,
                          size: 54,
                          color: colors.warning,
                        ),
                        const SizedBox(height: 12),
                        Text(
                          'Acesso restrito: apenas administradores (root) podem gerenciar o catálogo de tags.',
                          style: TextStyle(
                            fontSize: 14,
                            color: colors.textPrimary,
                          ),
                          textAlign: TextAlign.center,
                        ),
                      ],
                    ),
                  ),
                )
              else ...[
                // Barra de Filtros responsiva
                LayoutBuilder(
                  builder: (_, filterBox) {
                    final empilharFiltros = filterBox.maxWidth < 520;
                    final campoBusca = TextField(
                      decoration: InputDecoration(
                        hintText: 'Filtrar por nome ou categoria...',
                        prefixIcon: const Icon(Icons.search, size: 20),
                        contentPadding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 8,
                        ),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(8),
                        ),
                      ),
                      onChanged: (val) => setState(() => _filtroTexto = val),
                    );
                    final seletorEscopo = DropdownButton<NotaSapTagEscopo?>(
                      value: _filtroEscopo,
                      isExpanded: empilharFiltros,
                      dropdownColor: colors.surface,
                      hint: Text(
                        'Todos os Escopos',
                        style: TextStyle(color: colors.textSecondary),
                      ),
                      items: [
                        const DropdownMenuItem(
                          value: null,
                          child: Text('Todos os Escopos'),
                        ),
                        ...NotaSapTagEscopo.values.map(
                          (e) => DropdownMenuItem(
                            value: e,
                            child: Text(e.descricao),
                          ),
                        ),
                      ],
                      onChanged: (val) => setState(() => _filtroEscopo = val),
                    );
                    final botaoRefresh = IconButton(
                      icon: const Icon(Icons.refresh),
                      tooltip: 'Recarregar Catálogo',
                      onPressed: _carregando ? null : _carregarDados,
                    );

                    if (empilharFiltros) {
                      return Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          campoBusca,
                          const SizedBox(height: 8),
                          Row(
                            children: [
                              Expanded(child: seletorEscopo),
                              const SizedBox(width: 8),
                              botaoRefresh,
                            ],
                          ),
                        ],
                      );
                    }

                    return Row(
                      children: [
                        Expanded(child: campoBusca),
                        const SizedBox(width: 12),
                        seletorEscopo,
                        const SizedBox(width: 12),
                        botaoRefresh,
                      ],
                    );
                  },
                ),
                const SizedBox(height: 14),

                // Tabela / Estado
                Expanded(
                  child: _carregando
                      ? const Center(child: CircularProgressIndicator())
                      : _erro != null
                          ? Center(
                              child: Column(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(
                                    Icons.error_outline,
                                    size: 44,
                                    color: colors.danger,
                                  ),
                                  const SizedBox(height: 12),
                                  Text(
                                    _erro!,
                                    style: TextStyle(
                                      fontSize: 14,
                                      color: isDark
                                          ? colors.danger
                                          : TFPrimitiveColors.red700,
                                    ),
                                    textAlign: TextAlign.center,
                                  ),
                                  const SizedBox(height: 14),
                                  OutlinedButton.icon(
                                    key: const ValueKey<String>(
                                      'tags_admin_retry_btn',
                                    ),
                                    onPressed: _carregarDados,
                                    icon: const Icon(Icons.refresh, size: 16),
                                    label: const Text('Tentar novamente'),
                                  ),
                                ],
                              ),
                            )
                          : tagsFiltradas.isEmpty
                              ? Center(
                                  child: Text(
                                    _todasTags.isEmpty
                                        ? 'Nenhuma tag cadastrada no catálogo.'
                                        : 'Nenhuma tag corresponde aos filtros.',
                                    style: TextStyle(
                                      color: colors.textSecondary,
                                    ),
                                  ),
                                )
                              : Scrollbar(
                                  thumbVisibility: false,
                                  child: SingleChildScrollView(
                                    child: SingleChildScrollView(
                                      scrollDirection: Axis.horizontal,
                                      child: DataTable(
                                        headingRowColor:
                                            WidgetStateProperty.all(
                                          colors.surfaceSecondary,
                                        ),
                                        headingTextStyle: TextStyle(
                                          color: colors.textPrimary,
                                          fontWeight: FontWeight.w600,
                                        ),
                                        dataTextStyle: TextStyle(
                                          color: colors.textPrimary,
                                        ),
                                        columns: const [
                                          DataColumn(label: Text('Tag')),
                                          DataColumn(label: Text('Categoria')),
                                          DataColumn(label: Text('Escopo')),
                                          DataColumn(
                                            label: Text('Alvo Organizacional'),
                                          ),
                                          DataColumn(label: Text('Notas')),
                                          DataColumn(label: Text('Status')),
                                          DataColumn(label: Text('Ações')),
                                        ],
                                        rows: tagsFiltradas.map((tag) {
                                          final count =
                                              _contagemNotas[tag.id] ?? 0;
                                          final cor =
                                              _corDaTag(context, tag.cor);
                                          final isToggling = tag.id != null &&
                                              _togglingTagIds.contains(tag.id);

                                          return DataRow(
                                            cells: [
                                              DataCell(
                                                Row(
                                                  mainAxisSize:
                                                      MainAxisSize.min,
                                                  children: [
                                                    Container(
                                                      width: 12,
                                                      height: 12,
                                                      decoration: BoxDecoration(
                                                        color: cor,
                                                        shape: BoxShape.circle,
                                                      ),
                                                    ),
                                                    const SizedBox(width: 8),
                                                    Text(
                                                      tag.nome,
                                                      style: const TextStyle(
                                                        fontWeight:
                                                            FontWeight.w600,
                                                      ),
                                                    ),
                                                  ],
                                                ),
                                              ),
                                              DataCell(
                                                Text(tag.categoria ?? '-'),
                                              ),
                                              DataCell(
                                                Container(
                                                  padding: const EdgeInsets
                                                      .symmetric(
                                                    horizontal: 6,
                                                    vertical: 2,
                                                  ),
                                                  decoration: BoxDecoration(
                                                    color: colors.infoBackground,
                                                    borderRadius:
                                                        BorderRadius.circular(
                                                      4,
                                                    ),
                                                  ),
                                                  child: Text(
                                                    tag.escopoTipo.descricao,
                                                    style: TextStyle(
                                                      fontSize: 11,
                                                      color: colors.info,
                                                      fontWeight:
                                                          FontWeight.w500,
                                                    ),
                                                  ),
                                                ),
                                              ),
                                              DataCell(
                                                Text(_nomeAlvoEscopo(tag)),
                                              ),
                                              DataCell(Text('$count')),
                                              DataCell(
                                                Row(
                                                  mainAxisSize:
                                                      MainAxisSize.min,
                                                  children: [
                                                    Switch(
                                                      value: tag.ativo,
                                                      onChanged: isToggling
                                                          ? null
                                                          : (val) =>
                                                              _toggleAtivo(tag),
                                                    ),
                                                    Text(
                                                      tag.ativo
                                                          ? 'Ativa'
                                                          : 'Inativa',
                                                      style: TextStyle(
                                                        fontSize: 11,
                                                        color: tag.ativo
                                                            ? (isDark
                                                                ? colors.success
                                                                : TFPrimitiveColors
                                                                    .green700)
                                                            : colors.danger,
                                                      ),
                                                    ),
                                                  ],
                                                ),
                                              ),
                                              DataCell(
                                                IconButton(
                                                  icon: const Icon(
                                                    Icons.edit,
                                                    size: 18,
                                                  ),
                                                  tooltip: 'Editar Tag',
                                                  onPressed: () =>
                                                      _abrirFormularioTag(tag),
                                                ),
                                              ),
                                            ],
                                          );
                                        }).toList(),
                                      ),
                                    ),
                                  ),
                                ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

/// Formulário modal para Criar / Editar Tag com validação estrita de escopo
class _TagFormDialog extends StatefulWidget {
  final NotaSapTag? tagExistente;
  final NotaSapTagService tagService;
  final List<Regional> regionais;
  final List<Divisao> divisoes;
  final List<Segmento> segmentos;
  final Usuario? usuario;

  const _TagFormDialog({
    this.tagExistente,
    required this.tagService,
    required this.regionais,
    required this.divisoes,
    required this.segmentos,
    this.usuario,
  });

  @override
  State<_TagFormDialog> createState() => _TagFormDialogState();
}

class _TagFormDialogState extends State<_TagFormDialog> {
  final _formKey = GlobalKey<FormState>();

  late final TextEditingController _nomeController;
  late final TextEditingController _descricaoController;
  late final TextEditingController _categoriaController;
  late String _corHex;
  late NotaSapTagEscopo _escopo;

  String? _regionalId;
  String? _divisaoId;
  String? _segmentoId;

  bool _salvando = false;
  String? _erroSalvar;

  final List<String> _paletaCores = [
    '#E53935', // Vermelho
    '#FB8C00', // Laranja
    '#FDD835', // Amarelo
    '#43A047', // Verde
    '#00ACC1', // Ciano
    '#1E88E5', // Azul
    '#5E35B1', // Roxo
    '#8E24AA', // Magenta
    '#6D4C41', // Marrom
    '#546E7A', // Cinza Azulado
  ];

  @override
  void initState() {
    super.initState();
    final tag = widget.tagExistente;
    _nomeController = TextEditingController(text: tag?.nome ?? '');
    _descricaoController = TextEditingController(text: tag?.descricao ?? '');
    _categoriaController = TextEditingController(text: tag?.categoria ?? '');
    _corHex = tag?.cor ?? '#1E88E5';
    _escopo = tag?.escopoTipo ?? NotaSapTagEscopo.global;
    _regionalId = tag?.regionalId;
    _divisaoId = tag?.divisaoId;
    _segmentoId = tag?.segmentoId;
  }

  @override
  void dispose() {
    _nomeController.dispose();
    _descricaoController.dispose();
    _categoriaController.dispose();
    super.dispose();
  }

  void _onEscopoChanged(NotaSapTagEscopo novoEscopo) {
    setState(() {
      _escopo = novoEscopo;
      // Regra 53: Ao mudar de escopo, limpar IDs que não pertencem ao novo escopo
      if (novoEscopo != NotaSapTagEscopo.regional) _regionalId = null;
      if (novoEscopo != NotaSapTagEscopo.divisao) _divisaoId = null;
      if (novoEscopo != NotaSapTagEscopo.segmento) _segmentoId = null;
    });
  }

  Future<void> _salvar() async {
    if (_salvando) return;
    if (!(_formKey.currentState?.validate() ?? false)) return;

    // Validação estrita do alvo
    if (_escopo == NotaSapTagEscopo.regional && _regionalId == null) {
      setState(() => _erroSalvar = 'Selecione uma Regional para o escopo Regional.');
      return;
    }
    if (_escopo == NotaSapTagEscopo.divisao && _divisaoId == null) {
      setState(() => _erroSalvar = 'Selecione uma Divisão para o escopo Divisão.');
      return;
    }
    if (_escopo == NotaSapTagEscopo.segmento && _segmentoId == null) {
      setState(() => _erroSalvar = 'Selecione um Segmento para o escopo Segmento.');
      return;
    }

    setState(() {
      _salvando = true;
      _erroSalvar = null;
    });

    try {
      final user = widget.usuario ?? AuthServiceSimples().currentUser;
      if (user == null) {
        if (mounted) {
          setState(() {
            _erroSalvar = 'Nenhum usuário autenticado para salvar a tag.';
            _salvando = false;
          });
        }
        return;
      }

      final categoriaNorm = _categoriaController.text.trim();
      final tagParaSalvar = NotaSapTag(
        id: widget.tagExistente?.id,
        nome: _nomeController.text.trim(),
        descricao: _descricaoController.text.trim().isEmpty
            ? null
            : _descricaoController.text.trim(),
        categoria: categoriaNorm.isEmpty ? null : categoriaNorm.toUpperCase(),
        cor: _corHex,
        escopoTipo: _escopo,
        regionalId: _escopo == NotaSapTagEscopo.regional ? _regionalId : null,
        divisaoId: _escopo == NotaSapTagEscopo.divisao ? _divisaoId : null,
        segmentoId: _escopo == NotaSapTagEscopo.segmento ? _segmentoId : null,
        ativo: widget.tagExistente?.ativo ?? true,
      );

      await widget.tagService.salvarTagCatalogo(
        tag: tagParaSalvar,
        usuario: user,
      );

      if (mounted) {
        Navigator.of(context).pop(true);
      }
    } catch (e) {
      debugPrint('[NotaSapTagsAdminDialog] Erro ao salvar tag: $e');
      if (mounted) {
        setState(() {
          _erroSalvar = 'Não foi possível salvar a tag. Tente novamente.';
          _salvando = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.tfColors;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final regionalValida = widget.regionais.any((r) => r.id == _regionalId)
        ? _regionalId
        : null;
    final divisaoValida = widget.divisoes.any((d) => d.id == _divisaoId)
        ? _divisaoId
        : null;
    final segmentoValido = widget.segmentos.any((s) => s.id == _segmentoId)
        ? _segmentoId
        : null;

    return PopScope(
      canPop: !_salvando,
      child: AlertDialog(
        backgroundColor: colors.surface,
        title: Text(
          widget.tagExistente == null ? 'Nova Tag do Catálogo' : 'Editar Tag',
          style: TextStyle(color: colors.textPrimary),
        ),
        content: ConstrainedBox(
          constraints: BoxConstraints(
            maxWidth: 500,
            maxHeight: MediaQuery.sizeOf(context).height * 0.72,
          ),
          child: SizedBox(
            width: double.maxFinite,
            child: Form(
              key: _formKey,
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (_erroSalvar != null)
                      Container(
                        padding: const EdgeInsets.all(10),
                        margin: const EdgeInsets.only(bottom: 12),
                        decoration: BoxDecoration(
                          color: colors.dangerBackground,
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(
                            color: colors.danger.withValues(alpha: 0.45),
                          ),
                        ),
                        child: Text(
                          _erroSalvar!,
                          style: TextStyle(
                            color: isDark
                                ? colors.danger
                                : TFPrimitiveColors.red700,
                            fontSize: 13,
                          ),
                        ),
                      ),

                    // Nome da Tag
                    TextFormField(
                      controller: _nomeController,
                      enabled: !_salvando,
                      decoration: const InputDecoration(
                        labelText: 'Nome da Tag *',
                        hintText: 'Ex: Vegetação, SF6, Prioritária',
                        border: OutlineInputBorder(),
                      ),
                      validator: (val) {
                        if (val == null || val.trim().isEmpty) {
                          return 'O nome da tag é obrigatório.';
                        }
                        return null;
                      },
                    ),
                    const SizedBox(height: 14),

                    // Categoria e Descrição
                    TextFormField(
                      controller: _categoriaController,
                      enabled: !_salvando,
                      decoration: const InputDecoration(
                        labelText: 'Categoria',
                        hintText: 'Ex: TÉCNICA, PLANEJAMENTO',
                        border: OutlineInputBorder(),
                      ),
                    ),
                    const SizedBox(height: 14),

                    TextFormField(
                      controller: _descricaoController,
                      enabled: !_salvando,
                      maxLines: 2,
                      decoration: const InputDecoration(
                        labelText: 'Descrição / Finalidade',
                        hintText: 'Para que serve esta classificação...',
                        border: OutlineInputBorder(),
                      ),
                    ),
                    const SizedBox(height: 16),

                    // Seletor de Escopo Estrito
                    Text(
                      'Escopo Organizacional:',
                      style: TextStyle(
                        fontWeight: FontWeight.bold,
                        color: colors.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 6),
                    DropdownButtonFormField<NotaSapTagEscopo>(
                      isExpanded: true,
                      initialValue: _escopo,
                      dropdownColor: colors.surface,
                      decoration:
                          const InputDecoration(border: OutlineInputBorder()),
                      items: NotaSapTagEscopo.values.map((e) {
                        return DropdownMenuItem(
                          value: e,
                          child: Text(
                            e.descricao,
                            overflow: TextOverflow.ellipsis,
                          ),
                        );
                      }).toList(),
                      onChanged: _salvando
                          ? null
                          : (val) {
                              if (val != null) _onEscopoChanged(val);
                            },
                    ),
                    const SizedBox(height: 12),

                    // Seletores dependentes do escopo
                    if (_escopo == NotaSapTagEscopo.regional) ...[
                      Text(
                        'Regional Alvo: *',
                        style: TextStyle(
                          fontWeight: FontWeight.w600,
                          color: colors.textPrimary,
                        ),
                      ),
                      const SizedBox(height: 4),
                      DropdownButtonFormField<String>(
                        isExpanded: true,
                        initialValue: regionalValida,
                        dropdownColor: colors.surface,
                        decoration:
                            const InputDecoration(border: OutlineInputBorder()),
                        hint: const Text('Selecione a Regional'),
                        items: widget.regionais.map((r) {
                          return DropdownMenuItem(
                            value: r.id,
                            child: Text(
                              r.regional,
                              overflow: TextOverflow.ellipsis,
                            ),
                          );
                        }).toList(),
                        onChanged: _salvando
                            ? null
                            : (val) => setState(() => _regionalId = val),
                      ),
                      const SizedBox(height: 12),
                    ],

                    if (_escopo == NotaSapTagEscopo.divisao) ...[
                      Text(
                        'Divisão Alvo: *',
                        style: TextStyle(
                          fontWeight: FontWeight.w600,
                          color: colors.textPrimary,
                        ),
                      ),
                      const SizedBox(height: 4),
                      DropdownButtonFormField<String>(
                        isExpanded: true,
                        initialValue: divisaoValida,
                        dropdownColor: colors.surface,
                        decoration:
                            const InputDecoration(border: OutlineInputBorder()),
                        hint: const Text('Selecione a Divisão'),
                        items: widget.divisoes.map((d) {
                          return DropdownMenuItem(
                            value: d.id,
                            child: Text(
                              d.divisao,
                              overflow: TextOverflow.ellipsis,
                            ),
                          );
                        }).toList(),
                        onChanged: _salvando
                            ? null
                            : (val) => setState(() => _divisaoId = val),
                      ),
                      const SizedBox(height: 12),
                    ],

                    if (_escopo == NotaSapTagEscopo.segmento) ...[
                      Text(
                        'Segmento Corporativo Alvo: *',
                        style: TextStyle(
                          fontWeight: FontWeight.w600,
                          color: colors.textPrimary,
                        ),
                      ),
                      const SizedBox(height: 4),
                      DropdownButtonFormField<String>(
                        isExpanded: true,
                        initialValue: segmentoValido,
                        dropdownColor: colors.surface,
                        decoration:
                            const InputDecoration(border: OutlineInputBorder()),
                        hint: const Text('Selecione o Segmento (ex: LT, SE)'),
                        items: widget.segmentos.map((s) {
                          return DropdownMenuItem(
                            value: s.id,
                            child: Text(
                              s.segmento,
                              overflow: TextOverflow.ellipsis,
                            ),
                          );
                        }).toList(),
                        onChanged: _salvando
                            ? null
                            : (val) => setState(() => _segmentoId = val),
                      ),
                      const SizedBox(height: 12),
                    ],

                    // Seleção de Cor
                    Text(
                      'Cor da Tag:',
                      style: TextStyle(
                        fontWeight: FontWeight.bold,
                        color: colors.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: _paletaCores.map((hex) {
                        final isSelected =
                            _corHex.toUpperCase() == hex.toUpperCase();
                        final color =
                            Color(int.parse('0xFF${hex.replaceAll('#', '')}'));
                        final checkColor = color.computeLuminance() > 0.5
                            ? Colors.black
                            : Colors.white;
                        return InkWell(
                          borderRadius: BorderRadius.circular(16),
                          onTap: _salvando
                              ? null
                              : () => setState(() => _corHex = hex),
                          child: Container(
                            width: 32,
                            height: 32,
                            decoration: BoxDecoration(
                              color: color,
                              shape: BoxShape.circle,
                              border: Border.all(
                                color: isSelected
                                    ? colors.textPrimary
                                    : Colors.transparent,
                                width: 2.5,
                              ),
                            ),
                            child: isSelected
                                ? Icon(Icons.check, size: 16, color: checkColor)
                                : null,
                          ),
                        );
                      }).toList(),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: _salvando ? null : () => Navigator.of(context).pop(),
            child: const Text('Cancelar'),
          ),
          ElevatedButton(
            onPressed: _salvando ? null : _salvar,
            style: ElevatedButton.styleFrom(
              backgroundColor: colors.primary,
              foregroundColor: colors.primaryForeground,
            ),
            child: _salvando
                ? SizedBox(
                    width: 16,
                    height: 16,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: colors.primaryForeground,
                    ),
                  )
                : const Text('Salvar'),
          ),
        ],
      ),
    );
  }
}
