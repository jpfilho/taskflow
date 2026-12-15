import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart';
import 'dart:async';
import '../models/hora_sap.dart';
import '../services/hora_sap_service.dart';
import '../design_system/taskflow_design_system.dart';
import '../services/sap_robo_sync_service.dart';
import 'horas_metas_view.dart';
import 'confirmacao_form_dialog.dart';
import 'common/sap_robo_sync_badge.dart';
import 'common/sap_table_style.dart';

String _formatHoraDate(DateTime? date) {
  if (date == null) return '-';
  return '${date.day.toString().padLeft(2, '0')}/${date.month.toString().padLeft(2, '0')}/${date.year}';
}

String _formatHoraTime(String? time) {
  if (time == null || time.isEmpty) return '-';
  return time;
}

String _formatHoraDouble(double? value) {
  if (value == null) return '-';
  return value.toStringAsFixed(2);
}

bool _hasHoraInfoValue(String? value) {
  return value != null && value.isNotEmpty && value != '-';
}

class HorasSAPView extends StatefulWidget {
  final String? searchQuery;
  final String? modoVisualizacao; // Controlado pelo Main para integrar com footbar
  final ValueChanged<String>? onModoChange;
  final VoidCallback? onRefresh; // Para acionar reload a partir de filhos (ex: HorasMetasView)
  final HoraSAPService? service;

  const HorasSAPView({
    super.key,
    this.searchQuery,
    this.modoVisualizacao,
    this.onModoChange,
    this.onRefresh,
    this.service,
  });

  @override
  State<HorasSAPView> createState() => HorasSAPViewState();
}

class HorasSAPViewState extends State<HorasSAPView> {
  late final HoraSAPService _service;
  List<HoraSAP> _horas = [];
  bool _isLoading = false;
  int _totalHoras = 0;
  int _paginaAtual = 0;
  final int _itensPorPagina = 50;
  String _searchQuery = '';
  String _modoVisualizacao = 'metas'; // 'tabela' ou 'metas'
  int _metasViewKey = 0; // Key para forçar rebuild do HorasMetasView
  int _loadRequestId = 0;
  int _roboSyncRefreshSeq = 0;

  @override
  void initState() {
    super.initState();
    _service = widget.service ?? HoraSAPService();
    _searchQuery = widget.searchQuery ?? '';
    _modoVisualizacao = widget.modoVisualizacao ?? _modoVisualizacao;
    _loadHoras();
  }

  @override
  void didUpdateWidget(HorasSAPView oldWidget) {
    super.didUpdateWidget(oldWidget);
    final nextSearchQuery = widget.searchQuery ?? '';
    if (nextSearchQuery != _searchQuery) {
      setState(() {
        _searchQuery = nextSearchQuery;
        _paginaAtual = 0;
      });
      _loadHoras();
    }

    if (widget.modoVisualizacao != null &&
        widget.modoVisualizacao != _modoVisualizacao) {
      setState(() {
        _modoVisualizacao = widget.modoVisualizacao!;
      });
    }
  }

  void _irParaPagina(int novaPagina) {
    if (novaPagina < 0 || novaPagina == _paginaAtual) return;
    setState(() {
      _paginaAtual = novaPagina;
    });
    _loadHoras();
  }

  bool _isLoadRequestCurrent({
    required int requestId,
    required String searchQuery,
    required int pagina,
  }) {
    return mounted &&
        requestId == _loadRequestId &&
        searchQuery == _searchQuery &&
        pagina == _paginaAtual;
  }

  /// Chamado pelo HeaderBar (botão Atualizar) para recarregar dados.
  void refresh() {
    setState(() {
      _paginaAtual = 0;
      _roboSyncRefreshSeq++;
    });
    _loadHoras();
    widget.onRefresh?.call();
    if (_modoVisualizacao == 'metas') {
      setState(() {
        _metasViewKey = DateTime.now().millisecondsSinceEpoch;
      });
    }
  }

