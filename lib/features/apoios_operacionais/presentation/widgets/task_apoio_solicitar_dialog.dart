import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../../../../design_system/taskflow_design_system.dart';
import '../../../../services/theme_service.dart';
import '../../domain/enums/task_apoio_enums.dart';
import '../../domain/models/task_apoio_periodo.dart';
import '../../domain/models/task_apoio_requisito_recurso.dart';
import '../../domain/models/task_apoio_solicitacao.dart';
import '../../domain/models/task_apoio_tipo.dart';
import '../../domain/validators/task_apoio_validator.dart';
import '../utils/task_apoio_formatters.dart';

/// Item organizacional genérico para o seletor hierárquico Regional -> Divisão -> Segmento.
class TaskApoioUnidadeOpcao {
  final String id;
  final String nome;
  final String? parentId;
  final List<String> parentIds;

  const TaskApoioUnidadeOpcao({
    required this.id,
    required this.nome,
    this.parentId,
    this.parentIds = const [],
  });
}

/// Diálogo simplificado de solicitação de apoio operacional (Itens 9, 10 e 11).
/// Exibe 7 campos essenciais pré-preenchidos + seção recolhível "Opções adicionais".
class TaskApoioSolicitarDialog extends StatefulWidget {
  final String? taskSolicitanteId;
  final String taskSolicitanteTitulo;
  final String? taskSolicitanteOrdem;
  final String regionalSolicitanteId;
  final String divisaoSolicitanteId;
  final String? segmentoSolicitanteId;
  final String usuarioSolicitanteId;
  final DateTime dataInicioSugerida;
  final DateTime dataFimSugerida;
  final String? localSugerido;
  final List<TaskApoioTipo> tiposApoio;
  final List<TaskApoioUnidadeOpcao> regionais;
  final List<TaskApoioUnidadeOpcao> divisoes;
  final List<TaskApoioUnidadeOpcao> segmentos;
  final Future<List<TaskApoioUnidadeOpcao>> Function(String divisaoId)?
      onCarregarSegmentosPorDivisao;
  final TaskApoioSolicitacao? solicitacaoParaEditar;
  final bool isRascunhoPreSalvamento;

  const TaskApoioSolicitarDialog({
    super.key,
    this.taskSolicitanteId,
    required this.taskSolicitanteTitulo,
    this.taskSolicitanteOrdem,
    required this.regionalSolicitanteId,
    required this.divisaoSolicitanteId,
    this.segmentoSolicitanteId,
    required this.usuarioSolicitanteId,
    required this.dataInicioSugerida,
    required this.dataFimSugerida,
    this.localSugerido,
    required this.tiposApoio,
    required this.regionais,
    required this.divisoes,
    this.segmentos = const [],
    this.onCarregarSegmentosPorDivisao,
    this.solicitacaoParaEditar,
    this.isRascunhoPreSalvamento = false,
  });

  @override
  State<TaskApoioSolicitarDialog> createState() =>
      _TaskApoioSolicitarDialogState();
}

class _TaskApoioSolicitarDialogState extends State<TaskApoioSolicitarDialog> {
  final _formKey = GlobalKey<FormState>();
  final _scrollController = ScrollController();
  final _descricaoFieldKey = GlobalKey();
  final _fmt = DateFormat('dd/MM/yyyy HH:mm');

  late String? _regionalDestinoId;
  late String? _divisaoDestinoId;
  String? _segmentoDestinoId;
  late String? _tipoApoioId;
  late TaskApoioCriticidade _criticidade;
  late TaskApoioPrioridade _prioridade;
  late DateTime _dataInicio;
  late DateTime _dataFim;
  DateTime? _prazoResposta;

  late final TextEditingController _descricaoCtrl;
  late final TextEditingController _localCtrl;
  late final TextEditingController _observacoesCtrl;
  late final TextEditingController _tipoVeiculoCtrl;
  late final TextEditingController _capacidadeCtrl;
  late final TextEditingController _qtdVeiculosCtrl;

  bool _exigeOperador = false;
  bool _mostrarOpcoesAdicionais = false;
  final List<TaskApoioPeriodo> _periodosDescontinuos = [];
  String? _erroValidacao;
  bool _tentouConfirmar = false;
  List<TaskApoioUnidadeOpcao> _segmentosDinamicos = const [];
  bool _carregandoSegmentos = false;

  @override
  void initState() {
    super.initState();
    final edit = widget.solicitacaoParaEditar;
    _regionalDestinoId = edit?.regionalDestinoId ??
        (widget.regionais.any((r) => r.id == widget.regionalSolicitanteId)
            ? widget.regionalSolicitanteId
            : (widget.regionais.isNotEmpty ? widget.regionais.first.id : null));

    final divsDisponiveis = _divisoesFiltradas(_regionalDestinoId);
    _divisaoDestinoId = edit?.divisaoDestinoId ??
        (divsDisponiveis.isNotEmpty ? divsDisponiveis.first.id : null);
    _segmentoDestinoId = edit?.segmentoDestinoId;

    _tipoApoioId = edit?.tipoApoioId ??
        (widget.tiposApoio.isNotEmpty ? widget.tiposApoio.first.id : null);
    _criticidade = edit?.criticidade ?? TaskApoioCriticidade.essencial;
    _prioridade = edit?.prioridade ?? TaskApoioPrioridade.media;
    _dataInicio = edit?.dataInicioSolicitada ?? widget.dataInicioSugerida;
    _dataFim = edit?.dataFimSolicitada ?? widget.dataFimSugerida;
    _prazoResposta = edit?.prazoResposta;

    _descricaoCtrl = TextEditingController(text: edit?.descricao ?? '');
    _localCtrl = TextEditingController(
      text: TaskApoioFormatters.formatarLocaisAtendimento(
        edit?.locaisAtendimento ?? widget.localSugerido,
      ),
    );
    _observacoesCtrl = TextEditingController(text: edit?.observacoes ?? '');
    _tipoVeiculoCtrl = TextEditingController(
      text: edit?.requisitosRecursos?.tipoVeiculo ?? '',
    );
    _capacidadeCtrl = TextEditingController(
      text: edit?.requisitosRecursos?.capacidadeMinima ?? '',
    );
    _qtdVeiculosCtrl = TextEditingController(
      text: edit?.requisitosRecursos?.quantidadeVeiculos?.toString() ?? '',
    );
    _exigeOperador = edit?.requisitosRecursos?.exigeOperador ?? false;
    if (edit != null) {
      _periodosDescontinuos.addAll(
        edit.periodos
            .where((p) => p.origemPeriodo == TaskApoioOrigemPeriodo.solicitacao),
      );
    }
    _carregarSegmentosParaDivisao(_divisaoDestinoId);
  }

