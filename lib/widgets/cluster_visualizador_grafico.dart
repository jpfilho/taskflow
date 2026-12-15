import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:graphview/GraphView.dart';
import '../design_system/taskflow_design_system.dart';
import '../models/nota_sap.dart';
import '../models/ordem.dart';
import '../services/cluster_service.dart';

// Identificadores de nós para o GraphView
class LocalNodeData {
  final String name;
  final int totalDemandas;
  LocalNodeData(this.name, this.totalDemandas);

  @override
  bool operator ==(Object other) =>
      other is LocalNodeData && name == other.name;

  @override
  int get hashCode => name.hashCode;
}

class SalaNodeData {
  final AtivoCluster cluster;
  SalaNodeData(this.cluster);

  @override
  bool operator ==(Object other) =>
      other is SalaNodeData && cluster.localKey == other.cluster.localKey;

  @override
  int get hashCode => cluster.localKey.hashCode;
}

class DemandaNodeData {
  final String id;
  final dynamic data; // NotaSAP ou Ordem
  final bool isNota;
  DemandaNodeData(this.id, this.data, this.isNota);

  @override
  bool operator ==(Object other) => other is DemandaNodeData && id == other.id;

  @override
  int get hashCode => id.hashCode;
}

class ClusterVisualizadorGrafico extends StatefulWidget {
  final List<AtivoCluster> clusters;
  final bool canEditTasks;
  final Function(AtivoCluster, List<NotaSAP>, List<Ordem>) onProgramar;
  final bool shrinkWrapVertical;

  const ClusterVisualizadorGrafico({
    super.key,
    required this.clusters,
    required this.canEditTasks,
    required this.onProgramar,
    this.shrinkWrapVertical = false,
  });

  @override
  State<ClusterVisualizadorGrafico> createState() =>
      _ClusterVisualizadorGraficoState();
}