  Future<void> _loadHoras() async {
    final requestId = ++_loadRequestId;
    final searchQuerySnapshot = _searchQuery;
    final paginaSnapshot = _paginaAtual;
    final inicioSnapshot = paginaSnapshot * _itensPorPagina;
    final temBusca = searchQuerySnapshot.isNotEmpty;

    // Janela padrão: últimos 3 meses (reduz volume para evitar timeouts)
    final agora = DateTime.now();
    final DateTime? dataInicioSnapshot =
        temBusca ? null : DateTime(agora.year, agora.month - 3, 1);
    final DateTime? dataFimSnapshot = temBusca ? null : agora;
    final String? termoBuscaSnapshot = temBusca ? searchQuerySnapshot : null;

    setState(() {
      _isLoading = true;
    });

    try {
      // Buscar página no backend com paginação (e busca textual se houver)
      final horasPagina = await _service.getAllHoras(
        limit: _itensPorPagina,
        offset: inicioSnapshot,
        dataLancamentoInicio: dataInicioSnapshot,
        dataLancamentoFim: dataFimSnapshot,
        searchQuery: termoBuscaSnapshot,
      );

      if (!_isLoadRequestCurrent(
        requestId: requestId,
        searchQuery: searchQuerySnapshot,
        pagina: paginaSnapshot,
      )) {
        return;
      }

      // Contar total no backend (para paginação) com a mesma captura de busca e janela
      final total = await _service.contarHoras(
        dataLancamentoInicio: dataInicioSnapshot,
        dataLancamentoFim: dataFimSnapshot,
        searchQuery: termoBuscaSnapshot,
      );

      if (!_isLoadRequestCurrent(
        requestId: requestId,
        searchQuery: searchQuerySnapshot,
        pagina: paginaSnapshot,
      )) {
        return;
      }

      setState(() {
        _horas = horasPagina;
        _totalHoras = total;
        _isLoading = false;
      });
    } catch (e) {
      if (!_isLoadRequestCurrent(
        requestId: requestId,
        searchQuery: searchQuerySnapshot,
        pagina: paginaSnapshot,
      )) {
        return;
      }
      if (kDebugMode) debugPrint('❌ Erro ao carregar horas: $e');
      setState(() {
        _isLoading = false;
      });
      ScaffoldMessenger.maybeOf(context)?.showSnackBar(
        SnackBar(
          content: Text('Erro ao carregar horas (últimos 3 meses): $e'),
          backgroundColor: Colors.red,
        ),
      );
    }
  }

  String _formatDate(DateTime? date) => _formatHoraDate(date);

  String _formatTime(String? time) => _formatHoraTime(time);

  String _formatDouble(double? value) => _formatHoraDouble(value);

  bool _isTemaClaroExclusivo(BuildContext context) {
    final theme = Theme.of(context);
    if (theme.brightness != Brightness.light) return false;
    final colors = context.tfColors;
    final isAxia = colors.primary == TFPrimitiveColors.axiaBlue ||
        colors.background == TFPrimitiveColors.axiaOffWhite ||
        colors.textPrimary == TFPrimitiveColors.axiaNavy;
    return !isAxia;
  }

  bool _usarPaginacaoUnica(BuildContext context) {
    final media = MediaQuery.of(context);
    final isCompact = media.size.width < TFBreakpoints.sm;
    final isHighTextScale = media.textScaler.scale(1.0) >= 1.3;
    return _isTemaClaroExclusivo(context) || isCompact || isHighTextScale;
  }

  Future<void> _usarNaConfirmacao(BuildContext dialogContext, HoraSAP hora) async {
    Navigator.of(dialogContext).pop();
    if (!mounted) return;
    // Abre o formulário já com a ordem preenchida e carrega operações disponíveis
    await showDialog<bool>(
      context: context,
      builder: (context) => ConfirmacaoFormDialog(initialOrdem: hora.ordem ?? ''),
    );
    // Após fechar o formulário, atualiza a listagem
    if (mounted) {
      refresh();
    }
  }

  void _mostrarDetalhesHora(HoraSAP hora) {
    final isClaroExclusivo = _isTemaClaroExclusivo(context);

    showDialog(
      context: context,
      builder: (dialogContext) {
        if (isClaroExclusivo) {
          return HoraSAPDetalheClaroDialog(
            hora: hora,
            onFechar: () => Navigator.of(dialogContext).pop(),
            onUsarNaConfirmacao: () => _usarNaConfirmacao(dialogContext, hora),
          );
        }
        return _buildDetalhesHoraLegadoDialog(dialogContext, hora);
      },
    );
  }