  Future<void> _carregarSegmentosParaDivisao(String? divisaoId) async {
    final loader = widget.onCarregarSegmentosPorDivisao;
    if (loader == null || divisaoId == null || divisaoId.isEmpty) return;
    setState(() => _carregandoSegmentos = true);
    try {
      final carregados = await loader(divisaoId);
      if (!mounted || _divisaoDestinoId != divisaoId) return;
      setState(() {
        _segmentosDinamicos = carregados;
        if (_segmentoDestinoId != null &&
            !carregados.any((s) => s.id == _segmentoDestinoId)) {
          _segmentoDestinoId = null;
        }
      });
    } catch (_) {
    } finally {
      if (mounted) setState(() => _carregandoSegmentos = false);
    }
  }

  @override
  void dispose() {
    _scrollController.dispose();
    _descricaoCtrl.dispose();
    _localCtrl.dispose();
    _observacoesCtrl.dispose();
    _tipoVeiculoCtrl.dispose();
    _capacidadeCtrl.dispose();
    _qtdVeiculosCtrl.dispose();
    super.dispose();
  }

  List<TaskApoioUnidadeOpcao> _divisoesFiltradas(String? regionalId) {
    if (regionalId == null) return const [];
    final filhas = widget.divisoes.where((d) {
      if (d.parentIds.isNotEmpty) return d.parentIds.contains(regionalId);
      return d.parentId == null || d.parentId == regionalId;
    }).toList();
    return filhas;
  }

  List<TaskApoioUnidadeOpcao> _segmentosFiltrados(String? divisaoId) {
    if (divisaoId == null) return const [];
    if (widget.onCarregarSegmentosPorDivisao != null) {
      return _segmentosDinamicos;
    }
    return widget.segmentos
        .where((s) => s.parentId == null || s.parentId == divisaoId)
        .toList();
  }

  Future<void> _selecionarDataHora(bool isInicio) async {
    final base = isInicio ? _dataInicio : _dataFim;
    final pickedDate = await showDatePicker(
      context: context,
      initialDate: base,
      firstDate: DateTime(2024),
      lastDate: DateTime(2032),
    );
    if (pickedDate == null || !mounted) return;
    final pickedTime = await showTimePicker(
      context: context,
      initialTime: TimeOfDay.fromDateTime(base),
    );
    if (!mounted) return;
    final hora = pickedTime?.hour ?? base.hour;
    final min = pickedTime?.minute ?? base.minute;
    final novo = DateTime(
      pickedDate.year,
      pickedDate.month,
      pickedDate.day,
      hora,
      min,
    );
    setState(() {
      if (isInicio) {
        _dataInicio = novo;
      } else {
        _dataFim = novo;
      }
      if (_erroValidacao != null && !_dataFim.isBefore(_dataInicio)) {
        _erroValidacao = null;
      }
    });
  }

  bool _isLightTheme(BuildContext context) {
    return ThemeService.getCurrentTheme() == AppTheme.light &&
        Theme.of(context).brightness == Brightness.light;
  }

  void _rolarParaTopo() {
    if (_scrollController.hasClients && _scrollController.offset > 0) {
      _scrollController.jumpTo(0);
    }
  }

  void _rolarParaPrimeiroErroFormulario() {
    final faltaUnidadeOuTipo =
        (_regionalDestinoId == null || _regionalDestinoId!.isEmpty) ||
            (_divisaoDestinoId == null || _divisaoDestinoId!.isEmpty) ||
            (_segmentoDestinoId == null || _segmentoDestinoId!.isEmpty) ||
            (_tipoApoioId == null || _tipoApoioId!.isEmpty);
    if (faltaUnidadeOuTipo) {
      _rolarParaTopo();
      return;
    }
    final descContext = _descricaoFieldKey.currentContext;
    if (_descricaoCtrl.text.trim().isEmpty && descContext != null) {
      Scrollable.ensureVisible(
        descContext,
        alignment: 0.2,
      );
    }
  }