class _ClusterVisualizadorGraficoState
    extends State<ClusterVisualizadorGrafico> {
  // Estado de desdobramento e seleção
  String? _selectedLocalName;
  AtivoCluster? _selectedCluster;
  final Set<String> _selectedNotasIds = {};
  final Set<String> _selectedOrdensIds = {};

  // Estado dos filtros e busca
  String _searchQuery = '';
  String _filtroDemanda = 'TODOS'; // 'TODOS', 'NOTAS', 'ORDENS'
  String _filtroCriticidade = 'TODOS'; // 'TODOS', 'CRITICOS', 'NORMAL'
  bool _isVertical = false; // Alterna a orientação do grafo
  List<AtivoCluster> _filteredClusters = [];

  Graph graph = Graph()..isTree = true;
  final BuchheimWalkerConfiguration builder = BuchheimWalkerConfiguration();
  late Algorithm _algorithm;

  // Caches persistentes para garantir que a mesma referência de Node seja reutilizada e o layout fique estável
  final Map<String, Node> _localNodesCache = {};
  final Map<String, Node> _salaNodesCache = {};
  final Map<String, Node> _demandaNodesCache = {};

  @override
  void initState() {
    super.initState();
    _updateLayoutOrientation();
    _buildGraphStructure();
  }

  void _updateLayoutOrientation() {
    builder
      ..siblingSeparation = 25
      ..levelSeparation = 120
      ..subtreeSeparation = 30
      ..orientation = _isVertical
          ? BuchheimWalkerConfiguration.ORIENTATION_TOP_BOTTOM
          : BuchheimWalkerConfiguration.ORIENTATION_LEFT_RIGHT;
    _algorithm = BuchheimWalkerAlgorithm(builder, TreeEdgeRenderer(builder));
  }

  @override
  void didUpdateWidget(ClusterVisualizadorGrafico oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.clusters != oldWidget.clusters) {
      _buildGraphStructure();
    }
  }

  TFSemanticColors _resolveColors(BuildContext ctx) {
    final ext = Theme.of(ctx).extension<TaskFlowThemeExtension>();
    if (ext != null) return ext.colors;
    return Theme.of(ctx).brightness == Brightness.dark
        ? TFSemanticColors.dark()
        : TFSemanticColors.light();
  }

  /// Identifica exclusivamente o tema Claro do TaskFlow (excluindo Escuro e AXIA).
  bool _isTaskFlowLightTheme(BuildContext ctx) {
    final theme = Theme.of(ctx);
    if (theme.brightness != Brightness.light) return false;
    final colors = _resolveColors(ctx);
    final isAxia = colors.primary == TFPrimitiveColors.axiaBlue ||
        colors.background == TFPrimitiveColors.axiaOffWhite ||
        colors.textPrimary == TFPrimitiveColors.axiaNavy;
    return !isAxia;
  }

  bool _isOrdemCritica(Ordem o) {
    final limite = o.tolerancia ?? o.fimBase;
    if (limite == null) return false;
    final diff = limite.difference(DateTime.now()).inDays;
    return diff <= 7;
  }

  // Constrói dinamicamente a estrutura de árvore do grafo baseada nos estados de expansão/clique e filtros ativos
  void _buildGraphStructure() {
    _localNodesCache.clear();
    _salaNodesCache.clear();
    _demandaNodesCache.clear();
    graph = Graph()..isTree = true; // Instanciar um grafo limpo

    if (widget.clusters.isEmpty) {
      _filteredClusters = [];
      return;
    }

    final query = _searchQuery.trim().toLowerCase();

    // 1. Filtrar e Agrupar clusters por Local
    final Map<String, List<AtivoCluster>> grupos = {};
    for (final rawCluster in widget.clusters) {
      // Aplicar filtro de busca por texto (Local ou Sala)
      if (query.isNotEmpty) {
        final matchesLocal = rawCluster.local.toLowerCase().contains(query);
        final matchesSala = rawCluster.sala.toLowerCase().contains(query);
        if (!matchesLocal && !matchesSala) continue;
      }

      // Filtrar Notas e Ordens do cluster conforme filtros de Demanda e Criticidade
      final filtradasNotas = rawCluster.notas.where((n) {
        if (_filtroDemanda == 'ORDENS') return false;
        if (_filtroCriticidade == 'CRITICOS') {
          return n.diasRestantes != null && n.diasRestantes! <= 7;
        }
        if (_filtroCriticidade == 'NORMAL') {
          return n.diasRestantes == null || n.diasRestantes! > 7;
        }
        return true;
      }).toList();

      final filtradasOrdens = rawCluster.ordens.where((o) {
        if (_filtroDemanda == 'NOTAS') return false;
        final critica = _isOrdemCritica(o);
        if (_filtroCriticidade == 'CRITICOS') return critica;
        if (_filtroCriticidade == 'NORMAL') return !critica;
        return true;
      }).toList();

      // Se após a filtragem o cluster não possuir nenhuma demanda correspondente, ignoramos
      if (filtradasNotas.isEmpty && filtradasOrdens.isEmpty) continue;

      // Criar uma instância de AtivoCluster "filtrada" para manter consistência nos nós filhos
      final cluster = AtivoCluster(
        localKey: rawCluster.localKey,
        local: rawCluster.local,
        sala: rawCluster.sala,
        notas: filtradasNotas,
        ordens: filtradasOrdens,
        prazoCritico: rawCluster.prazoCritico,
        diasRestantes: rawCluster.diasRestantes,
        prioridadeCritica: rawCluster.prioridadeCritica,
        estaProgramado: rawCluster.estaProgramado,
        tarefasNotas: rawCluster.tarefasNotas,
        tarefasOrdens: rawCluster.tarefasOrdens,
      );

      final String prefixo = cluster.local.trim().toUpperCase();
      if (!grupos.containsKey(prefixo)) {
        grupos[prefixo] = [];
      }
      grupos[prefixo]!.add(cluster);
    }

    // 2. Adicionar nós raiz de Locais usando cache de instâncias de Node
    grupos.forEach((localName, clusterList) {
      final int totalDemandasLocal =
          clusterList.fold(0, (sum, c) => sum + c.totalDemandas);
      final localData = LocalNodeData(localName, totalDemandasLocal);
      final nodeLocal =
          _localNodesCache.putIfAbsent(localName, () => Node.Id(localData));
      graph.addNode(nodeLocal);

      // 3. Se este Local foi expandido (clicado), renderizar suas respectivas salas ordenadas por total de demandas
      if (_selectedLocalName == localName) {
        final sortedClusters = List<AtivoCluster>.from(clusterList)
          ..sort((a, b) => b.totalDemandas.compareTo(a.totalDemandas));

        for (final cluster in sortedClusters) {
          final salaData = SalaNodeData(cluster);
          final nodeSala = _salaNodesCache.putIfAbsent(
            cluster.localKey,
            () => Node.Id(salaData),
          );

          graph.addNode(nodeSala);
          graph.addEdge(nodeLocal, nodeSala);

          // 4. Se esta Sala foi selecionada, abrir demandas filhas
          if (_selectedCluster?.localKey == cluster.localKey) {
            // Adicionar Notas
            for (final nota in cluster.notas) {
              final notaData = DemandaNodeData(nota.id, nota, true);
              final nodeNota = _demandaNodesCache.putIfAbsent(
                nota.id,
                () => Node.Id(notaData),
              );
              graph.addNode(nodeNota);
              graph.addEdge(nodeSala, nodeNota);
            }
            // Adicionar Ordens (apenas se não vinculadas a nenhuma nota mostrada)
            final notasOrdemNumeros =
                cluster.notas.map((n) => n.ordem).whereType<String>().toSet();
            final ordensNaoVinculadas = cluster.ordens
                .where((o) => !notasOrdemNumeros.contains(o.ordem))
                .toList();

            for (final ordem in ordensNaoVinculadas) {
              final ordemData = DemandaNodeData(ordem.id, ordem, false);
              final nodeOrdem = _demandaNodesCache.putIfAbsent(
                ordem.id,
                () => Node.Id(ordemData),
              );
              graph.addNode(nodeOrdem);
              graph.addEdge(nodeSala, nodeOrdem);
            }
          }
        }
      }
    });

    // Atualizar os clusters filtrados disponíveis para consolidação de Local
    _filteredClusters = grupos.values.expand((list) => list).toList();
  }

  Color _getPrazoColor(int? dias, {bool isLight = false}) {
    if (isLight) {
      if (dias == null) return TFPrimitiveColors.slate500;
      if (dias <= 0) return TFPrimitiveColors.red700;
      if (dias <= 7) return TFPrimitiveColors.amber700;
      return TFPrimitiveColors.green700;
    }
    if (dias == null) return Colors.grey;
    if (dias <= 0) return Colors.red[600]!;
    if (dias <= 7) return Colors.orange[600]!;
    return Colors.green[600]!;
  }

  Widget _buildFilterBar(BuildContext context) {
    final isLight = _isTaskFlowLightTheme(context);
    final colors = _resolveColors(context);
    final textScale = MediaQuery.textScalerOf(context).scale(14) / 14.0;

    return LayoutBuilder(
      builder: (context, constraints) {
        final isCompactBar = constraints.maxWidth < 780 || textScale > 1.2;

        final searchField = Container(
          constraints: const BoxConstraints(minHeight: 42),
          decoration: BoxDecoration(
            color: isLight ? colors.surfaceSecondary : Colors.grey[50],
            borderRadius: BorderRadius.circular(10),
            border: Border.all(
              color: isLight ? colors.borderDefault : Colors.grey[200]!,
            ),
          ),
          child: TextField(
            style: isLight
                ? TextStyle(color: colors.textPrimary, fontSize: 13.5)
                : null,
            onChanged: (val) {
              setState(() {
                _searchQuery = val;
                _buildGraphStructure();
              });
            },
            decoration: InputDecoration(
              hintText: 'Buscar local ou sala...',
              hintStyle: TextStyle(
                color: isLight ? colors.textSecondary : Colors.grey[400],
                fontSize: 13,
              ),
              prefixIcon: Icon(
                Icons.search,
                color:
                    isLight ? TFPrimitiveColors.navy800 : Colors.grey[500],
                size: 20,
              ),
              border: InputBorder.none,
              contentPadding: const EdgeInsets.symmetric(
                horizontal: 10,
                vertical: 10,
              ),
            ),
          ),
        );

        Widget buildDropdown({
          required String value,
          required List<DropdownMenuItem<String>> items,
          required ValueChanged<String?> onChanged,
          required bool expanded,
        }) {
          return Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 2),
            decoration: BoxDecoration(
              color: isLight ? colors.surfaceSecondary : Colors.grey[50],
              borderRadius: BorderRadius.circular(10),
              border: Border.all(
                color: isLight ? colors.borderDefault : Colors.grey[200]!,
              ),
            ),
            child: DropdownButtonHideUnderline(
              child: DropdownButton<String>(
                value: value,
                isExpanded: expanded,
                itemHeight: null,
                dropdownColor: isLight ? colors.surface : null,
                iconEnabledColor:
                    isLight ? TFPrimitiveColors.navy800 : null,
                style: TextStyle(
                  fontSize: 13,
                  color:
                      isLight ? TFPrimitiveColors.navy900 : Colors.black87,
                  fontWeight: FontWeight.bold,
                ),
                items: items,
                onChanged: onChanged,
              ),
            ),
          );
        }

        final demandaDropdown = buildDropdown(
          value: _filtroDemanda,
          expanded: isCompactBar,
          items: const [
            DropdownMenuItem(
              value: 'TODOS',
              child: Text(
                'Todas Demandas',
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
              ),
            ),
            DropdownMenuItem(
              value: 'NOTAS',
              child: Text(
                'Apenas Notas SAP',
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
              ),
            ),
            DropdownMenuItem(
              value: 'ORDENS',
              child: Text(
                'Apenas Ordens',
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ],
          onChanged: (val) {
            if (val != null) {
              setState(() {
                _filtroDemanda = val;
                _buildGraphStructure();
              });
            }
          },
        );

        final criticidadeDropdown = buildDropdown(
          value: _filtroCriticidade,
          expanded: isCompactBar,
          items: const [
            DropdownMenuItem(
              value: 'TODOS',
              child: Text(
                'Todos os Prazos',
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
              ),
            ),
            DropdownMenuItem(
              value: 'CRITICOS',
              child: Text(
                'Críticos (≤ 7 dias)',
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
              ),
            ),
            DropdownMenuItem(
              value: 'NORMAL',
              child: Text(
                'Fora de Risco',
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ],
          onChanged: (val) {
            if (val != null) {
              setState(() {
                _filtroCriticidade = val;
                _buildGraphStructure();
              });
            }
          },
        );

        final orientationToggle = Container(
          decoration: BoxDecoration(
            color: isLight ? colors.surfaceSecondary : Colors.grey[50],
            borderRadius: BorderRadius.circular(10),
            border: Border.all(
              color: isLight ? colors.borderDefault : Colors.grey[200]!,
            ),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              DecoratedBox(
                decoration: BoxDecoration(
                  color: isLight && !_isVertical
                      ? TFPrimitiveColors.navy800
                      : Colors.transparent,
                  borderRadius: const BorderRadius.horizontal(
                    left: Radius.circular(9),
                  ),
                ),
                child: IconButton(
                  tooltip: 'Layout Horizontal',
                  icon: Icon(
                    Icons.settings_ethernet,
                    color: isLight
                        ? (!_isVertical
                            ? Colors.white
                            : TFPrimitiveColors.navy800)
                        : (!_isVertical ? Colors.blue[800] : Colors.grey[500]),
                    size: 18,
                  ),
                  onPressed: () {
                    if (_isVertical) {
                      setState(() {
                        _isVertical = false;
                        _updateLayoutOrientation();
                        _buildGraphStructure();
                      });
                    }
                  },
                ),
              ),
              Container(
                width: 1,
                height: 24,
                color: isLight ? colors.borderDefault : Colors.grey[200],
              ),
              DecoratedBox(
                decoration: BoxDecoration(
                  color: isLight && _isVertical
                      ? TFPrimitiveColors.navy800
                      : Colors.transparent,
                  borderRadius: const BorderRadius.horizontal(
                    right: Radius.circular(9),
                  ),
                ),
                child: IconButton(
                  tooltip: 'Layout Vertical',
                  icon: Icon(
                    Icons.schema_outlined,
                    color: isLight
                        ? (_isVertical
                            ? Colors.white
                            : TFPrimitiveColors.navy800)
                        : (_isVertical ? Colors.blue[800] : Colors.grey[500]),
                    size: 18,
                  ),
                  onPressed: () {
                    if (!_isVertical) {
                      setState(() {
                        _isVertical = true;
                        _updateLayoutOrientation();
                        _buildGraphStructure();
                      });
                    }
                  },
                ),
              ),
            ],
          ),
        );

        return Container(
          key: const ValueKey('cluster_graph_filter_bar'),
          padding: EdgeInsets.symmetric(
            horizontal: isCompactBar ? 12 : 20,
            vertical: isCompactBar ? 10 : 12,
          ),
          decoration: BoxDecoration(
            color: isLight ? colors.surface : Colors.white,
            border: Border(
              bottom: BorderSide(
                color: isLight ? colors.borderSubtle : Colors.grey[200]!,
                width: isLight ? 1.0 : 1.5,
              ),
            ),
            boxShadow: isLight
                ? null
                : [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: 0.03),
                      blurRadius: 4,
                      offset: const Offset(0, 2),
                    ),
                  ],
          ),
          child: isCompactBar
              ? Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    searchField,
                    const SizedBox(height: 8),
                    if (constraints.maxWidth >= 520 && textScale <= 1.4)
                      Row(
                        children: [
                          Expanded(child: demandaDropdown),
                          const SizedBox(width: 8),
                          Expanded(child: criticidadeDropdown),
                        ],
                      )
                    else ...[
                      demandaDropdown,
                      const SizedBox(height: 8),
                      criticidadeDropdown,
                    ],
                    const SizedBox(height: 8),
                    Wrap(
                      alignment: WrapAlignment.spaceBetween,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      spacing: 8,
                      runSpacing: 6,
                      children: [
                        Text(
                          'Orientação do grafo',
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            color: isLight
                                ? colors.textSecondary
                                : Colors.black87,
                          ),
                        ),
                        orientationToggle,
                      ],
                    ),
                  ],
                )
              : Row(
                  children: [
                    Expanded(flex: 3, child: searchField),
                    const SizedBox(width: 16),
                    demandaDropdown,
                    const SizedBox(width: 12),
                    criticidadeDropdown,
                    const SizedBox(width: 16),
                    orientationToggle,
                  ],
                ),
        );
      },
    );
  }

  Widget _buildResolvedDetailsPanel(
    BuildContext context, {
    bool shrinkWrapList = false,
  }) {
    if (_selectedCluster != null) {
      return _buildDetailsPanel(
        context,
        _selectedCluster!,
        shrinkWrapList: shrinkWrapList,
      );
    }
    // Consolidar todas as salas do local selecionado
    final localClusters = _filteredClusters
        .where(
          (c) =>
              c.local.trim().toUpperCase() ==
              _selectedLocalName!.toUpperCase(),
        )
        .toList();
    final todasNotas = localClusters.expand((c) => c.notas).toList();
    final todasOrdens = localClusters.expand((c) => c.ordens).toList();

    final Map<String, Map<String, dynamic>> consolidatedTarefasNotas = {};
    final Map<String, Map<String, dynamic>> consolidatedTarefasOrdens = {};
    for (final c in localClusters) {
      consolidatedTarefasNotas.addAll(c.tarefasNotas);
      consolidatedTarefasOrdens.addAll(c.tarefasOrdens);
    }

    final consolidatedCluster = AtivoCluster(
      localKey: _selectedLocalName!.toUpperCase(),
      local: _selectedLocalName!,
      sala: 'Todas as salas',
      notas: todasNotas,
      ordens: todasOrdens,
      tarefasNotas: consolidatedTarefasNotas,
      tarefasOrdens: consolidatedTarefasOrdens,
      prioridadeCritica: '',
      estaProgramado: false,
    );
    return _buildDetailsPanel(
      context,
      consolidatedCluster,
      isConsolidated: true,
      shrinkWrapList: shrinkWrapList,
    );
  }

  Widget _buildCanvas(
    BuildContext context, {
    required bool isLight,
    required TFSemanticColors colors,
    required bool compactPadding,
  }) {
    return Container(
      color: isLight ? colors.background : Colors.grey[50],
      child: graph.nodeCount() == 0
          ? Center(
              child: Padding(
                padding: const EdgeInsets.all(20.0),
                child: Text(
                  'Nenhum ativo corresponde aos filtros do grafo.',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: isLight ? colors.textSecondary : Colors.grey[700],
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            )
          : InteractiveViewer(
              key: ValueKey(
                '${_selectedCluster?.localKey}_${_selectedLocalName}_$_isVertical',
              ),
              constrained: false,
              boundaryMargin: const EdgeInsets.all(800),
              minScale: 0.1,
              maxScale: 2.0,
              child: Padding(
                padding: EdgeInsets.all(compactPadding ? 20.0 : 40.0),
                child: GraphView(
                  graph: graph,
                  algorithm: _algorithm,
                  paint: Paint()
                    ..color = isLight
                        ? TFPrimitiveColors.slate300
                        : Colors.blueGrey[200]!
                    ..strokeWidth = 2.0
                    ..style = PaintingStyle.stroke,
                  builder: (Node node) {
                    final value = node.key!.value;
                    if (value is LocalNodeData) {
                      return _buildLocalNode(context, value);
                    } else if (value is SalaNodeData) {
                      return _buildSalaNode(context, value);
                    } else if (value is DemandaNodeData) {
                      return _buildDemandaNode(context, value);
                    }
                    return const SizedBox.shrink();
                  },
                ),
              ),
            ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isLight = _isTaskFlowLightTheme(context);
    final colors = _resolveColors(context);
    final textScale = MediaQuery.textScalerOf(context).scale(14) / 14.0;
    final hasSelection =
        _selectedCluster != null || _selectedLocalName != null;

    if (widget.shrinkWrapVertical) {
      return Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _buildFilterBar(context),
          SizedBox(
            height: 300,
            child: _buildCanvas(
              context,
              isLight: isLight,
              colors: colors,
              compactPadding: true,
            ),
          ),
          if (hasSelection)
            Container(
              decoration: BoxDecoration(
                color: isLight ? colors.surface : Colors.white,
                border: Border(
                  top: BorderSide(
                    color: isLight ? colors.borderDefault : Colors.grey[200]!,
                    width: 1.5,
                  ),
                ),
              ),
              child: _buildResolvedDetailsPanel(context, shrinkWrapList: true),
            ),
        ],
      );
    }

    return LayoutBuilder(
      builder: (context, constraints) {
        final stackVertically = constraints.maxWidth < 900 || textScale > 1.3;

        if (stackVertically) {
          return SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _buildFilterBar(context),
                SizedBox(
                  height: 280,
                  child: _buildCanvas(
                    context,
                    isLight: isLight,
                    colors: colors,
                    compactPadding: true,
                  ),
                ),
                if (hasSelection)
                  Container(
                    decoration: BoxDecoration(
                      color: isLight ? colors.surface : Colors.white,
                      border: Border(
                        top: BorderSide(
                          color: isLight
                              ? colors.borderDefault
                              : Colors.grey[200]!,
                          width: 1.5,
                        ),
                      ),
                    ),
                    child: _buildResolvedDetailsPanel(
                      context,
                      shrinkWrapList: true,
                    ),
                  ),
              ],
            ),
          );
        }

        final canvas = _buildCanvas(
          context,
          isLight: isLight,
          colors: colors,
          compactPadding: false,
        );

        final panelWidth = isLight
            ? math.min(540.0, constraints.maxWidth * 0.44)
            : math.min(760.0, constraints.maxWidth * 0.65);

        return Column(
          children: [
            _buildFilterBar(context),
            Expanded(
              child: !hasSelection
                  ? canvas
                  : Row(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Expanded(child: canvas),
                        Container(
                          width: panelWidth,
                          decoration: BoxDecoration(
                            color: isLight ? colors.surface : Colors.white,
                            border: Border(
                              left: BorderSide(
                                color: isLight
                                    ? colors.borderSubtle
                                    : Colors.grey[200]!,
                                width: isLight ? 1.0 : 1.5,
                              ),
                            ),
                            boxShadow: isLight
                                ? null
                                : [
                                    BoxShadow(
                                      color:
                                          Colors.black.withValues(alpha: 0.05),
                                      blurRadius: 10,
                                      spreadRadius: 1,
                                    ),
                                  ],
                          ),
                          child: _buildResolvedDetailsPanel(
                            context,
                            shrinkWrapList: false,
                          ),
                        ),
                      ],
                    ),
            ),
          ],
        );
      },
    );
  }

  // 1. Renderiza o Hub do Local (Bola Navy/Azul com Contador de demandas gerais e gradiente)
  Widget _buildLocalNode(BuildContext context, LocalNodeData data) {
    final isLight = _isTaskFlowLightTheme(context);
    final textScale = MediaQuery.textScalerOf(context).scale(14) / 14.0;
    final isSelected = _selectedLocalName == data.name;

    // Identificar se este Local possui alguma demanda crítica ou atrasada
    final temCriticos = widget.clusters.any((c) =>
        c.local.trim().toUpperCase() == data.name.toUpperCase() &&
        ((c.diasRestantes != null && c.diasRestantes! <= 7) ||
            c.ordens.any((o) => _isOrdemCritica(o))));

    final LinearGradient gradientePadrao;
    final LinearGradient gradienteSelecionado;
    if (isLight) {
      gradientePadrao = LinearGradient(
        colors: temCriticos
            ? const [TFPrimitiveColors.red700, TFPrimitiveColors.red600]
            : const [TFPrimitiveColors.navy800, TFPrimitiveColors.navy900],
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
      );
      gradienteSelecionado = LinearGradient(
        colors: temCriticos
            ? const [TFPrimitiveColors.red600, TFPrimitiveColors.red500]
            : const [TFPrimitiveColors.navy700, TFPrimitiveColors.navy800],
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
      );
    } else {
      gradientePadrao = LinearGradient(
        colors: temCriticos
            ? [Colors.red[900]!, Colors.red[700]!]
            : [Colors.blue[900]!, Colors.blue[700]!],
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
      );
      gradienteSelecionado = LinearGradient(
        colors: temCriticos
            ? [Colors.red[700]!, Colors.red[500]!]
            : [Colors.blue[700]!, Colors.blue[500]!],
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
      );
    }

    final double nodeSize = textScale > 1.4
        ? 132.0
        : (textScale > 1.1 ? 112.0 : (isLight ? 98.0 : 95.0));

    return GestureDetector(
      onTap: () {
        setState(() {
          if (isSelected) {
            _selectedLocalName = null;
            _selectedCluster = null;
            _selectedNotasIds.clear();
            _selectedOrdensIds.clear();
          } else {
            _selectedLocalName = data.name;
            _selectedCluster = null; // Fechar sala anterior ao trocar de local

            // Inicializar seleção consolidada de todas as salas deste local
            _selectedNotasIds.clear();
            _selectedOrdensIds.clear();
            final localClusters = _filteredClusters
                .where(
                  (c) =>
                      c.local.trim().toUpperCase() == data.name.toUpperCase(),
                )
                .toList();
            for (final cluster in localClusters) {
              _selectedNotasIds.addAll(
                cluster.notas
                    .where((n) => !cluster.tarefasNotas.containsKey(n.id))
                    .map((n) => n.id),
              );
              final notasOrdemNumeros = cluster.notas
                  .map((n) => n.ordem)
                  .whereType<String>()
                  .toSet();
              final ordensNaoVinculadas = cluster.ordens
                  .where((o) => !notasOrdemNumeros.contains(o.ordem))
                  .toList();
              _selectedOrdensIds.addAll(
                ordensNaoVinculadas
                    .where((o) => !cluster.tarefasOrdens.containsKey(o.id))
                    .map((o) => o.id),
              );
            }
          }
          _buildGraphStructure();
        });
      },
      child: MouseRegion(
        cursor: SystemMouseCursors.click,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 250),
          curve: Curves.easeInOut,
          width: nodeSize,
          height: nodeSize,
          decoration: BoxDecoration(
            gradient: isSelected ? gradienteSelecionado : gradientePadrao,
            shape: BoxShape.circle,
            boxShadow: [
              BoxShadow(
                color: (temCriticos
                        ? (isLight ? TFPrimitiveColors.red600 : Colors.red)
                        : (isLight ? TFPrimitiveColors.navy800 : Colors.blue))
                    .withValues(alpha: isSelected ? 0.45 : 0.25),
                blurRadius: isSelected ? 14 : 8,
                spreadRadius: isSelected ? 3 : 1,
                offset: const Offset(0, 4),
              ),
            ],
            border: Border.all(
              color: isLight
                  ? (isSelected
                      ? (temCriticos
                          ? TFPrimitiveColors.red100
                          : TFPrimitiveColors.navy100)
                      : Colors.white.withValues(alpha: 0.35))
                  : (isSelected
                      ? (temCriticos ? Colors.red[300]! : Colors.blue[300]!)
                      : (temCriticos ? Colors.red[400]! : Colors.blue[400]!)),
              width: isSelected ? 3.0 : 1.5,
            ),
          ),
          alignment: Alignment.center,
          child: Padding(
            padding: const EdgeInsets.all(6.0),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  data.name,
                  style: TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.bold,
                    fontSize: isLight ? 10.5 : 10,
                    letterSpacing: 0.4,
                    height: 1.15,
                  ),
                  textAlign: TextAlign.center,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
                const SizedBox(height: 5),
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                  decoration: BoxDecoration(
                    color: Colors.black.withValues(alpha: 0.28),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (temCriticos)
                        const Padding(
                          padding: EdgeInsets.only(right: 3.0),
                          child: Icon(
                            Icons.warning_amber_rounded,
                            color: Colors.white,
                            size: 10,
                          ),
                        ),
                      Text(
                        '${data.totalDemandas}',
                        style: TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.w900,
                          fontSize: isLight ? 10 : 9,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  // 2. Renderiza a Sala (Capsula com prazo e contadores separados)
  Widget _buildSalaNode(BuildContext context, SalaNodeData data) {
    final isLight = _isTaskFlowLightTheme(context);
    final colors = _resolveColors(context);
    final cluster = data.cluster;
    final isSelected = _selectedCluster?.localKey == cluster.localKey;
    final colorPrazo = _getPrazoColor(cluster.diasRestantes, isLight: isLight);
    final countNotas = cluster.notas.length;
    final countOrdens = cluster.ordens.length;

    // Verificar se há itens atrasados na sala
    final temAtrasados =
        cluster.diasRestantes != null && cluster.diasRestantes! <= 0;

    return GestureDetector(
      onTap: () {
        setState(() {
          if (isSelected) {
            _selectedCluster = null;
          } else {
            _selectedCluster = cluster;
            // Inicializar seleção do painel lateral
            _selectedNotasIds.clear();
            _selectedOrdensIds.clear();
            _selectedNotasIds.addAll(
              cluster.notas
                  .where((n) => !cluster.tarefasNotas.containsKey(n.id))
                  .map((n) => n.id),
            );
            final notasOrdemNumeros =
                cluster.notas.map((n) => n.ordem).whereType<String>().toSet();
            final ordensNaoVinculadas = cluster.ordens
                .where((o) => !notasOrdemNumeros.contains(o.ordem))
                .toList();
            _selectedOrdensIds.addAll(
              ordensNaoVinculadas
                  .where((o) => !cluster.tarefasOrdens.containsKey(o.id))
                  .map((o) => o.id),
            );
          }
          _buildGraphStructure();
        });
      },
      child: MouseRegion(
        cursor: SystemMouseCursors.click,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          decoration: BoxDecoration(
            color: isLight
                ? (isSelected ? TFPrimitiveColors.navy50 : colors.surface)
                : (isSelected ? Colors.blue[50] : Colors.white),
            borderRadius: BorderRadius.circular(10),
            border: Border.all(
              color: isSelected
                  ? (isLight ? TFPrimitiveColors.navy800 : Colors.blue[700]!)
                  : colorPrazo.withValues(alpha: 0.85),
              width: isSelected ? 2.2 : 1.5,
            ),
            boxShadow: [
              BoxShadow(
                color: isSelected
                    ? (isLight ? TFPrimitiveColors.navy800 : Colors.blue)
                        .withValues(alpha: 0.14)
                    : Colors.black.withValues(alpha: 0.05),
                blurRadius: isSelected ? 8 : 4,
                offset: const Offset(0, 2),
              ),
            ],
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                temAtrasados ? Icons.error_outline : Icons.room_outlined,
                size: 16,
                color: isSelected
                    ? (isLight ? TFPrimitiveColors.navy800 : Colors.blue[800])
                    : colorPrazo,
              ),
              const SizedBox(width: 6),
              Text(
                'Sala: ${cluster.sala}',
                style: TextStyle(
                  fontSize: isLight ? 12 : 11,
                  fontWeight: FontWeight.bold,
                  color:
                      isLight ? TFPrimitiveColors.navy900 : Colors.black87,
                ),
              ),
              const SizedBox(width: 10),
              // Contadores Separados de Notas e Ordens
              if (countNotas > 0)
                Container(
                  margin: const EdgeInsets.only(right: 4),
                  padding:
                      const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                  decoration: BoxDecoration(
                    color:
                        isLight ? TFPrimitiveColors.navy50 : Colors.blue[50],
                    borderRadius: BorderRadius.circular(6),
                    border: Border.all(
                      color: isLight
                          ? TFPrimitiveColors.navy100
                          : Colors.blue[200]!,
                    ),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        Icons.push_pin,
                        size: 10,
                        color: isLight
                            ? TFPrimitiveColors.navy800
                            : Colors.blue[800],
                      ),
                      const SizedBox(width: 3),
                      Text(
                        '$countNotas',
                        style: TextStyle(
                          color: isLight
                              ? TFPrimitiveColors.navy900
                              : Colors.blue[900],
                          fontWeight: FontWeight.bold,
                          fontSize: isLight ? 10 : 9,
                        ),
                      ),
                    ],
                  ),
                ),
              if (countOrdens > 0)
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                  decoration: BoxDecoration(
                    color: isLight
                        ? TFPrimitiveColors.green50
                        : Colors.green[50],
                    borderRadius: BorderRadius.circular(6),
                    border: Border.all(
                      color: isLight
                          ? TFPrimitiveColors.green100
                          : Colors.green[200]!,
                    ),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        Icons.receipt,
                        size: 10,
                        color: isLight
                            ? TFPrimitiveColors.green700
                            : Colors.green[800],
                      ),
                      const SizedBox(width: 3),
                      Text(
                        '$countOrdens',
                        style: TextStyle(
                          color: isLight
                              ? TFPrimitiveColors.green700
                              : Colors.green[900],
                          fontWeight: FontWeight.bold,
                          fontSize: isLight ? 10 : 9,
                        ),
                      ),
                    ],
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }

  // 3. Renderiza as Notas SAP e Ordens
  Widget _buildDemandaNode(BuildContext context, DemandaNodeData data) {
    final isLight = _isTaskFlowLightTheme(context);
    final colors = _resolveColors(context);

    if (data.isNota) {
      final n = data.data as NotaSAP;
      final bool isProgramado =
          _selectedCluster?.tarefasNotas.containsKey(n.id) ?? false;
      final bool isSelected = _selectedNotasIds.contains(n.id);

      // Definir cores baseadas na prioridade
      Color priorityColor;
      Color priorityBg;
      final prioText = (n.textPrioridade ?? '').toUpperCase();
      if (prioText.contains('ALTA')) {
        priorityColor = isLight ? TFPrimitiveColors.red700 : Colors.red[900]!;
        priorityBg = isLight ? TFPrimitiveColors.red50 : Colors.red[50]!;
      } else if (prioText.contains('MÉD') || prioText.contains('MED')) {
        priorityColor =
            isLight ? TFPrimitiveColors.amber700 : Colors.orange[900]!;
        priorityBg =
            isLight ? TFPrimitiveColors.amber50 : Colors.orange[50]!;
      } else {
        priorityColor =
            isLight ? TFPrimitiveColors.navy800 : Colors.blueGrey[800]!;
        priorityBg =
            isLight ? TFPrimitiveColors.slate100 : Colors.blueGrey[50]!;
      }

      // Definir status de vencimento
      Widget? prazoWidget;
      if (n.diasRestantes != null) {
        final dias = n.diasRestantes!;
        if (dias < 0) {
          prazoWidget = Container(
            margin: const EdgeInsets.only(left: 6),
            padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 2),
            decoration: BoxDecoration(
              color: isLight ? TFPrimitiveColors.red700 : Colors.red[600],
              borderRadius: BorderRadius.circular(4),
            ),
            child: Text(
              'ATRASADA ${dias.abs()}d',
              style: TextStyle(
                color: Colors.white,
                fontSize: isLight ? 9 : 8,
                fontWeight: FontWeight.bold,
              ),
            ),
          );
        } else if (dias <= 7) {
          prazoWidget = Container(
            margin: const EdgeInsets.only(left: 6),
            padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 2),
            decoration: BoxDecoration(
              color:
                  isLight ? TFPrimitiveColors.amber700 : Colors.orange[600],
              borderRadius: BorderRadius.circular(4),
            ),
            child: Text(
              '${dias}d rest.',
              style: TextStyle(
                color: Colors.white,
                fontSize: isLight ? 9 : 8,
                fontWeight: FontWeight.bold,
              ),
            ),
          );
        }
      }

      return GestureDetector(
        onTap: () {
          if (isProgramado) return;
          setState(() {
            if (_selectedNotasIds.contains(n.id)) {
              _selectedNotasIds.remove(n.id);
            } else {
              _selectedNotasIds.add(n.id);
            }
          });
        },
        child: MouseRegion(
          cursor: isProgramado
              ? SystemMouseCursors.basic
              : SystemMouseCursors.click,
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 150),
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
            decoration: BoxDecoration(
              color: isProgramado
                  ? (isLight ? colors.surfaceSecondary : Colors.grey[100])
                  : (isSelected
                      ? (isLight
                          ? TFPrimitiveColors.navy800
                          : Colors.blue[600])
                      : (isLight
                          ? TFPrimitiveColors.navy50
                          : Colors.blue[50])),
              borderRadius: BorderRadius.circular(8),
              border: Border.all(
                color: isProgramado
                    ? (isLight ? colors.borderDefault : Colors.grey[400]!)
                    : (isLight
                        ? TFPrimitiveColors.navy800
                        : Colors.blue[700]!),
                width: isSelected ? 2.0 : 1.0,
              ),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.04),
                  blurRadius: 3,
                  offset: const Offset(0, 1),
                ),
              ],
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  Icons.push_pin,
                  size: 12,
                  color: isProgramado
                      ? (isLight ? colors.textSecondary : Colors.grey[600])
                      : (isSelected
                          ? Colors.white
                          : (isLight
                              ? TFPrimitiveColors.navy800
                              : Colors.blue[800])),
                ),
                const SizedBox(width: 4),
                Text(
                  'Nota ${n.nota}${n.statusUsuario != null && n.statusUsuario!.isNotEmpty ? " [${n.statusUsuario}]" : ""}',
                  style: TextStyle(
                    fontSize: isLight ? 11 : 10,
                    fontWeight: FontWeight.bold,
                    color: isProgramado
                        ? (isLight ? colors.textSecondary : Colors.grey[600])
                        : (isSelected
                            ? Colors.white
                            : (isLight
                                ? TFPrimitiveColors.navy900
                                : Colors.blue[900])),
                  ),
                ),
                if (!isProgramado && n.textPrioridade != null) ...[
                  const SizedBox(width: 6),
                  Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 5, vertical: 2),
                    decoration: BoxDecoration(
                      color: isSelected
                          ? Colors.white.withValues(alpha: 0.2)
                          : priorityBg,
                      borderRadius: BorderRadius.circular(4),
                    ),
                    child: Text(
                      n.textPrioridade!,
                      style: TextStyle(
                        fontSize: isLight ? 9 : 8,
                        fontWeight: FontWeight.w900,
                        color: isSelected ? Colors.white : priorityColor,
                      ),
                    ),
                  ),
                ],
                if (!isProgramado && prazoWidget != null) prazoWidget,
              ],
            ),
          ),
        ),
      );
    } else {
      final o = data.data as Ordem;
      final bool isProgramado =
          _selectedCluster?.tarefasOrdens.containsKey(o.id) ?? false;
      final bool isSelected = _selectedOrdensIds.contains(o.id);

      // Calcular prazo da Ordem
      Widget? prazoWidget;
      final limite = o.tolerancia ?? o.fimBase;
      if (limite != null) {
        final diff = limite.difference(DateTime.now()).inDays;
        if (diff < 0) {
          prazoWidget = Container(
            margin: const EdgeInsets.only(left: 6),
            padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 2),
            decoration: BoxDecoration(
              color: isLight ? TFPrimitiveColors.red700 : Colors.red[600],
              borderRadius: BorderRadius.circular(4),
            ),
            child: Text(
              'ATRASADA ${diff.abs()}d',
              style: TextStyle(
                color: Colors.white,
                fontSize: isLight ? 9 : 8,
                fontWeight: FontWeight.bold,
              ),
            ),
          );
        } else if (diff <= 7) {
          prazoWidget = Container(
            margin: const EdgeInsets.only(left: 6),
            padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 2),
            decoration: BoxDecoration(
              color:
                  isLight ? TFPrimitiveColors.amber700 : Colors.orange[600],
              borderRadius: BorderRadius.circular(4),
            ),
            child: Text(
              '${diff}d rest.',
              style: TextStyle(
                color: Colors.white,
                fontSize: isLight ? 9 : 8,
                fontWeight: FontWeight.bold,
              ),
            ),
          );
        }
      }

      return GestureDetector(
        onTap: () {
          if (isProgramado) return;
          setState(() {
            if (_selectedOrdensIds.contains(o.id)) {
              _selectedOrdensIds.remove(o.id);
            } else {
              _selectedOrdensIds.add(o.id);
            }
          });
        },
        child: MouseRegion(
          cursor: isProgramado
              ? SystemMouseCursors.basic
              : SystemMouseCursors.click,
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 150),
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
            decoration: BoxDecoration(
              color: isProgramado
                  ? (isLight ? colors.surfaceSecondary : Colors.grey[100])
                  : (isSelected
                      ? (isLight
                          ? TFPrimitiveColors.green700
                          : Colors.green[600])
                      : (isLight
                          ? TFPrimitiveColors.green50
                          : Colors.green[50])),
              borderRadius: BorderRadius.circular(8),
              border: Border.all(
                color: isProgramado
                    ? (isLight ? colors.borderDefault : Colors.grey[400]!)
                    : (isLight
                        ? TFPrimitiveColors.green600
                        : Colors.green[700]!),
                width: isSelected ? 2.0 : 1.0,
              ),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.04),
                  blurRadius: 3,
                  offset: const Offset(0, 1),
                ),
              ],
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  Icons.receipt,
                  size: 12,
                  color: isProgramado
                      ? (isLight ? colors.textSecondary : Colors.grey[600])
                      : (isSelected
                          ? Colors.white
                          : (isLight
                              ? TFPrimitiveColors.green700
                              : Colors.green[800])),
                ),
                const SizedBox(width: 4),
                Text(
                  'Ordem ${o.ordem}${o.statusUsuario != null && o.statusUsuario!.isNotEmpty ? " [${o.statusUsuario}]" : ""}',
                  style: TextStyle(
                    fontSize: isLight ? 11 : 10,
                    fontWeight: FontWeight.bold,
                    color: isProgramado
                        ? (isLight ? colors.textSecondary : Colors.grey[600])
                        : (isSelected
                            ? Colors.white
                            : (isLight
                                ? TFPrimitiveColors.green700
                                : Colors.green[900])),
                  ),
                ),
                if (!isProgramado && o.tipo != null) ...[
                  const SizedBox(width: 6),
                  Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 5, vertical: 2),
                    decoration: BoxDecoration(
                      color: isSelected
                          ? Colors.white.withValues(alpha: 0.2)
                          : (isLight
                              ? TFPrimitiveColors.green100
                              : Colors.green[100]),
                      borderRadius: BorderRadius.circular(4),
                    ),
                    child: Text(
                      o.tipo!,
                      style: TextStyle(
                        fontSize: isLight ? 9 : 8,
                        fontWeight: FontWeight.w900,
                        color: isSelected
                            ? Colors.white
                            : (isLight
                                ? TFPrimitiveColors.green700
                                : Colors.green[900]),
                      ),
                    ),
                  ),
                ],
                if (!isProgramado && prazoWidget != null) prazoWidget,
              ],
            ),
          ),
        ),
      );
    }
  }

  // 4. Painel de Detalhes (Lateral no Desktop, Empilhado em Largura Estreita)
  Widget _buildDetailsPanel(
    BuildContext context,
    AtivoCluster cluster, {
    bool isConsolidated = false,
    bool shrinkWrapList = false,
  }) {
    final isLight = _isTaskFlowLightTheme(context);
    final colors = _resolveColors(context);
    final colorPrazo = _getPrazoColor(cluster.diasRestantes, isLight: isLight);
    final hasSelection =
        _selectedNotasIds.isNotEmpty || _selectedOrdensIds.isNotEmpty;

    final demandCards = <Widget>[
      ...cluster.notas.map((n) {
                  final isProgramado = cluster.tarefasNotas.containsKey(n.id);
                  final isSelected = _selectedNotasIds.contains(n.id);
                  return InkWell(
                    onTap: isProgramado
                        ? null
                        : () {
                            setState(() {
                              if (isSelected) {
                                _selectedNotasIds.remove(n.id);
                              } else {
                                _selectedNotasIds.add(n.id);
                              }
                            });
                          },
                    child: Container(
                      margin: const EdgeInsets.symmetric(
                        vertical: 4.0,
                        horizontal: 2.0,
                      ),
                      decoration: BoxDecoration(
                        color: isSelected
                            ? (isLight
                                ? TFPrimitiveColors.navy50
                                : Colors.indigo.shade50
                                    .withValues(alpha: 0.4))
                            : (isLight ? colors.surface : Colors.white),
                        borderRadius: BorderRadius.circular(8.0),
                        border: Border.all(
                          color: isLight
                              ? (isSelected
                                  ? TFPrimitiveColors.navy800
                                  : colors.borderSubtle)
                              : Colors.grey.shade200,
                        ),
                      ),
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(8.0),
                        child: IntrinsicHeight(
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              Container(
                                width: 4.0,
                                color: isProgramado
                                    ? Colors.grey
                                    : (isLight
                                        ? TFPrimitiveColors.navy800
                                        : Colors.indigo.shade600),
                              ),
                              Expanded(
                                child: Padding(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 8.0,
                                    vertical: 8.0,
                                  ),
                                  child: Row(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Checkbox(
                                        value: isSelected,
                                        activeColor: isLight
                                            ? TFPrimitiveColors.navy800
                                            : null,
                                        onChanged: isProgramado
                                            ? null
                                            : (val) {
                                                setState(() {
                                                  if (val == true) {
                                                    _selectedNotasIds.add(n.id);
                                                  } else {
                                                    _selectedNotasIds
                                                        .remove(n.id);
                                                  }
                                                });
                                              },
                                      ),
                                      const SizedBox(width: 6),
                                      Expanded(
                                        child: Column(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.start,
                                          children: [
                                            Wrap(
                                              spacing: 6,
                                              runSpacing: 4,
                                              crossAxisAlignment:
                                                  WrapCrossAlignment.center,
                                              children: [
                                                Container(
                                                  padding: const EdgeInsets
                                                      .symmetric(
                                                    horizontal: 6,
                                                    vertical: 2,
                                                  ),
                                                  decoration: BoxDecoration(
                                                    color: isProgramado
                                                        ? Colors.grey.shade200
                                                        : (isLight
                                                            ? TFPrimitiveColors
                                                                .navy50
                                                            : Colors.indigo
                                                                .shade50),
                                                    borderRadius:
                                                        BorderRadius.circular(
                                                      4.0,
                                                    ),
                                                  ),
                                                  child: Text(
                                                    'NOTA',
                                                    style: TextStyle(
                                                      fontSize:
                                                          isLight ? 10 : 9,
                                                      fontWeight:
                                                          FontWeight.bold,
                                                      color: isProgramado
                                                          ? Colors.grey
                                                          : (isLight
                                                              ? TFPrimitiveColors
                                                                  .navy800
                                                              : Colors.indigo
                                                                  .shade700),
                                                    ),
                                                  ),
                                                ),
                                                Text(
                                                  n.nota,
                                                  style: TextStyle(
                                                    fontSize:
                                                        isLight ? 12.5 : 12,
                                                    fontWeight: FontWeight.bold,
                                                    color: isProgramado
                                                        ? Colors.grey
                                                        : (isLight
                                                            ? colors.textPrimary
                                                            : Colors.black87),
                                                  ),
                                                ),
                                              ],
                                            ),
                                            const SizedBox(height: 4),
                                            Text(
                                              n.descricao ?? '',
                                              style: TextStyle(
                                                fontSize: 12,
                                                color: isProgramado
                                                    ? Colors.grey
                                                    : (isLight
                                                        ? colors.textPrimary
                                                        : Colors.black87),
                                              ),
                                            ),
                                            const SizedBox(height: 4),
                                            Text(
                                              isProgramado
                                                  ? '📅 Programada: ${cluster.tarefasNotas[n.id]?['tarefa']}${isConsolidated ? ' | Sala: ${n.sala ?? "N/A"}' : ''} | Status: ${n.statusUsuario ?? "N/A"} | Vencimento: ${_formatDate(n.dataVencimento)}'
                                                  : '📅 Vencimento: ${_formatDate(n.dataVencimento)}${isConsolidated ? ' | Sala: ${n.sala ?? "N/A"}' : ''} | Status: ${n.statusUsuario ?? "N/A"}',
                                              style: TextStyle(
                                                fontSize: isLight ? 11 : 10,
                                                color: isProgramado
                                                    ? Colors.grey
                                                    : (isLight
                                                        ? colors.textSecondary
                                                        : Colors.grey[600]),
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
                      ),
                    ),
                  );
                }),
                ...(() {
                  final notasOrdemNumeros = cluster.notas
                      .map((n) => n.ordem)
                      .whereType<String>()
                      .toSet();
                  final ordensNaoVinculadas = cluster.ordens
                      .where((o) => !notasOrdemNumeros.contains(o.ordem))
                      .toList();
                  return ordensNaoVinculadas.map((o) {
                    final isProgramado = cluster.tarefasOrdens.containsKey(o.id);
                    final isSelected = _selectedOrdensIds.contains(o.id);
                    return InkWell(
                      onTap: isProgramado
                          ? null
                          : () {
                              setState(() {
                                if (isSelected) {
                                  _selectedOrdensIds.remove(o.id);
                                } else {
                                  _selectedOrdensIds.add(o.id);
                                }
                              });
                            },
                      child: Container(
                        margin: const EdgeInsets.symmetric(
                          vertical: 4.0,
                          horizontal: 2.0,
                        ),
                        decoration: BoxDecoration(
                          color: isSelected
                              ? (isLight
                                  ? TFPrimitiveColors.green50
                                  : Colors.teal.shade50
                                      .withValues(alpha: 0.4))
                              : (isLight ? colors.surface : Colors.white),
                          borderRadius: BorderRadius.circular(8.0),
                          border: Border.all(
                            color: isLight
                                ? (isSelected
                                    ? TFPrimitiveColors.green600
                                    : colors.borderSubtle)
                                : Colors.grey.shade200,
                          ),
                        ),
                        child: ClipRRect(
                          borderRadius: BorderRadius.circular(8.0),
                          child: IntrinsicHeight(
                            child: Row(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                Container(
                                  width: 4.0,
                                  color: isProgramado
                                      ? Colors.grey
                                      : (isLight
                                          ? TFPrimitiveColors.green600
                                          : Colors.teal.shade600),
                                ),
                                Expanded(
                                  child: Padding(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 8.0,
                                      vertical: 8.0,
                                    ),
                                    child: Row(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Checkbox(
                                          value: isSelected,
                                          activeColor: isLight
                                              ? TFPrimitiveColors.green700
                                              : null,
                                          onChanged: isProgramado
                                              ? null
                                              : (val) {
                                                  setState(() {
                                                    if (val == true) {
                                                      _selectedOrdensIds
                                                          .add(o.id);
                                                    } else {
                                                      _selectedOrdensIds
                                                          .remove(o.id);
                                                    }
                                                  });
                                                },
                                        ),
                                        const SizedBox(width: 6),
                                        Expanded(
                                          child: Column(
                                            crossAxisAlignment:
                                                CrossAxisAlignment.start,
                                            children: [
                                              Wrap(
                                                spacing: 6,
                                                runSpacing: 4,
                                                crossAxisAlignment:
                                                    WrapCrossAlignment.center,
                                                children: [
                                                  Container(
                                                    padding: const EdgeInsets
                                                        .symmetric(
                                                      horizontal: 6,
                                                      vertical: 2,
                                                    ),
                                                    decoration: BoxDecoration(
                                                      color: isProgramado
                                                          ? Colors.grey.shade200
                                                          : (isLight
                                                              ? TFPrimitiveColors
                                                                  .green50
                                                              : Colors.teal
                                                                  .shade50),
                                                      borderRadius:
                                                          BorderRadius.circular(
                                                        4.0,
                                                      ),
                                                    ),
                                                    child: Text(
                                                      'ORDEM',
                                                      style: TextStyle(
                                                        fontSize:
                                                            isLight ? 10 : 9,
                                                        fontWeight:
                                                            FontWeight.bold,
                                                        color: isProgramado
                                                            ? Colors.grey
                                                            : (isLight
                                                                ? TFPrimitiveColors
                                                                    .green700
                                                                : Colors.teal
                                                                    .shade700),
                                                      ),
                                                    ),
                                                  ),
                                                  Text(
                                                    o.ordem,
                                                    style: TextStyle(
                                                      fontSize:
                                                          isLight ? 12.5 : 12,
                                                      fontWeight:
                                                          FontWeight.bold,
                                                      color: isProgramado
                                                          ? Colors.grey
                                                          : (isLight
                                                              ? colors
                                                                  .textPrimary
                                                              : Colors.black87),
                                                    ),
                                                  ),
                                                ],
                                              ),
                                              const SizedBox(height: 4),
                                              Text(
                                                o.textoBreve ?? '',
                                                style: TextStyle(
                                                  fontSize: 12,
                                                  color: isProgramado
                                                      ? Colors.grey
                                                      : (isLight
                                                          ? colors.textPrimary
                                                          : Colors.black87),
                                                ),
                                              ),
                                              const SizedBox(height: 4),
                                              Text(
                                                isProgramado
                                                    ? '📅 Programada: ${cluster.tarefasOrdens[o.id]?['tarefa']}${isConsolidated ? ' | Sala: ${o.sala ?? "N/A"}' : ''} | Status: ${o.statusUsuario ?? "N/A"} | Tolerância: ${_formatDate(o.tolerancia ?? o.fimBase)}'
                                                    : '📅 Tolerância: ${_formatDate(o.tolerancia ?? o.fimBase)}${isConsolidated ? ' | Sala: ${o.sala ?? "N/A"}' : ''} | Status: ${o.statusUsuario ?? "N/A"}',
                                                style: TextStyle(
                                                  fontSize: isLight ? 11 : 10,
                                                  color: isProgramado
                                                      ? Colors.grey
                                                      : (isLight
                                                          ? colors.textSecondary
                                                          : Colors.grey[600]),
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
                        ),
                      ),
                    );
                  });
                }()),
    ];

    return Padding(
      padding: const EdgeInsets.all(14.0),
      child: Column(
        mainAxisSize: shrinkWrapList ? MainAxisSize.min : MainAxisSize.max,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (isLight)
                Container(
                  padding: const EdgeInsets.all(7),
                  decoration: BoxDecoration(
                    color: TFPrimitiveColors.navy800,
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: const Icon(
                    Icons.place,
                    color: Colors.white,
                    size: 18,
                  ),
                )
              else
                Icon(Icons.place, color: colorPrazo, size: 24),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      isConsolidated
                          ? 'Consolidado - Local: ${cluster.local}'
                          : cluster.local,
                      style: TextStyle(
                        fontWeight: FontWeight.bold,
                        fontSize: isLight ? 14.5 : 14,
                        color: isLight ? TFPrimitiveColors.navy900 : null,
                      ),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: 2),
                    Text(
                      isConsolidated
                          ? 'Todas as salas  |  ${cluster.totalDemandas} Demanda(s)'
                          : 'Sala: ${cluster.sala}  |  ${cluster.totalDemandas} Demanda(s)',
                      style: TextStyle(
                        color:
                            isLight ? colors.textSecondary : Colors.grey[700],
                        fontSize: 12,
                        fontWeight:
                            isLight ? FontWeight.w600 : FontWeight.normal,
                      ),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ),
              ),
              IconButton(
                tooltip: 'Fechar detalhes',
                icon: Icon(
                  Icons.close,
                  color: isLight ? TFPrimitiveColors.navy800 : null,
                ),
                onPressed: () {
                  setState(() {
                    _selectedCluster = null;
                    _selectedLocalName = null;
                    _buildGraphStructure();
                  });
                },
              ),
            ],
          ),
          Divider(color: isLight ? colors.borderSubtle : null),
          if (shrinkWrapList)
            Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: demandCards,
            )
          else
            Expanded(
              child: ListView(
                children: demandCards,
              ),
            ),
          Divider(color: isLight ? colors.borderSubtle : null),
          SizedBox(
            width: double.infinity,
            child: Wrap(
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: 8,
              runSpacing: 4,
              children: [
                TextButton(
                  style: isLight
                      ? TextButton.styleFrom(
                          foregroundColor: TFPrimitiveColors.navy800,
                        )
                      : null,
                  onPressed: () {
                    setState(() {
                      _selectedNotasIds.addAll(
                        cluster.notas
                            .where((n) => !cluster.tarefasNotas.containsKey(n.id))
                            .map((n) => n.id),
                      );
                      final notasOrdemNumeros = cluster.notas
                          .map((n) => n.ordem)
                          .whereType<String>()
                          .toSet();
                      final ordensNaoVinculadas = cluster.ordens
                          .where((o) => !notasOrdemNumeros.contains(o.ordem))
                          .toList();
                      _selectedOrdensIds.addAll(
                        ordensNaoVinculadas
                            .where(
                              (o) => !cluster.tarefasOrdens.containsKey(o.id),
                            )
                            .map((o) => o.id),
                      );
                    });
                  },
                  child: const Text(
                    'Selecionar Todas',
                    style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
                  ),
                ),
                TextButton(
                  style: isLight
                      ? TextButton.styleFrom(
                          foregroundColor: colors.textSecondary,
                        )
                      : null,
                  onPressed: () {
                    setState(() {
                      _selectedNotasIds.clear();
                      _selectedOrdensIds.clear();
                    });
                  },
                  child: const Text(
                    'Limpar',
                    style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 8),
          SizedBox(
            width: double.infinity,
            child: ElevatedButton.icon(
              style: isLight
                  ? ElevatedButton.styleFrom(
                      backgroundColor: TFPrimitiveColors.navy800,
                      foregroundColor: Colors.white,
                      disabledBackgroundColor: colors.disabled,
                      disabledForegroundColor: colors.textDisabled,
                      elevation: 0,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 12,
                      ),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(10),
                      ),
                    )
                  : null,
              onPressed: (hasSelection && widget.canEditTasks)
                  ? () {
                      final selecionadasNotas = cluster.notas
                          .where((n) => _selectedNotasIds.contains(n.id))
                          .toList();
                      final notasOrdemNumeros = cluster.notas
                          .map((n) => n.ordem)
                          .whereType<String>()
                          .toSet();
                      final ordensNaoVinculadas = cluster.ordens
                          .where((o) => !notasOrdemNumeros.contains(o.ordem))
                          .toList();
                      final selecionadasOrdens = ordensNaoVinculadas
                          .where((o) => _selectedOrdensIds.contains(o.id))
                          .toList();
                      widget.onProgramar(
                        cluster,
                        selecionadasNotas,
                        selecionadasOrdens,
                      );
                    }
                  : null,
              icon: const Icon(Icons.flash_on, size: 16),
              label: const Text(
                'Programar Selecionados',
                softWrap: true,
              ),
            ),
          ),
        ],
      ),
    );
  }

  String _formatDate(DateTime? dt) {
    if (dt == null) return 'N/A';
    final d = dt.day.toString().padLeft(2, '0');
    final m = dt.month.toString().padLeft(2, '0');
    final y = dt.year;
    return '$d/$m/$y';
  }
}