  Widget _buildDetalhesHoraLegadoDialog(BuildContext dialogContext, HoraSAP hora) {
    final colors = dialogContext.tfColors;
    final typography = dialogContext.tfTypography;

    return Dialog(
      backgroundColor: colors.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(color: colors.borderSubtle),
      ),
      child: Container(
        width: 600,
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(Icons.access_time_filled, color: colors.primary, size: 22),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'Detalhes da Hora: ${hora.ordem ?? 'N/A'}',
                    style: typography.cardTitle.copyWith(
                      color: colors.textPrimary,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
                IconButton(
                  icon: Icon(Icons.close, size: 18, color: colors.textSecondary),
                  onPressed: () => Navigator.of(dialogContext).pop(),
                ),
              ],
            ),
            Divider(height: 24, color: colors.borderSubtle),
            Flexible(
              child: SingleChildScrollView(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    _buildInfoRow('Data Lançamento', _formatDate(hora.dataLancamento)),
                    _buildInfoRow('Início Real', _formatDate(hora.inicioReal)),
                    _buildInfoRow('Data Fim Real', _formatDate(hora.dataFimReal)),
                    _buildInfoRow('Hora Início Real', _formatTime(hora.horaInicioReal)),
                    _buildInfoRow('Tipo Ordem', hora.tipoOrdem),
                    _buildInfoRow('Ordem', hora.ordem),
                    _buildInfoRow('Operação', hora.operacao),
                    _buildInfoRow('Trabalho Real', _formatDouble(hora.trabalhoReal)),
                    _buildInfoRow('Trabalho Planejado', _formatDouble(hora.trabalhoPlanejado)),
                    _buildInfoRow('Trabalho Restante', _formatDouble(hora.trabalhoRestante)),
                    _buildInfoRow('Tipo Atividade Real', hora.tipoAtividadeReal),
                    _buildInfoRow('Número Pessoa', hora.numeroPessoa),
                    _buildInfoRow('Nome Empregado', hora.nomeEmpregado),
                    _buildInfoRow('Status Sistema', hora.statusSistema),
                    _buildInfoRow('Texto Confirmação', hora.textoConfirmacao),
                    _buildInfoRow('Confirmação', hora.confirmacao),
                    _buildInfoRow('STD', hora.std),
                    _buildInfoRow('Finalizado', hora.finalizado),
                    _buildInfoRow('Campo S', hora.campoS),
                    _buildInfoRow('Centro Trabalho Real', hora.centroTrabalhoReal),
                  ],
                ),
              ),
            ),
            Divider(height: 24, color: colors.borderSubtle),
            Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                TFButton(
                  label: 'Fechar',
                  variant: TFButtonVariant.secondary,
                  onPressed: () => Navigator.of(dialogContext).pop(),
                ),
                const SizedBox(width: 12),
                TFButton(
                  label: 'Usar na Confirmação',
                  variant: TFButtonVariant.primary,
                  leadingIcon: Icons.check,
                  onPressed: () => _usarNaConfirmacao(dialogContext, hora),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildInfoRow(String label, String? value) {
    if (value == null || value.isEmpty || value == '-') {
      return const SizedBox.shrink();
    }
    final colors = context.tfColors;
    final typography = context.tfTypography;

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 160,
            child: Text(
              '$label:',
              style: typography.bodyMedium.copyWith(
                fontWeight: FontWeight.bold,
                color: colors.textSecondary,
              ),
            ),
          ),
          Expanded(
            child: Text(
              value,
              style: typography.bodyMedium.copyWith(
                color: colors.textPrimary,
              ),
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.tfColors;
    final exibirPaginacaoRodape =
        !_usarPaginacaoUnica(context) &&
        !_isLoading &&
        _modoVisualizacao == 'tabela' &&
        _totalHoras > _itensPorPagina;

    return Scaffold(
      backgroundColor: colors.background,
      body: Column(
        children: [
          if (_modoVisualizacao == 'metas' || _isLoading || _totalHoras == 0)
            Align(
              alignment: Alignment.centerLeft,
              child: SapRoboSyncBadge(
                tabela: SapRoboTabela.horasSap,
                refreshTrigger: _roboSyncRefreshSeq,
                outerPadding: const EdgeInsets.fromLTRB(14, 6, 14, 2),
              ),
            ),
          // Atualizar está no HeaderBar (desktop/tablet). Conteúdo:
          Expanded(
            child: _modoVisualizacao == 'metas'
                ? HorasMetasView(
                    key: ValueKey(_metasViewKey),
                    onRefresh: () {
                      setState(() {
                        _paginaAtual = 0;
                        _roboSyncRefreshSeq++;
                      });
                      _loadHoras();
                      widget.onRefresh?.call();
                    },
                  )
                : _isLoading
                ? const Center(child: TFLoading(message: 'Carregando horas SAP...'))
                : _totalHoras == 0
                ? const Center(
                    child: TFEmptyState(
                      icon: Icons.access_time,
                      title: 'Nenhuma hora encontrada',
                      description: 'Não foram encontrados lançamentos de horas para os filtros selecionados.',
                    ),
                  )
                : _buildTabelaView(),
          ),
          // Paginação de rodapé (mantida apenas fora do Tema Claro e layouts compactos)
          if (exibirPaginacaoRodape) _buildPagination(),
        ],
      ),
    );
  }

  Widget _buildPagination() {
    final totalPages = (_totalHoras / _itensPorPagina).ceil().clamp(1, 999999);
    return SapTableStyle.compactPaginationBar(
      context,
      currentPage: _paginaAtual + 1,
      totalPages: totalPages,
      onPrevious: _paginaAtual > 0
          ? () => _irParaPagina(_paginaAtual - 1)
          : null,
      onNext: (_paginaAtual + 1) * _itensPorPagina < _totalHoras
          ? () => _irParaPagina(_paginaAtual + 1)
          : null,
    );
  }

  Widget _buildTabelaView() {
    final colors = context.tfColors;
    final typography = context.tfTypography;
    final headerStyle = SapTableStyle.headerTextStyle(context);
    final totalPages = (_totalHoras / _itensPorPagina).ceil().clamp(1, 999999);

    final dataTable = SapTableStyle.wrapDataTable(
      context,
      child: DataTable(
        border: SapTableStyle.tableBorder(context),
        headingRowColor: WidgetStateProperty.all(SapTableStyle.headerNavy(context)),
        headingRowHeight: SapTableStyle.headingRowHeight,
        dataRowMinHeight: SapTableStyle.dataRowMinHeight(context),
        dataRowMaxHeight: SapTableStyle.dataRowMaxHeight(context),
        columnSpacing: SapTableStyle.columnSpacing,
        horizontalMargin: SapTableStyle.horizontalMargin,
        dividerThickness: SapTableStyle.dividerThickness,
        columns: [
          DataColumn(label: Text('Ações', style: headerStyle)),
          DataColumn(label: Text('Data Lançamento', style: headerStyle)),
          DataColumn(label: Text('Ordem', style: headerStyle)),
          DataColumn(label: Text('Tipo Ordem', style: headerStyle)),
          DataColumn(label: Text('Operação', style: headerStyle)),
          DataColumn(numeric: true, label: Text('Trab. Real (h)', style: headerStyle)),
          DataColumn(numeric: true, label: Text('Trab. Plan. (h)', style: headerStyle)),
          DataColumn(numeric: true, label: Text('Trab. Rest. (h)', style: headerStyle)),
          DataColumn(label: Text('Tipo Atividade', style: headerStyle)),
          DataColumn(label: Text('Nome Empregado', style: headerStyle)),
          DataColumn(label: Text('Número Pessoa', style: headerStyle)),
          DataColumn(label: Text('Centro Trabalho', style: headerStyle)),
          DataColumn(label: Text('Status Sistema', style: headerStyle)),
          DataColumn(label: Text('Início Real', style: headerStyle)),
          DataColumn(label: Text('Fim Real', style: headerStyle)),
          DataColumn(label: Text('Hora Início', style: headerStyle)),
        ],
        rows: _horas.map((hora) {
          return DataRow(
            color: SapTableStyle.rowColor(context, isSelected: false, isProgramada: false),
            cells: [
              DataCell(
                IconButton(
                  icon: Icon(Icons.visibility, size: 17, color: SapTableStyle.linkColor(context)),
                  onPressed: () => _mostrarDetalhesHora(hora),
                  tooltip: 'Visualizar',
                  visualDensity: VisualDensity.compact,
                ),
              ),
              DataCell(Text(_formatDate(hora.dataLancamento), style: typography.bodySmall.copyWith(color: colors.textPrimary))),
              DataCell(Text(hora.ordem ?? '-', style: typography.bodySmall.copyWith(color: SapTableStyle.linkColor(context), fontWeight: FontWeight.w600))),
              DataCell(Text(hora.tipoOrdem ?? '-', style: typography.bodySmall.copyWith(color: colors.textPrimary))),
              DataCell(Text(hora.operacao ?? '-', style: typography.bodySmall.copyWith(color: colors.textPrimary))),
              DataCell(Text(_formatDouble(hora.trabalhoReal), style: typography.bodySmall.copyWith(color: colors.textPrimary, fontWeight: FontWeight.w600))),
              DataCell(Text(_formatDouble(hora.trabalhoPlanejado), style: typography.bodySmall.copyWith(color: colors.textSecondary))),
              DataCell(Text(_formatDouble(hora.trabalhoRestante), style: typography.bodySmall.copyWith(color: colors.textSecondary))),
              DataCell(Text(hora.tipoAtividadeReal ?? '-', style: typography.bodySmall.copyWith(color: colors.textPrimary))),
              DataCell(Text(hora.nomeEmpregado ?? '-', style: typography.bodySmall.copyWith(color: colors.textPrimary))),
              DataCell(Text(hora.numeroPessoa ?? '-', style: typography.bodySmall.copyWith(color: colors.textSecondary))),
              DataCell(Text(hora.centroTrabalhoReal ?? '-', style: typography.bodySmall.copyWith(color: colors.textPrimary))),
              DataCell(Text(hora.statusSistema ?? '-', style: typography.bodySmall.copyWith(color: colors.textPrimary))),
              DataCell(Text(_formatDate(hora.inicioReal), style: typography.bodySmall.copyWith(color: colors.textPrimary))),
              DataCell(Text(_formatDate(hora.dataFimReal), style: typography.bodySmall.copyWith(color: colors.textPrimary))),
              DataCell(Text(_formatTime(hora.horaInicioReal), style: typography.bodySmall.copyWith(color: colors.textPrimary))),
            ],
          );
        }).toList(),
      ),
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // Barra de contexto unificada com contador e paginação rápida
        KeyedSubtree(
          key: const ValueKey('horas_sap_context_bar'),
          child: SapTableStyle.contextBar(
            context,
            entityLabel: 'apontamentos',
            singularEntityLabel: 'apontamento',
            totalCount: _totalHoras,
            pageCount: _horas.length,
            currentPage: _paginaAtual + 1,
            totalPages: totalPages,
            onPreviousPage: _paginaAtual > 0
                ? () => _irParaPagina(_paginaAtual - 1)
                : null,
            onNextPage: (_paginaAtual + 1) * _itensPorPagina < _totalHoras
                ? () => _irParaPagina(_paginaAtual + 1)
                : null,
            extraLeading: [
              SapRoboSyncBadge(
                tabela: SapRoboTabela.horasSap,
                refreshTrigger: _roboSyncRefreshSeq,
              ),
              const SizedBox(width: 12),
              Icon(
                _searchQuery.isNotEmpty ? Icons.search : Icons.date_range,
                size: 14,
                color: _searchQuery.isNotEmpty
                    ? SapTableStyle.linkColor(context)
                    : colors.warning,
              ),
              const SizedBox(width: 6),
              Text(
                _searchQuery.isNotEmpty
                    ? 'Busca: "$_searchQuery" (todo o histórico)'
                    : 'Últimos 3 meses (use a busca para registros antigos)',
                style: typography.caption.copyWith(
                  color: colors.textSecondary,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ],
          ),
        ),
        Expanded(
          child: Container(
            color: colors.surface,
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: SingleChildScrollView(
                child: dataTable,
              ),
            ),
          ),
        ),
      ],
    );
  }
}

/// Diálogo responsivo de detalhes de um apontamento de horas SAP exclusivo do Tema Claro.
class HoraSAPDetalheClaroDialog extends StatelessWidget {
  final HoraSAP hora;
  final VoidCallback onFechar;
  final VoidCallback onUsarNaConfirmacao;

  const HoraSAPDetalheClaroDialog({
    super.key,
    required this.hora,
    required this.onFechar,
    required this.onUsarNaConfirmacao,
  });

  @override
  Widget build(BuildContext context) {
    final colors = context.tfColors;
    final typography = context.tfTypography;
    final spacing = context.tfSpacing;
    final radius = context.tfRadius;

    final media = MediaQuery.of(context);
    final screenWidth = media.size.width;
    final screenHeight = media.size.height;
    final textScale = media.textScaler.scale(1.0);
    final isCompact = screenWidth < TFBreakpoints.sm;
    final isNarrowLayout = isCompact || textScale >= 1.3;

    final horizontalInset = isCompact ? spacing.md : spacing.xxl;
    final verticalInset = isCompact ? spacing.md : spacing.xxl;
    final double availableWidth = screenWidth - (horizontalInset * 2);
    final double dialogWidth = availableWidth < 280.0
        ? (availableWidth > 0 ? availableWidth : 280.0)
        : (availableWidth > 640.0 ? 640.0 : availableWidth);
    final double availableHeight = screenHeight - (verticalInset * 2);
    final double ninetyPercentHeight = screenHeight * 0.90;
    final double dialogMaxHeight = availableHeight < ninetyPercentHeight
        ? availableHeight
        : ninetyPercentHeight;

    final cronologiaRows = <(String, String)>[
      if (_hasHoraInfoValue(_formatHoraDate(hora.dataLancamento)))
        ('Data Lançamento', _formatHoraDate(hora.dataLancamento)),
      if (_hasHoraInfoValue(_formatHoraDate(hora.inicioReal)))
        ('Início Real', _formatHoraDate(hora.inicioReal)),
      if (_hasHoraInfoValue(_formatHoraDate(hora.dataFimReal)))
        ('Data Fim Real', _formatHoraDate(hora.dataFimReal)),
      if (_hasHoraInfoValue(_formatHoraTime(hora.horaInicioReal)))
        ('Hora Início Real', _formatHoraTime(hora.horaInicioReal)),
    ];

    final ordemRows = <(String, String)>[
      if (_hasHoraInfoValue(hora.tipoOrdem)) ('Tipo Ordem', hora.tipoOrdem!),
      if (_hasHoraInfoValue(hora.ordem)) ('Ordem', hora.ordem!),
      if (_hasHoraInfoValue(hora.operacao)) ('Operação', hora.operacao!),
    ];

    final trabalhoMetrics = <(String, String, bool)>[
      if (_hasHoraInfoValue(_formatHoraDouble(hora.trabalhoReal)))
        ('Trabalho Real', _formatHoraDouble(hora.trabalhoReal), true),
      if (_hasHoraInfoValue(_formatHoraDouble(hora.trabalhoPlanejado)))
        ('Trabalho Planejado', _formatHoraDouble(hora.trabalhoPlanejado), false),
      if (_hasHoraInfoValue(_formatHoraDouble(hora.trabalhoRestante)))
        ('Trabalho Restante', _formatHoraDouble(hora.trabalhoRestante), false),
    ];

    final execucaoRows = <(String, String, bool)>[
      if (_hasHoraInfoValue(hora.tipoAtividadeReal))
        ('Tipo Atividade Real', hora.tipoAtividadeReal!, false),
      if (_hasHoraInfoValue(hora.numeroPessoa))
        ('Número Pessoa', hora.numeroPessoa!, false),
      if (_hasHoraInfoValue(hora.nomeEmpregado))
        ('Nome Empregado', hora.nomeEmpregado!, false),
      if (_hasHoraInfoValue(hora.statusSistema))
        ('Status Sistema', hora.statusSistema!, true),
    ];

    final confirmacaoRows = <(String, String, bool)>[
      if (_hasHoraInfoValue(hora.confirmacao))
        ('Confirmação', hora.confirmacao!, false),
      if (_hasHoraInfoValue(hora.std)) ('STD', hora.std!, false),
      if (_hasHoraInfoValue(hora.finalizado))
        ('Finalizado', hora.finalizado!, true),
      if (_hasHoraInfoValue(hora.campoS)) ('Campo S', hora.campoS!, false),
      if (_hasHoraInfoValue(hora.centroTrabalhoReal))
        ('Centro Trabalho Real', hora.centroTrabalhoReal!, false),
    ];

    final hasTextoConfirmacao = _hasHoraInfoValue(hora.textoConfirmacao);
    final sections = <Widget>[
      if (cronologiaRows.isNotEmpty)
        _buildSectionCard(
          context,
          title: 'Cronologia',
          icon: Icons.event_note_outlined,
          children: _buildDividedRows(
            context,
            cronologiaRows
                .map(
                  (item) => _buildInfoRow(
                    context,
                    label: item.$1,
                    value: item.$2,
                    isNarrowLayout: isNarrowLayout,
                  ),
                )
                .toList(),
          ),
        ),
      if (ordemRows.isNotEmpty || trabalhoMetrics.isNotEmpty)
        _buildSectionCard(
          context,
          title: 'Ordem e Trabalho',
          icon: Icons.assignment_outlined,
          children: [
            if (ordemRows.isNotEmpty)
              ..._buildDividedRows(
                context,
                ordemRows
                    .map(
                      (item) => _buildInfoRow(
                        context,
                        label: item.$1,
                        value: item.$2,
                        isNarrowLayout: isNarrowLayout,
                      ),
                    )
                    .toList(),
              ),
            if (ordemRows.isNotEmpty && trabalhoMetrics.isNotEmpty)
              SizedBox(height: spacing.md),
            if (trabalhoMetrics.isNotEmpty)
              _buildTrabalhoStrip(
                context,
                metrics: trabalhoMetrics,
                isNarrowLayout: isNarrowLayout,
              ),
          ],
        ),
      if (execucaoRows.isNotEmpty)
        _buildSectionCard(
          context,
          title: 'Execução e Status',
          icon: Icons.badge_outlined,
          children: _buildDividedRows(
            context,
            execucaoRows
                .map(
                  (item) => _buildInfoRow(
                    context,
                    label: item.$1,
                    value: item.$2,
                    isNarrowLayout: isNarrowLayout,
                    asStatusPill: item.$3,
                  ),
                )
                .toList(),
          ),
        ),
      if (hasTextoConfirmacao || confirmacaoRows.isNotEmpty)
        _buildSectionCard(
          context,
          title: 'Confirmação e Encerramento',
          icon: Icons.fact_check_outlined,
          children: [
            if (hasTextoConfirmacao)
              _buildTextoConfirmacaoBlock(
                context,
                value: hora.textoConfirmacao!,
              ),
            if (hasTextoConfirmacao && confirmacaoRows.isNotEmpty)
              Padding(
                padding: EdgeInsets.symmetric(vertical: spacing.sm),
                child: Divider(
                  height: 1,
                  thickness: 1,
                  color: colors.borderSubtle,
                ),
              ),
            if (confirmacaoRows.isNotEmpty)
              ..._buildDividedRows(
                context,
                confirmacaoRows
                    .map(
                      (item) => _buildInfoRow(
                        context,
                        label: item.$1,
                        value: item.$2,
                        isNarrowLayout: isNarrowLayout,
                        asStatusPill: item.$3,
                      ),
                    )
                    .toList(),
              ),
          ],
        ),
    ];

    return Dialog(
      key: const ValueKey('horas_sap_detalhe_claro_dialog'),
      backgroundColor: colors.surface,
      surfaceTintColor: Colors.transparent,
      insetPadding: EdgeInsets.symmetric(
        horizontal: horizontalInset,
        vertical: verticalInset,
      ),
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(
        borderRadius: radius.borderLg,
        side: BorderSide(color: colors.borderDefault),
      ),
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxWidth: dialogWidth,
          maxHeight: dialogMaxHeight,
        ),
        child: SizedBox(
          width: dialogWidth,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Container(
                color: colors.background,
                padding: EdgeInsets.fromLTRB(
                  isCompact ? spacing.md : spacing.xxl,
                  isCompact ? spacing.md : spacing.lg,
                  isCompact ? spacing.sm : spacing.md,
                  isCompact ? spacing.sm : spacing.md,
                ),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Container(
                      padding: EdgeInsets.all(spacing.sm),
                      decoration: BoxDecoration(
                        color: colors.infoBackground,
                        borderRadius: radius.borderSm,
                        border: Border.all(color: colors.borderSubtle),
                      ),
                      child: Icon(
                        Icons.access_time_filled,
                        color: colors.primary,
                        size: isCompact ? 18 : 20,
                      ),
                    ),
                    SizedBox(width: spacing.md),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            'Detalhes da Hora: ${hora.ordem ?? 'N/A'}',
                            style: (isCompact
                                    ? typography.cardTitle
                                    : typography.sectionTitle)
                                .copyWith(
                              color: colors.textPrimary,
                              fontWeight: FontWeight.w700,
                            ),
                            softWrap: true,
                          ),
                          SizedBox(height: spacing.xxs),
                          Text(
                            'Conferência do apontamento SAP',
                            style: typography.caption.copyWith(
                              color: colors.textSecondary,
                            ),
                          ),
                        ],
                      ),
                    ),
                    IconButton(
                      icon: Icon(
                        Icons.close,
                        size: 18,
                        color: colors.textSecondary,
                      ),
                      tooltip: 'Fechar detalhes',
                      visualDensity: VisualDensity.compact,
                      onPressed: onFechar,
                    ),
                  ],
                ),
              ),
              Divider(height: 1, thickness: 1, color: colors.borderSubtle),
              Flexible(
                child: SingleChildScrollView(
                  key: const ValueKey('horas_sap_detalhe_claro_scroll'),
                  padding: EdgeInsets.all(isCompact ? spacing.md : spacing.xl),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      for (int i = 0; i < sections.length; i++) ...[
                        sections[i],
                        if (i < sections.length - 1)
                          SizedBox(height: spacing.md),
                      ],
                    ],
                  ),
                ),
              ),
              Divider(height: 1, thickness: 1, color: colors.borderSubtle),
              Container(
                color: colors.background,
                padding: EdgeInsets.symmetric(
                  horizontal: isCompact ? spacing.md : spacing.xxl,
                  vertical: isCompact ? spacing.sm : spacing.md,
                ),
                child: isNarrowLayout
                    ? Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          TFButton(
                            label: 'Usar na Confirmação',
                            variant: TFButtonVariant.primary,
                            leadingIcon: Icons.check,
                            fullWidth: true,
                            onPressed: onUsarNaConfirmacao,
                          ),
                          SizedBox(height: spacing.sm),
                          TFButton(
                            label: 'Fechar',
                            variant: TFButtonVariant.secondary,
                            fullWidth: true,
                            onPressed: onFechar,
                          ),
                        ],
                      )
                    : Row(
                        mainAxisAlignment: MainAxisAlignment.end,
                        children: [
                          TFButton(
                            label: 'Fechar',
                            variant: TFButtonVariant.secondary,
                            onPressed: onFechar,
                          ),
                          SizedBox(width: spacing.md),
                          TFButton(
                            label: 'Usar na Confirmação',
                            variant: TFButtonVariant.primary,
                            leadingIcon: Icons.check,
                            onPressed: onUsarNaConfirmacao,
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

  Widget _buildSectionCard(
    BuildContext context, {
    required String title,
    required IconData icon,
    required List<Widget> children,
  }) {
    final colors = context.tfColors;
    final typography = context.tfTypography;
    final spacing = context.tfSpacing;
    final radius = context.tfRadius;

    return Container(
      padding: EdgeInsets.all(spacing.md),
      decoration: BoxDecoration(
        color: colors.background,
        borderRadius: radius.borderMd,
        border: Border.all(color: colors.borderSubtle),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Icon(icon, size: 16, color: colors.primary),
              SizedBox(width: spacing.sm),
              Expanded(
                child: Text(
                  title,
                  style: typography.labelMedium.copyWith(
                    color: colors.textPrimary,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ),
          SizedBox(height: spacing.sm),
          Divider(height: 1, thickness: 1, color: colors.borderSubtle),
          SizedBox(height: spacing.xs),
          ...children,
        ],
      ),
    );
  }

  List<Widget> _buildDividedRows(
    BuildContext context,
    List<Widget> rows,
  ) {
    final colors = context.tfColors;
    final divided = <Widget>[];
    for (int i = 0; i < rows.length; i++) {
      divided.add(rows[i]);
      if (i < rows.length - 1) {
        divided.add(
          Divider(
            height: 1,
            thickness: 1,
            color: colors.borderSubtle,
          ),
        );
      }
    }
    return divided;
  }

  Widget _buildInfoRow(
    BuildContext context, {
    required String label,
    required String value,
    required bool isNarrowLayout,
    bool asStatusPill = false,
  }) {
    final colors = context.tfColors;
    final typography = context.tfTypography;
    final spacing = context.tfSpacing;

    final Widget valueWidget = asStatusPill
        ? Align(
            alignment: Alignment.centerLeft,
            child: _buildStatusPill(context, value),
          )
        : Text(
            value,
            style: typography.bodyMedium.copyWith(
              color: colors.textPrimary,
              height: 1.35,
            ),
            softWrap: true,
          );

    if (isNarrowLayout) {
      return Padding(
        padding: EdgeInsets.symmetric(vertical: spacing.sm),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              '$label:',
              style: typography.labelMedium.copyWith(
                color: colors.textSecondary,
                fontWeight: FontWeight.w600,
              ),
            ),
            SizedBox(height: spacing.xs),
            valueWidget,
          ],
        ),
      );
    }

    return Padding(
      padding: EdgeInsets.symmetric(vertical: spacing.sm),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 176,
            child: Text(
              '$label:',
              style: typography.bodyMedium.copyWith(
                fontWeight: FontWeight.w600,
                color: colors.textSecondary,
              ),
            ),
          ),
          SizedBox(width: spacing.md),
          Expanded(child: valueWidget),
        ],
      ),
    );
  }

  Widget _buildTrabalhoStrip(
    BuildContext context, {
    required List<(String, String, bool)> metrics,
    required bool isNarrowLayout,
  }) {
    final colors = context.tfColors;
    final typography = context.tfTypography;
    final spacing = context.tfSpacing;
    final radius = context.tfRadius;

    Widget buildTile((String, String, bool) metric) {
      final (label, value, isHighlight) = metric;
      return Container(
        padding: EdgeInsets.symmetric(
          horizontal: spacing.md,
          vertical: spacing.sm,
        ),
        decoration: BoxDecoration(
          color: colors.surface,
          borderRadius: radius.borderSm,
          border: Border.all(
            color: isHighlight
                ? colors.primary.withValues(alpha: 0.35)
                : colors.borderSubtle,
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              '$label:',
              style: typography.caption.copyWith(
                color: colors.textSecondary,
                fontWeight: FontWeight.w600,
              ),
              softWrap: true,
            ),
            SizedBox(height: spacing.xs),
            Text(
              value,
              style: typography.cardTitle.copyWith(
                color: isHighlight ? colors.primary : colors.textPrimary,
                fontWeight: FontWeight.w700,
              ),
              softWrap: true,
            ),
          ],
        ),
      );
    }

    if (isNarrowLayout) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          for (int i = 0; i < metrics.length; i++) ...[
            buildTile(metrics[i]),
            if (i < metrics.length - 1) SizedBox(height: spacing.sm),
          ],
        ],
      );
    }

    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (int i = 0; i < metrics.length; i++) ...[
          Expanded(child: buildTile(metrics[i])),
          if (i < metrics.length - 1) SizedBox(width: spacing.sm),
        ],
      ],
    );
  }

  Widget _buildTextoConfirmacaoBlock(
    BuildContext context, {
    required String value,
  }) {
    final colors = context.tfColors;
    final typography = context.tfTypography;
    final spacing = context.tfSpacing;
    final radius = context.tfRadius;

    return Padding(
      padding: EdgeInsets.only(top: spacing.sm, bottom: spacing.xs),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            'Texto Confirmação:',
            style: typography.labelMedium.copyWith(
              color: colors.textSecondary,
              fontWeight: FontWeight.w600,
            ),
          ),
          SizedBox(height: spacing.xs),
          Container(
            padding: EdgeInsets.all(spacing.md),
            decoration: BoxDecoration(
              color: colors.surface,
              borderRadius: radius.borderSm,
              border: Border.all(color: colors.borderSubtle),
            ),
            child: Text(
              value,
              style: typography.bodyMedium.copyWith(
                color: colors.textPrimary,
                height: 1.45,
              ),
              softWrap: true,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildStatusPill(BuildContext context, String value) {
    final colors = context.tfColors;
    final typography = context.tfTypography;
    final spacing = context.tfSpacing;
    final radius = context.tfRadius;

    final upper = value.trim().toUpperCase();
    final (Color bg, Color accent, IconData icon) =
        (upper.contains('ERRO') ||
                upper.contains('CANC') ||
                upper.contains('BLOQ') ||
                upper.contains('REJEIT'))
            ? (colors.dangerBackground, colors.danger, Icons.error_outline)
            : (upper.contains('PEND') ||
                    upper.contains('PARC') ||
                    upper.contains('ABER') ||
                    upper.contains('AGUARD'))
                ? (colors.warningBackground, colors.warning, Icons.schedule)
                : (upper.contains('CNF') ||
                        upper.contains('CONF') ||
                        upper.contains('ENCE') ||
                        upper.contains('FIN') ||
                        upper.contains('LIB') ||
                        upper == 'X' ||
                        upper == 'S' ||
                        upper == 'SIM')
                    ? (
                        colors.successBackground,
                        colors.success,
                        Icons.check_circle_outline,
                      )
                    : (colors.infoBackground, colors.info, Icons.info_outline);

    return Container(
      padding: EdgeInsets.symmetric(
        horizontal: spacing.sm,
        vertical: spacing.xs,
      ),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: radius.borderXs,
        border: Border.all(color: accent.withValues(alpha: 0.35)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.only(top: 1),
            child: Icon(icon, size: 14, color: accent),
          ),
          SizedBox(width: spacing.xs),
          Flexible(
            child: Text(
              value,
              style: typography.labelSmall.copyWith(
                color: colors.textPrimary,
                fontWeight: FontWeight.w600,
                height: 1.3,
              ),
              softWrap: true,
            ),
          ),
        ],
      ),
    );
  }
}