  void _confirmar() {
    final isLightTheme = _isLightTheme(context);
    if (isLightTheme && !_tentouConfirmar) {
      setState(() => _tentouConfirmar = true);
    }
    if (_erroValidacao != null) {
      setState(() => _erroValidacao = null);
    }
    if (!(_formKey.currentState?.validate() ?? false)) {
      if (isLightTheme) {
        _rolarParaPrimeiroErroFormulario();
      }
      return;
    }
    if (_segmentoDestinoId == null || _segmentoDestinoId!.trim().isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('O segmento de destino é obrigatório.'),
          backgroundColor: Colors.red,
        ),
      );
      return;
    }

    final qtdV = int.tryParse(_qtdVeiculosCtrl.text.trim());
    final reqRecurso = (_tipoVeiculoCtrl.text.trim().isNotEmpty ||
            _capacidadeCtrl.text.trim().isNotEmpty ||
            (qtdV != null && qtdV > 0) ||
            _exigeOperador)
        ? TaskApoioRequisitoRecurso(
            tipoVeiculo: _tipoVeiculoCtrl.text.trim().isEmpty
                ? null
                : _tipoVeiculoCtrl.text.trim(),
            capacidadeMinima: _capacidadeCtrl.text.trim().isEmpty
                ? null
                : _capacidadeCtrl.text.trim(),
            quantidadeVeiculos: qtdV,
            exigeVeiculo:
                _tipoVeiculoCtrl.text.trim().isNotEmpty || (qtdV ?? 0) > 0,
            exigeOperador: _exigeOperador,
            localAtendimento: _localCtrl.text.trim().isEmpty
                ? null
                : _localCtrl.text.trim(),
            especificacaoEstruturada: true,
          )
        : null;

    final edit = widget.solicitacaoParaEditar;
    final id = edit?.id ?? 'sol-${DateTime.now().microsecondsSinceEpoch}';
    final sol = TaskApoioSolicitacao(
      id: id,
      idempotencyKey: edit?.idempotencyKey ?? 'idem-$id',
      taskSolicitanteId: widget.taskSolicitanteId,
      taskSolicitanteTituloSnapshot: widget.taskSolicitanteTitulo,
      taskSolicitanteOrdemSnapshot: widget.taskSolicitanteOrdem,
      regionalSolicitanteId: widget.regionalSolicitanteId,
      divisaoSolicitanteId: widget.divisaoSolicitanteId,
      segmentoSolicitanteId: widget.segmentoSolicitanteId,
      regionalDestinoId: _regionalDestinoId ?? '',
      divisaoDestinoId: _divisaoDestinoId ?? '',
      segmentoDestinoId: _segmentoDestinoId,
      tipoApoioId: _tipoApoioId ?? '',
      criticidade: _criticidade,
      prioridade: _prioridade,
      descricao: _descricaoCtrl.text.trim(),
      locaisAtendimento:
          _localCtrl.text.trim().isEmpty ? null : _localCtrl.text.trim(),
      dataInicioSolicitada: _dataInicio.toUtc(),
      dataFimSolicitada: _dataFim.toUtc(),
      prazoResposta: _prazoResposta?.toUtc(),
      observacoes: _observacoesCtrl.text.trim().isEmpty
          ? null
          : _observacoesCtrl.text.trim(),
      solicitanteUsuarioId: widget.usuarioSolicitanteId,
      versao: edit?.versao ?? 1,
      status: edit?.status ?? TaskApoioStatus.pendente,
      periodos: _periodosDescontinuos,
      requisitosRecursos: reqRecurso,
      syncStatus: widget.isRascunhoPreSalvamento
          ? TaskApoioSyncStatus.pendenteSync
          : (edit?.syncStatus ?? TaskApoioSyncStatus.confirmadoServidor),
    );

    final erros = TaskApoioValidator.validarSolicitacao(sol);
    if (erros.isNotEmpty) {
      setState(() => _erroValidacao = erros.first);
      if (isLightTheme) {
        _rolarParaTopo();
      }
      return;
    }

    Navigator.of(context).pop(sol);
  }

  InputDecoration _buildInputDecoration(
    TFSemanticColors colors,
    TFTypography typo,
    TFSpacing spacing,
    bool isCompactLight, {
    required String labelText,
    String? hintText,
  }) {
    if (!isCompactLight) {
      return InputDecoration(
        labelText: labelText,
        hintText: hintText,
        border: const OutlineInputBorder(),
      );
    }

    return InputDecoration(
      labelText: labelText,
      hintText: hintText,
      hintMaxLines: 3,
      errorMaxLines: 3,
      helperMaxLines: 2,
      filled: true,
      fillColor: colors.surface,
      labelStyle: typo.bodyMedium.copyWith(color: colors.textSecondary),
      floatingLabelStyle: typo.bodyMedium.copyWith(
        color: colors.primary,
        fontWeight: FontWeight.w600,
      ),
      hintStyle: typo.bodyMedium.copyWith(color: colors.textSecondary),
      errorStyle: typo.bodySmall.copyWith(
        color: colors.danger,
        fontWeight: FontWeight.w500,
      ),
      contentPadding: EdgeInsets.symmetric(
        horizontal: spacing.md,
        vertical: spacing.md,
      ),
      border: OutlineInputBorder(
        borderRadius: TFRadius.borderRadiusSm,
        borderSide: BorderSide(color: colors.borderDefault),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: TFRadius.borderRadiusSm,
        borderSide: BorderSide(color: colors.borderDefault),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: TFRadius.borderRadiusSm,
        borderSide: BorderSide(color: colors.borderFocus, width: 2),
      ),
      errorBorder: OutlineInputBorder(
        borderRadius: TFRadius.borderRadiusSm,
        borderSide: BorderSide(color: colors.danger),
      ),
      focusedErrorBorder: OutlineInputBorder(
        borderRadius: TFRadius.borderRadiusSm,
        borderSide: BorderSide(color: colors.danger, width: 2),
      ),
    );
  }

  List<Widget> _buildSelectedDropdownLabels(
    List<String> labels,
    TFSemanticColors colors,
    TFTypography typo,
  ) {
    final textStyle = typo.bodyMedium.copyWith(color: colors.textPrimary);
    return labels
        .map(
          (label) => Align(
            alignment: Alignment.centerLeft,
            child: Text(
              label,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              softWrap: true,
              style: textStyle,
            ),
          ),
        )
        .toList();
  }

  Widget _buildHeader(
    TFSemanticColors colors,
    TFTypography typo,
    TFSpacing spacing,
    bool isCompactLight,
  ) {
    return Row(
      crossAxisAlignment:
          isCompactLight ? CrossAxisAlignment.start : CrossAxisAlignment.center,
      children: [
        Padding(
          padding: EdgeInsets.only(top: isCompactLight ? 2 : 0),
          child: Icon(Icons.handshake_outlined, color: colors.primary),
        ),
        SizedBox(width: isCompactLight ? spacing.sm : 8),
        Expanded(
          child: Text(
            widget.solicitacaoParaEditar != null
                ? 'Editar Solicitação de Apoio'
                : 'Solicitar Apoio Operacional',
            style: isCompactLight
                ? typo.sectionTitle.copyWith(color: colors.textPrimary)
                : typo.sectionTitle,
          ),
        ),
      ],
    );
  }

  Widget _buildPeriodoSection(
    TFSemanticColors colors,
    TFTypography typo,
    TFSpacing spacing,
    bool isCompactLight,
  ) {
    final inicioTexto = 'Início: ${_fmt.format(_dataInicio.toLocal())}';
    final fimTexto = 'Fim: ${_fmt.format(_dataFim.toLocal())}';

    if (!isCompactLight) {
      return Wrap(
        spacing: 8,
        runSpacing: 8,
        children: [
          OutlinedButton(
            onPressed: () => _selecionarDataHora(true),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(Icons.calendar_today, size: 16),
                const SizedBox(width: 6),
                Flexible(
                  child: Text(
                    inicioTexto,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ],
            ),
          ),
          OutlinedButton(
            onPressed: () => _selecionarDataHora(false),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(Icons.event, size: 16),
                const SizedBox(width: 6),
                Flexible(
                  child: Text(
                    fimTexto,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ],
            ),
          ),
        ],
      );
    }

    final hasDateOrderError =
        _erroValidacao != null && _dataFim.isBefore(_dataInicio);
    final borderColor =
        hasDateOrderError ? colors.danger : colors.borderDefault;

    Widget buildDateButton({
      required IconData icon,
      required String label,
      required VoidCallback onPressed,
    }) {
      return OutlinedButton(
        onPressed: onPressed,
        style: OutlinedButton.styleFrom(
          foregroundColor: colors.textPrimary,
          backgroundColor: colors.surface,
          side: BorderSide(color: borderColor),
          shape: RoundedRectangleBorder(
            borderRadius: TFRadius.borderRadiusSm,
          ),
          alignment: Alignment.centerLeft,
          minimumSize: const Size(double.infinity, 48),
          padding: EdgeInsets.symmetric(
            horizontal: spacing.md,
            vertical: spacing.sm,
          ),
        ),
        child: Row(
          children: [
            Icon(
              icon,
              size: 18,
              color: hasDateOrderError ? colors.danger : colors.primary,
            ),
            SizedBox(width: spacing.sm),
            Expanded(
              child: Text(
                label,
                softWrap: true,
                style: typo.bodyMedium.copyWith(
                  color: colors.textPrimary,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ),
          ],
        ),
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        buildDateButton(
          icon: Icons.calendar_today,
          label: inicioTexto,
          onPressed: () => _selecionarDataHora(true),
        ),
        SizedBox(height: spacing.sm),
        buildDateButton(
          icon: Icons.event,
          label: fimTexto,
          onPressed: () => _selecionarDataHora(false),
        ),
      ],
    );
  }

  Widget _buildCriticidadeSection(
    TFSemanticColors colors,
    TFTypography typo,
    TFSpacing spacing,
    bool isCompactLight,
  ) {
    if (!isCompactLight) {
      return Wrap(
        spacing: 8,
        runSpacing: 8,
        children: [
          ChoiceChip(
            label: const Text('Essencial'),
            avatar: const Icon(Icons.priority_high_rounded, size: 16),
            selected: _criticidade == TaskApoioCriticidade.essencial,
            onSelected: (_) => setState(
              () => _criticidade = TaskApoioCriticidade.essencial,
            ),
          ),
          ChoiceChip(
            label: const Text('Complementar'),
            avatar: const Icon(Icons.add_circle_outline, size: 16),
            selected: _criticidade == TaskApoioCriticidade.complementar,
            onSelected: (_) => setState(
              () => _criticidade = TaskApoioCriticidade.complementar,
            ),
          ),
        ],
      );
    }

    ChoiceChip buildChip({
      required String label,
      required IconData icon,
      required TaskApoioCriticidade value,
    }) {
      final selected = _criticidade == value;
      return ChoiceChip(
        label: Text(label),
        avatar: Icon(
          icon,
          size: 16,
          color: selected ? colors.primaryForeground : colors.textSecondary,
        ),
        selected: selected,
        showCheckmark: false,
        selectedColor: colors.primary,
        backgroundColor: colors.surface,
        side: BorderSide(
          color: selected ? colors.primary : colors.borderDefault,
        ),
        shape: RoundedRectangleBorder(
          borderRadius: TFRadius.borderRadiusSm,
        ),
        labelStyle: typo.labelMedium.copyWith(
          color: selected ? colors.primaryForeground : colors.textPrimary,
        ),
        padding: EdgeInsets.symmetric(
          horizontal: spacing.sm,
          vertical: spacing.xs,
        ),
        labelPadding: EdgeInsets.symmetric(horizontal: spacing.xs),
        materialTapTargetSize: MaterialTapTargetSize.padded,
        onSelected: (_) => setState(() => _criticidade = value),
      );
    }

    return Wrap(
      spacing: spacing.sm,
      runSpacing: spacing.sm,
      children: [
        buildChip(
          label: 'Essencial',
          icon: Icons.priority_high_rounded,
          value: TaskApoioCriticidade.essencial,
        ),
        buildChip(
          label: 'Complementar',
          icon: Icons.add_circle_outline,
          value: TaskApoioCriticidade.complementar,
        ),
      ],
    );
  }

  Widget _buildOpcoesAdicionaisToggle(
    TFSemanticColors colors,
    TFTypography typo,
    TFSpacing spacing,
    bool isCompactLight,
  ) {
    if (!isCompactLight) {
      return InkWell(
        onTap: () => setState(
          () => _mostrarOpcoesAdicionais = !_mostrarOpcoesAdicionais,
        ),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 6),
          child: Row(
            children: [
              Icon(
                _mostrarOpcoesAdicionais
                    ? Icons.expand_less
                    : Icons.expand_more,
                size: 20,
              ),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  'Opções adicionais (opcional)',
                  style: typo.labelMedium,
                ),
              ),
            ],
          ),
        ),
      );
    }

    return Semantics(
      button: true,
      toggled: _mostrarOpcoesAdicionais,
      child: Material(
        color: colors.surfaceSecondary,
        shape: RoundedRectangleBorder(
          borderRadius: TFRadius.borderRadiusSm,
          side: BorderSide(color: colors.borderSubtle),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: () => setState(
            () => _mostrarOpcoesAdicionais = !_mostrarOpcoesAdicionais,
          ),
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 48),
            child: Padding(
              padding: EdgeInsets.symmetric(
                horizontal: spacing.md,
                vertical: spacing.sm,
              ),
              child: Row(
                children: [
                  Icon(
                    _mostrarOpcoesAdicionais
                        ? Icons.expand_less
                        : Icons.expand_more,
                    size: 20,
                    color: colors.primary,
                  ),
                  SizedBox(width: spacing.sm),
                  Expanded(
                    child: Text(
                      'Opções adicionais (opcional)',
                      style: typo.labelMedium.copyWith(
                        color: colors.textPrimary,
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

  List<Widget> _buildActions(
    TFSemanticColors colors,
    TFTypography typo,
    TFSpacing spacing,
    bool isCompactLight,
    double textScale,
    double contentWidth,
  ) {
    final confirmLabel = widget.isRascunhoPreSalvamento
        ? 'Adicionar rascunho'
        : 'Enviar solicitação';

    if (!isCompactLight) {
      return [
        Wrap(
          spacing: 8,
          runSpacing: 8,
          alignment: WrapAlignment.end,
          children: [
            TFButton(
              label: 'Cancelar',
              size: TFButtonSize.small,
              variant: TFButtonVariant.tertiary,
              onPressed: () => Navigator.of(context).pop(),
            ),
            TFButton(
              label: confirmLabel,
              size: TFButtonSize.small,
              variant: TFButtonVariant.primary,
              leadingIcon: Icons.send_rounded,
              onPressed: _confirmar,
            ),
          ],
        ),
      ];
    }

    final cancelButton = OutlinedButton(
      onPressed: () => Navigator.of(context).pop(),
      style: OutlinedButton.styleFrom(
        foregroundColor: colors.textPrimary,
        backgroundColor: colors.surface,
        side: BorderSide(color: colors.borderDefault),
        shape: RoundedRectangleBorder(
          borderRadius: TFRadius.borderRadiusSm,
        ),
        minimumSize: const Size(0, 44),
        padding: EdgeInsets.symmetric(
          horizontal: spacing.md,
          vertical: spacing.sm,
        ),
        textStyle: typo.labelMedium,
      ),
      child: const Text(
        'Cancelar',
        softWrap: true,
        textAlign: TextAlign.center,
      ),
    );

    final confirmButton = FilledButton(
      onPressed: _confirmar,
      style: FilledButton.styleFrom(
        backgroundColor: colors.primary,
        foregroundColor: colors.primaryForeground,
        shape: RoundedRectangleBorder(
          borderRadius: TFRadius.borderRadiusSm,
        ),
        minimumSize: const Size(0, 44),
        padding: EdgeInsets.symmetric(
          horizontal: spacing.md,
          vertical: spacing.sm,
        ),
        textStyle: typo.labelMedium,
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          const Icon(Icons.send_rounded, size: 18),
          SizedBox(width: spacing.xs),
          Flexible(
            child: Text(
              confirmLabel,
              softWrap: true,
              textAlign: TextAlign.center,
            ),
          ),
        ],
      ),
    );

    final shouldStack = textScale >= 1.3 || contentWidth < 330;

    return [
      SizedBox(
        width: contentWidth,
        child: shouldStack
            ? Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  cancelButton,
                  SizedBox(height: spacing.sm),
                  confirmButton,
                ],
              )
            : Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  cancelButton,
                  SizedBox(width: spacing.sm),
                  Flexible(child: confirmButton),
                ],
              ),
      ),
    ];
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.tfColors;
    final typo = context.tfTypography;
    final spacing = context.tfSpacing;
    final mediaQuery = MediaQuery.of(context);
    final isLightTheme = _isLightTheme(context);
    final divisoes = _divisoesFiltradas(_regionalDestinoId);
    final segmentos = _segmentosFiltrados(_divisaoDestinoId);

    return LayoutBuilder(
      builder: (context, constraints) {
        final localWidth = constraints.hasBoundedWidth
            ? constraints.maxWidth
            : mediaQuery.size.width;
        final localHeight = constraints.hasBoundedHeight
            ? constraints.maxHeight
            : mediaQuery.size.height;
        final availableHeight = localHeight - mediaQuery.viewInsets.bottom;
        final textScale = mediaQuery.textScaler.scale(14.0) / 14.0;
        final isCompactLight = isLightTheme && localWidth < TFBreakpoints.xs;
        final moveTitleToScroll = isCompactLight && availableHeight < 420;
        final compactContentWidth =
            (localWidth - (spacing.sm * 2) - (spacing.md * 2)).clamp(0.0, 520.0);
        final fieldGap = isCompactLight ? spacing.md : 12.0;
        final optionalFieldGap = isCompactLight ? spacing.md : 10.0;
        final dropdownTextStyle = isCompactLight
            ? typo.bodyMedium.copyWith(color: colors.textPrimary)
            : null;

        final formBody = Form(
          key: _formKey,
          autovalidateMode: isCompactLight && _tentouConfirmar
              ? AutovalidateMode.onUserInteraction
              : AutovalidateMode.disabled,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
            children: [
              if (moveTitleToScroll) ...[
                _buildHeader(colors, typo, spacing, true),
                SizedBox(height: spacing.md),
              ],
              if (widget.isRascunhoPreSalvamento)
                Container(
                  margin: EdgeInsets.only(bottom: fieldGap),
                  padding: EdgeInsets.symmetric(
                    horizontal: isCompactLight ? spacing.md : 10,
                    vertical: isCompactLight ? spacing.sm : 8,
                  ),
                  decoration: BoxDecoration(
                    color: colors.infoBackground,
                    borderRadius: TFRadius.borderRadiusSm,
                    border: Border.all(
                      color: colors.info.withValues(
                        alpha: isCompactLight ? 0.6 : 0.4,
                      ),
                    ),
                  ),
                  child: Row(
                    crossAxisAlignment: isCompactLight
                        ? CrossAxisAlignment.start
                        : CrossAxisAlignment.center,
                    children: [
                      Padding(
                        padding: EdgeInsets.only(top: isCompactLight ? 2 : 0),
                        child: Icon(
                          Icons.edit_note_rounded,
                          size: isCompactLight ? 18 : 16,
                          color: colors.info,
                        ),
                      ),
                      SizedBox(width: isCompactLight ? spacing.sm : 8),
                      Expanded(
                        child: Text(
                          'Rascunho: será enviado após salvar a atividade principal',
                          style: typo.bodySmall.copyWith(
                            color: isCompactLight
                                ? colors.textPrimary
                                : colors.info,
                            fontWeight: isCompactLight ? FontWeight.w500 : null,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              if (_erroValidacao != null)
                Semantics(
                  liveRegion: isCompactLight,
                  child: Container(
                    margin: EdgeInsets.only(bottom: fieldGap),
                    padding: EdgeInsets.symmetric(
                      horizontal: isCompactLight ? spacing.md : 10,
                      vertical: isCompactLight ? spacing.sm : 8,
                    ),
                    decoration: BoxDecoration(
                      color: colors.dangerBackground,
                      borderRadius: TFRadius.borderRadiusSm,
                      border: Border.all(
                        color: colors.danger.withValues(
                          alpha: isCompactLight ? 0.7 : 0.4,
                        ),
                      ),
                    ),
                    child: Row(
                      crossAxisAlignment: isCompactLight
                          ? CrossAxisAlignment.start
                          : CrossAxisAlignment.center,
                      children: [
                        Padding(
                          padding: EdgeInsets.only(top: isCompactLight ? 2 : 0),
                          child: Icon(
                            Icons.error_outline,
                            size: isCompactLight ? 18 : 16,
                            color: colors.danger,
                          ),
                        ),
                        SizedBox(width: isCompactLight ? spacing.sm : 8),
                        Expanded(
                          child: Text(
                            _erroValidacao!,
                            style: typo.bodySmall.copyWith(
                              color: isCompactLight
                                  ? colors.textPrimary
                                  : colors.danger,
                              fontWeight:
                                  isCompactLight ? FontWeight.w600 : null,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),

              // 1. Regional de destino
              DropdownButtonFormField<String>(
                initialValue: _regionalDestinoId,
                isExpanded: true,
                itemHeight: null,
                menuMaxHeight: isCompactLight ? 320 : null,
                style: dropdownTextStyle,
                selectedItemBuilder: isCompactLight
                    ? (_) => _buildSelectedDropdownLabels(
                          widget.regionais.map((r) => r.nome).toList(),
                          colors,
                          typo,
                        )
                    : null,
                decoration: _buildInputDecoration(
                  colors,
                  typo,
                  spacing,
                  isCompactLight,
                  labelText: 'Regional de destino *',
                ),
                items: widget.regionais
                    .map(
                      (r) => DropdownMenuItem(
                        value: r.id,
                        child: Text(
                          r.nome,
                          softWrap: true,
                          style: dropdownTextStyle,
                        ),
                      ),
                    )
                    .toList(),
                onChanged: (val) {
                  setState(() {
                    _regionalDestinoId = val;
                    final novasDivs = _divisoesFiltradas(val);
                    _divisaoDestinoId =
                        novasDivs.isNotEmpty ? novasDivs.first.id : null;
                    _segmentoDestinoId = null;
                    _segmentosDinamicos = const [];
                  });
                  _carregarSegmentosParaDivisao(_divisaoDestinoId);
                },
                validator: (v) =>
                    (v == null || v.isEmpty) ? 'Selecione a regional' : null,
              ),
              SizedBox(height: fieldGap),

              // 2. Divisão de destino
              DropdownButtonFormField<String>(
                key: ValueKey(
                  'div-${_regionalDestinoId ?? ''}-${_divisaoDestinoId ?? ''}',
                ),
                initialValue: divisoes.any((d) => d.id == _divisaoDestinoId)
                    ? _divisaoDestinoId
                    : null,
                isExpanded: true,
                itemHeight: null,
                menuMaxHeight: isCompactLight ? 320 : null,
                style: dropdownTextStyle,
                selectedItemBuilder: isCompactLight
                    ? (_) => _buildSelectedDropdownLabels(
                          divisoes.map((d) => d.nome).toList(),
                          colors,
                          typo,
                        )
                    : null,
                decoration: _buildInputDecoration(
                  colors,
                  typo,
                  spacing,
                  isCompactLight,
                  labelText: 'Divisão de destino *',
                ),
                items: divisoes
                    .map(
                      (d) => DropdownMenuItem(
                        value: d.id,
                        child: Text(
                          d.nome,
                          softWrap: true,
                          style: dropdownTextStyle,
                        ),
                      ),
                    )
                    .toList(),
                onChanged: (val) {
                  setState(() {
                    _divisaoDestinoId = val;
                    _segmentoDestinoId = null;
                    _segmentosDinamicos = const [];
                  });
                  _carregarSegmentosParaDivisao(val);
                },
                validator: (v) =>
                    (v == null || v.isEmpty) ? 'Selecione a divisão' : null,
              ),
              SizedBox(height: fieldGap),

              // 3. Segmento de destino (obrigatório)
              DropdownButtonFormField<String>(
                key: ValueKey(
                  'seg-${_divisaoDestinoId ?? ''}-${_segmentoDestinoId ?? ''}-${segmentos.length}',
                ),
                initialValue: segmentos.any((s) => s.id == _segmentoDestinoId)
                    ? _segmentoDestinoId
                    : null,
                isExpanded: true,
                itemHeight: null,
                menuMaxHeight: isCompactLight ? 320 : null,
                style: dropdownTextStyle,
                selectedItemBuilder: isCompactLight
                    ? (_) => _buildSelectedDropdownLabels(
                          segmentos.map((s) => s.nome).toList(),
                          colors,
                          typo,
                        )
                    : null,
                decoration: _buildInputDecoration(
                  colors,
                  typo,
                  spacing,
                  isCompactLight,
                  labelText: _carregandoSegmentos
                      ? 'Segmento de destino * (carregando...)'
                      : 'Segmento de destino *',
                ),
                items: segmentos
                    .map(
                      (s) => DropdownMenuItem(
                        value: s.id,
                        child: Text(
                          s.nome,
                          softWrap: true,
                          style: dropdownTextStyle,
                        ),
                      ),
                    )
                    .toList(),
                validator: (v) => (v == null || v.isEmpty)
                    ? 'Selecione o segmento de destino'
                    : null,
                onChanged: (val) => setState(() => _segmentoDestinoId = val),
              ),
              SizedBox(height: fieldGap),

              // 4. Tipo de apoio
              DropdownButtonFormField<String>(
                initialValue:
                    widget.tiposApoio.any((t) => t.id == _tipoApoioId)
                        ? _tipoApoioId
                        : null,
                isExpanded: true,
                itemHeight: null,
                menuMaxHeight: isCompactLight ? 320 : null,
                style: dropdownTextStyle,
                selectedItemBuilder: isCompactLight
                    ? (_) => _buildSelectedDropdownLabels(
                          widget.tiposApoio.map((t) => t.nome).toList(),
                          colors,
                          typo,
                        )
                    : null,
                decoration: _buildInputDecoration(
                  colors,
                  typo,
                  spacing,
                  isCompactLight,
                  labelText: 'Tipo de apoio *',
                ),
                items: widget.tiposApoio
                    .map(
                      (t) => DropdownMenuItem(
                        value: t.id,
                        child: Text(
                          t.nome,
                          softWrap: true,
                          style: dropdownTextStyle,
                        ),
                      ),
                    )
                    .toList(),
                onChanged: (val) => setState(() => _tipoApoioId = val),
                validator: (v) =>
                    (v == null || v.isEmpty) ? 'Selecione o tipo' : null,
              ),
              SizedBox(height: fieldGap),

              // 5. Descrição da necessidade
              TextFormField(
                key: _descricaoFieldKey,
                controller: _descricaoCtrl,
                minLines: isCompactLight ? 2 : null,
                maxLines: isCompactLight ? 4 : 2,
                style: dropdownTextStyle,
                decoration: _buildInputDecoration(
                  colors,
                  typo,
                  spacing,
                  isCompactLight,
                  labelText: 'Descrição da necessidade *',
                  hintText:
                      'Ex.: Caminhão Munck com operador para içamento na SE',
                ),
                validator: (v) => (v == null || v.trim().isEmpty)
                    ? 'Informe o que é necessário'
                    : null,
              ),
              SizedBox(height: fieldGap),

              // 6. Período necessário
              _buildPeriodoSection(colors, typo, spacing, isCompactLight),
              SizedBox(height: fieldGap),

              // 7. Classificação essencial ou complementar (responsivo sem overflow)
              _buildCriticidadeSection(colors, typo, spacing, isCompactLight),

              SizedBox(height: fieldGap),
              // Seção recolhível "Opções adicionais" (Item 10)
              _buildOpcoesAdicionaisToggle(
                colors,
                typo,
                spacing,
                isCompactLight,
              ),
              if (_mostrarOpcoesAdicionais) ...[
                SizedBox(height: isCompactLight ? spacing.md : 8),
                DropdownButtonFormField<TaskApoioPrioridade>(
                  initialValue: _prioridade,
                  isExpanded: isCompactLight,
                  itemHeight: null,
                  menuMaxHeight: isCompactLight ? 320 : null,
                  style: dropdownTextStyle,
                  selectedItemBuilder: isCompactLight
                      ? (_) => _buildSelectedDropdownLabels(
                            const ['Urgente', 'Alta', 'Média', 'Baixa'],
                            colors,
                            typo,
                          )
                      : null,
                  decoration: _buildInputDecoration(
                    colors,
                    typo,
                    spacing,
                    isCompactLight,
                    labelText: 'Prioridade',
                  ),
                  items: const [
                    DropdownMenuItem(
                      value: TaskApoioPrioridade.urgente,
                      child: Text('Urgente'),
                    ),
                    DropdownMenuItem(
                      value: TaskApoioPrioridade.alta,
                      child: Text('Alta'),
                    ),
                    DropdownMenuItem(
                      value: TaskApoioPrioridade.media,
                      child: Text('Média'),
                    ),
                    DropdownMenuItem(
                      value: TaskApoioPrioridade.baixa,
                      child: Text('Baixa'),
                    ),
                  ],
                  onChanged: (v) {
                    if (v != null) setState(() => _prioridade = v);
                  },
                ),
                SizedBox(height: optionalFieldGap),
                TextFormField(
                  controller: _localCtrl,
                  style: dropdownTextStyle,
                  decoration: _buildInputDecoration(
                    colors,
                    typo,
                    spacing,
                    isCompactLight,
                    labelText: 'Local de atendimento (se diferente)',
                  ),
                ),
                SizedBox(height: optionalFieldGap),
                if (isCompactLight) ...[
                  TextFormField(
                    controller: _tipoVeiculoCtrl,
                    style: dropdownTextStyle,
                    decoration: _buildInputDecoration(
                      colors,
                      typo,
                      spacing,
                      true,
                      labelText: 'Tipo de veículo / equipamento',
                    ),
                  ),
                  SizedBox(height: optionalFieldGap),
                  TextFormField(
                    controller: _qtdVeiculosCtrl,
                    keyboardType: TextInputType.number,
                    style: dropdownTextStyle,
                    decoration: _buildInputDecoration(
                      colors,
                      typo,
                      spacing,
                      true,
                      labelText: 'Qtd.',
                    ),
                  ),
                ] else
                  Row(
                    children: [
                      Expanded(
                        child: TextFormField(
                          controller: _tipoVeiculoCtrl,
                          decoration: const InputDecoration(
                            labelText: 'Tipo de veículo / equipamento',
                            border: OutlineInputBorder(),
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      SizedBox(
                        width: 100,
                        child: TextFormField(
                          controller: _qtdVeiculosCtrl,
                          keyboardType: TextInputType.number,
                          decoration: const InputDecoration(
                            labelText: 'Qtd.',
                            border: OutlineInputBorder(),
                          ),
                        ),
                      ),
                    ],
                  ),
                SizedBox(height: optionalFieldGap),
                TextFormField(
                  controller: _capacidadeCtrl,
                  style: dropdownTextStyle,
                  decoration: _buildInputDecoration(
                    colors,
                    typo,
                    spacing,
                    isCompactLight,
                    labelText: 'Capacidade necessária (ex.: 12t)',
                  ),
                ),
                SwitchListTile(
                  contentPadding: isCompactLight
                      ? EdgeInsets.symmetric(horizontal: spacing.xs)
                      : EdgeInsets.zero,
                  shape: isCompactLight
                      ? RoundedRectangleBorder(
                          borderRadius: TFRadius.borderRadiusSm,
                        )
                      : null,
                  title: Text(
                    'Necessita operador alocado',
                    style: isCompactLight
                        ? typo.bodyMedium.copyWith(color: colors.textPrimary)
                        : null,
                  ),
                  value: _exigeOperador,
                  onChanged: (v) => setState(() => _exigeOperador = v),
                ),
                TextFormField(
                  controller: _observacoesCtrl,
                  minLines: isCompactLight ? 2 : null,
                  maxLines: isCompactLight ? 4 : 2,
                  style: dropdownTextStyle,
                  decoration: _buildInputDecoration(
                    colors,
                    typo,
                    spacing,
                    isCompactLight,
                    labelText: 'Observações complementares',
                  ),
                ),
              ],
            ],
          ),
        );

        final scrollableContent = isCompactLight
            ? SizedBox(
                width: compactContentWidth,
                child: Scrollbar(
                  controller: _scrollController,
                  thumbVisibility: true,
                  child: SingleChildScrollView(
                    controller: _scrollController,
                    keyboardDismissBehavior:
                        ScrollViewKeyboardDismissBehavior.onDrag,
                    padding: EdgeInsets.only(right: spacing.xs),
                    child: formBody,
                  ),
                ),
              )
            : ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 520),
                child: SingleChildScrollView(
                  child: formBody,
                ),
              );

        return AlertDialog(
          backgroundColor: isCompactLight ? colors.surface : null,
          surfaceTintColor: isCompactLight ? Colors.transparent : null,
          shape: isCompactLight
              ? RoundedRectangleBorder(
                  borderRadius: TFRadius.borderRadiusLg,
                  side: BorderSide(color: colors.borderDefault),
                )
              : null,
          insetPadding: isCompactLight
              ? EdgeInsets.symmetric(
                  horizontal: spacing.sm,
                  vertical: spacing.sm,
                )
              : const EdgeInsets.symmetric(horizontal: 16, vertical: 24),
          titlePadding: isCompactLight
              ? EdgeInsets.fromLTRB(
                  spacing.md,
                  spacing.md,
                  spacing.md,
                  spacing.sm,
                )
              : null,
          contentPadding: isCompactLight
              ? EdgeInsets.fromLTRB(
                  spacing.md,
                  moveTitleToScroll ? spacing.md : spacing.xs,
                  spacing.md,
                  spacing.sm,
                )
              : null,
          actionsPadding: isCompactLight
              ? EdgeInsets.fromLTRB(
                  spacing.md,
                  spacing.sm,
                  spacing.md,
                  spacing.md,
                )
              : null,
          title: moveTitleToScroll
              ? null
              : _buildHeader(colors, typo, spacing, isCompactLight),
          content: scrollableContent,
          actions: _buildActions(
            colors,
            typo,
            spacing,
            isCompactLight,
            textScale,
            compactContentWidth,
          ),
        );
      },
    );
  }
}
