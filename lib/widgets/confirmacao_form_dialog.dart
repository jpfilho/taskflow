import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:intl/intl.dart';

import '../models/confirmacao.dart';
import '../models/confirmacao_sap.dart';
import '../services/confirmacao_service.dart';
import '../services/confirmacao_sap_service.dart';
import '../utils/responsive.dart';
import '../design_system/taskflow_design_system.dart';

class ConfirmacaoFormDialog extends StatefulWidget {
  final Confirmacao? confirmacao;
  final ConfirmacaoSap? sapData;
  final String? initialOrdem;
  final String? initialNPessoal;
  final String? initialNomes;
  final ConfirmacaoService? service;
  final ConfirmacaoSapService? sapService;

  const ConfirmacaoFormDialog({
    super.key,
    this.confirmacao,
    this.sapData,
    this.initialOrdem,
    this.initialNPessoal,
    this.initialNomes,
    this.service,
    this.sapService,
  });

  @override
  State<ConfirmacaoFormDialog> createState() => _ConfirmacaoFormDialogState();
}

class _ConfirmacaoFormDialogState extends State<ConfirmacaoFormDialog> {
  final _formKey = GlobalKey<FormState>();
  late final ConfirmacaoService _service;
  late final ConfirmacaoSapService _sapService;

  bool _isSaving = false;

  // controllers
  final _ordemController = TextEditingController();
  final _operacao2Controller = TextEditingController();
  final _subOperController = TextEditingController();
  final _centroDeTrabalhoController = TextEditingController();
  final _centroController = TextEditingController();
  final _nomesController = TextEditingController();
  final _nPessoalController = TextEditingController();
  final _trabRealController = TextEditingController();
  final _unidController = TextEditingController(text: 'H');
  final _textoConfirmacaoController = TextEditingController();
  final _confirmacaoFinalController = TextEditingController();
  final _sTrabRestanteController = TextEditingController();
  final _tipoAtividadeController = TextEditingController();
  static const List<String> _tipoAtividadeOptions = [
    'HCOOM',
    'HHE050',
    'HHE100',
  ];
  static const List<String> _simNaoOptions = ['SIM', 'NAO'];
  final _textoBreveOperacaoController = TextEditingController();

  Timer? _ordemDebounce;

  DateTime? _datInicioExec;
  TimeOfDay? _horaInicio;
  DateTime? _datFimExec;
  TimeOfDay? _horaFim;
  DateTime? _dataLancamento;

  // Operações carregadas da ordem (confirmacao_sap)
  List<ConfirmacaoSap> _operacoesDaOrdem = [];
  String? _operacaoKeySelecionada; // chave única: operacao|sub_operacao

  String _opKey(ConfirmacaoSap it) =>
      '${it.operacao ?? ''}|${it.subOperacao ?? ''}';

  TimeOfDay? _parseTime(String? timeStr) {
    if (timeStr == null || timeStr.isEmpty) return null;
    final parts = timeStr.split(':');
    if (parts.length >= 2) {
      final h = int.tryParse(parts[0]) ?? 0;
      final m = int.tryParse(parts[1]) ?? 0;
      return TimeOfDay(hour: h, minute: m);
    }
    return null;
  }

  void _aplicarSelecaoSap(ConfirmacaoSap chosen) {
    setState(() {
      _operacaoKeySelecionada = _opKey(chosen);
      _operacao2Controller.text = chosen.operacao ?? '';
      _subOperController.text = chosen.subOperacao ?? '';
      _centroDeTrabalhoController.text = chosen.centroTrabalho ?? '';
      _centroController.text = chosen.centroCusto ?? '';
      _textoBreveOperacaoController.text = chosen.textoBreveOperacao ?? '';
      if ((_nomesController.text).trim().isEmpty) {
        _nomesController.text = chosen.criadoPor ?? '';
      }
      if (chosen.trabalhoReal != null) {
        _trabRealController.text = chosen.trabalhoReal!.toStringAsFixed(2);
      }
      if (_dataLancamento == null && chosen.dataConfirmacao != null) {
        _dataLancamento = chosen.dataConfirmacao;
      }
      // Datas/horas do formulário a partir da tabela SAP
      if (chosen.restricaoInicio != null) {
        _datInicioExec = chosen.restricaoInicio;
      }
      final ti = _parseTime(chosen.resHorIn);
      if (ti != null) _horaInicio = ti;
      if (chosen.fimRestricao != null) {
        _datFimExec = chosen.fimRestricao;
      }
      final tf = _parseTime(chosen.resHoraF);
      if (tf != null) _horaFim = tf;
    });
  }

  @override
  void initState() {
    super.initState();
    _service = widget.service ?? ConfirmacaoService();
    _sapService = widget.sapService ?? ConfirmacaoSapService();
    if (widget.confirmacao != null) _loadConfirmacao(widget.confirmacao!);
    _dataLancamento ??= DateTime.now();

    _ordemController.addListener(() {
      _ordemDebounce?.cancel();
      _ordemDebounce = Timer(const Duration(milliseconds: 700), () {
        final ordem = _ordemController.text.trim();
        if (ordem.isNotEmpty) _populateFromSap(ordem);
      });
    });

    // Se veio uma seleção do passo anterior (SAP), pré-carrega a ordem e apresenta as operações disponíveis
    if (widget.sapData != null && (widget.sapData!.ordem ?? '').isNotEmpty) {
      _ordemController.text = widget.sapData!.ordem!;
      // Executa após o primeiro frame para garantir contexto pronto
      WidgetsBinding.instance.addPostFrameCallback((_) {
        _populateFromSap(widget.sapData!.ordem!);
      });
    }

    // Ou, se vier apenas a ordem inicial
    if ((widget.sapData == null) &&
        (widget.initialOrdem != null) &&
        widget.initialOrdem!.isNotEmpty) {
      _ordemController.text = widget.initialOrdem!;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        _populateFromSap(widget.initialOrdem!);
      });
    }

    // Pré-preencher matrícula caso tenha sido informada pela origem
    if ((widget.initialNPessoal ?? '').isNotEmpty &&
        _nPessoalController.text.isEmpty) {
      _nPessoalController.text = widget.initialNPessoal!;
    }

    if ((widget.initialNomes ?? '').isNotEmpty &&
        _nomesController.text.isEmpty) {
      _nomesController.text = widget.initialNomes!;
    }

    // Valor padrão para Tipo de Atividade, se não vier preenchido
    if (_tipoAtividadeController.text.trim().isEmpty) {
      _tipoAtividadeController.text = 'HCOOM';
    }

    // Ao editar (ou abrir sem initialOrdem), se já existe ordem no campo, carregar operações
    if (_ordemController.text.trim().isNotEmpty) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        _populateFromSap(_ordemController.text.trim());
      });
    }
  }

  void _loadConfirmacao(Confirmacao conf) {
    _ordemController.text = conf.ordem ?? '';
    _operacao2Controller.text = conf.operacao2 ?? '';
    _subOperController.text = conf.subOper ?? '';
    _centroDeTrabalhoController.text = conf.centroDeTrabalho ?? '';
    _centroController.text = conf.centro ?? '';
    _nomesController.text = conf.nomes ?? '';
    _nPessoalController.text = conf.nPessoal ?? '';
    _trabRealController.text = conf.trabReal?.toStringAsFixed(2) ?? '';
    _unidController.text = conf.unid ?? 'H';
    _textoConfirmacaoController.text = conf.textoConfirmacao ?? '';
    _confirmacaoFinalController.text = conf.confirmacaoFinal ?? '';
    _sTrabRestanteController.text = conf.sTrabRestante ?? '';
    _tipoAtividadeController.text = conf.tipoAtividade ?? '';
    _datInicioExec = conf.datInicioExec;
    _datFimExec = conf.datFimExec;
    _dataLancamento = conf.dataLancamento ?? _dataLancamento;

    if (conf.horaInicio != null && conf.horaInicio!.isNotEmpty) {
      final parts = conf.horaInicio!.split(':');
      if (parts.length >= 2) {
        _horaInicio = TimeOfDay(
          hour: int.tryParse(parts[0]) ?? 0,
          minute: int.tryParse(parts[1]) ?? 0,
        );
      }
    }
    if (conf.horaFim != null && conf.horaFim!.isNotEmpty) {
      final parts = conf.horaFim!.split(':');
      if (parts.length >= 2) {
        _horaFim = TimeOfDay(
          hour: int.tryParse(parts[0]) ?? 0,
          minute: int.tryParse(parts[1]) ?? 0,
        );
      }
    }
  }

  @override
  void dispose() {
    _ordemDebounce?.cancel();
    _ordemController.dispose();
    _operacao2Controller.dispose();
    _subOperController.dispose();
    _centroDeTrabalhoController.dispose();
    _centroController.dispose();
    _nomesController.dispose();
    _nPessoalController.dispose();
    _trabRealController.dispose();
    _unidController.dispose();
    _textoConfirmacaoController.dispose();
    _confirmacaoFinalController.dispose();
    _sTrabRestanteController.dispose();
    _tipoAtividadeController.dispose();
    _textoBreveOperacaoController.dispose();
    super.dispose();
  }

  Future<void> _populateFromSap(String ordem) async {
    try {
      var results = await _sapService.list(
        filters: {'ordem': ordem},
        pageSize: 200,
      );
      if (results.isEmpty) {
        results = await _sapService.list(search: ordem, pageSize: 200);
      }
      if (!mounted) return;
      setState(() {
        _operacoesDaOrdem = results;
      });
      if (results.isEmpty) return;

      // Preferir operação já preenchida (edição) senão a primeira opção
      ConfirmacaoSap? chosen;
      if (_operacao2Controller.text.trim().isNotEmpty) {
        chosen = results.firstWhere(
          (e) =>
              (e.operacao ?? '') == _operacao2Controller.text.trim() &&
              (e.subOperacao ?? '') == _subOperController.text.trim(),
          orElse: () => results.first,
        );
      } else {
        chosen = results.first;
      }
      _aplicarSelecaoSap(chosen);
    } catch (e) {
      if (kDebugMode) print('Erro ao buscar SAP: $e');
    }
  }

  Future<void> _selectDate(
    BuildContext context,
    DateTime? initial,
    ValueChanged<DateTime> onSelected,
  ) async {
    final d = await showDatePicker(
      context: context,
      initialDate: initial ?? DateTime.now(),
      firstDate: DateTime(2000),
      lastDate: DateTime(2100),
      locale: const Locale('pt', 'BR'),
    );
    if (d != null) onSelected(d);
  }

  Future<void> _selectTime(
    BuildContext context,
    TimeOfDay? initial,
    ValueChanged<TimeOfDay> onSelected,
  ) async {
    final t = await showTimePicker(
      context: context,
      initialTime: initial ?? TimeOfDay.now(),
    );
    if (t != null) onSelected(t);
  }

  String _formatDate(DateTime? date) =>
      date == null ? 'Selecionar' : DateFormat('dd/MM/yyyy').format(date);
  String _formatTime(TimeOfDay? time) => time == null
      ? 'Selecionar'
      : '${time.hour.toString().padLeft(2, '0')}:${time.minute.toString().padLeft(2, '0')}';
  String _timeToString(TimeOfDay? time) => time == null
      ? ''
      : '${time.hour.toString().padLeft(2, '0')}:${time.minute.toString().padLeft(2, '0')}:00';

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _isSaving = true);
    try {
      final payload = {
        'ordem': _ordemController.text.trim(),
        'operacao_2': _operacao2Controller.text.trim().isEmpty
            ? null
            : _operacao2Controller.text.trim(),
        'sub_oper': _subOperController.text.trim().isEmpty
            ? null
            : _subOperController.text.trim(),
        'centro_de_trab': _centroDeTrabalhoController.text.trim().isEmpty
            ? null
            : _centroDeTrabalhoController.text.trim(),
        'centro': _centroController.text.trim().isEmpty
            ? null
            : _centroController.text.trim(),
        'nomes': _nomesController.text.trim().isEmpty
            ? null
            : _nomesController.text.trim(),
        'n_pessoal': _nPessoalController.text.trim(),
        'trab_real': double.tryParse(_trabRealController.text.trim()),
        'unid': _unidController.text.trim(),
        'dat_inicio_exec': _datInicioExec != null
            ? '${_datInicioExec!.year.toString().padLeft(4, '0')}-${_datInicioExec!.month.toString().padLeft(2, '0')}-${_datInicioExec!.day.toString().padLeft(2, '0')}'
            : null,
        'hora_inicio': _timeToString(_horaInicio).isEmpty
            ? null
            : _timeToString(_horaInicio),
        'dat_fim_exec': _datFimExec != null
            ? '${_datFimExec!.year.toString().padLeft(4, '0')}-${_datFimExec!.month.toString().padLeft(2, '0')}-${_datFimExec!.day.toString().padLeft(2, '0')}'
            : null,
        'hora_fim': _timeToString(_horaFim).isEmpty
            ? null
            : _timeToString(_horaFim),
        'data_lancamento': _dataLancamento != null
            ? '${_dataLancamento!.year.toString().padLeft(4, '0')}-${_dataLancamento!.month.toString().padLeft(2, '0')}-${_dataLancamento!.day.toString().padLeft(2, '0')}'
            : null,
        'texto_confirmacao': _textoConfirmacaoController.text.trim().isEmpty
            ? null
            : _textoConfirmacaoController.text.trim(),
        'confirmacao_final': _confirmacaoFinalController.text.trim().isEmpty
            ? null
            : _confirmacaoFinalController.text.trim(),
        's_trab_restante': _sTrabRestanteController.text.trim().isEmpty
            ? null
            : _sTrabRestanteController.text.trim(),
        'tipo_atividade': _tipoAtividadeController.text.trim().isEmpty
            ? null
            : _tipoAtividadeController.text.trim(),
      };

      final isNew =
          widget.confirmacao == null ||
          (widget.confirmacao!.id.isNotEmpty &&
              widget.confirmacao!.id.startsWith('new-'));

      if (isNew) {
        await _service.create(payload);
      } else {
        await _service.update(widget.confirmacao!.id, payload);
      }

      if (mounted) {
        Navigator.pop(context, true);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              isNew
                  ? 'Confirmação criada com sucesso'
                  : 'Confirmação atualizada com sucesso',
            ),
            backgroundColor: Colors.green,
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        setState(() => _isSaving = false);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Erro ao salvar: $e'),
            backgroundColor: Colors.red,
          ),
        );
      }
      return;
    }
  }

  InputDecoration _fieldDecoration(BuildContext context, String labelText) {
    final colors = context.tfColors;
    final typography = context.tfTypography;
    return InputDecoration(
      labelText: labelText,
      labelStyle: typography.bodyMedium.copyWith(color: colors.textSecondary),
      border: const OutlineInputBorder(),
      errorMaxLines: 2,
      helperMaxLines: 2,
      filled: true,
      fillColor: colors.surface,
      contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 14),
    );
  }

  Widget _buildPickerButton({
    required BuildContext context,
    required IconData icon,
    required String label,
    required String value,
    required bool hasValue,
    required VoidCallback onPressed,
    bool hasError = false,
  }) {
    final colors = context.tfColors;
    final typography = context.tfTypography;
    final spacing = context.tfSpacing;

    return OutlinedButton(
      onPressed: onPressed,
      style: OutlinedButton.styleFrom(
        backgroundColor: colors.surface,
        foregroundColor: colors.textPrimary,
        side: BorderSide(
          color: hasError ? colors.danger : colors.borderDefault,
        ),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(TFRadius.r8),
        ),
        padding: EdgeInsets.symmetric(
          horizontal: spacing.md,
          vertical: spacing.md,
        ),
        minimumSize: const Size(0, 48),
        alignment: Alignment.centerLeft,
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Icon(
            icon,
            size: 18,
            color: hasError ? colors.danger : TFPrimitiveColors.navy800,
          ),
          SizedBox(width: spacing.sm),
          Expanded(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  softWrap: true,
                  style: typography.caption.copyWith(
                    color: hasError ? colors.danger : colors.textSecondary,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                SizedBox(height: spacing.xxs),
                Text(
                  value,
                  softWrap: true,
                  style: typography.bodyLarge.copyWith(
                    color: hasValue ? colors.textPrimary : colors.textSecondary,
                    fontWeight: hasValue ? FontWeight.w500 : FontWeight.w400,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildDateTimeGroup({
    required BuildContext context,
    required String groupTitle,
    required String dateLabel,
    required DateTime? dateValue,
    required VoidCallback onPickDate,
    required String timeLabel,
    required TimeOfDay? timeValue,
    required VoidCallback onPickTime,
    required bool stackFields,
  }) {
    final colors = context.tfColors;
    final typography = context.tfTypography;
    final spacing = context.tfSpacing;

    final dateButton = _buildPickerButton(
      context: context,
      icon: Icons.calendar_today_outlined,
      label: dateLabel,
      value: _formatDate(dateValue),
      hasValue: dateValue != null,
      onPressed: onPickDate,
    );

    final timeButton = _buildPickerButton(
      context: context,
      icon: Icons.access_time_outlined,
      label: timeLabel,
      value: _formatTime(timeValue),
      hasValue: timeValue != null,
      onPressed: onPickTime,
    );

    return Container(
      padding: EdgeInsets.all(spacing.md),
      decoration: BoxDecoration(
        color: colors.surfaceSecondary.withValues(alpha: 0.45),
        borderRadius: BorderRadius.circular(TFRadius.r8),
        border: Border.all(color: colors.borderSubtle),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            groupTitle,
            style: typography.labelMedium.copyWith(
              color: TFPrimitiveColors.navy800,
              fontWeight: FontWeight.w700,
            ),
          ),
          SizedBox(height: spacing.sm),
          if (stackFields) ...[
            dateButton,
            SizedBox(height: spacing.sm),
            timeButton,
          ] else
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(child: dateButton),
                SizedBox(width: spacing.sm),
                Expanded(child: timeButton),
              ],
            ),
        ],
      ),
    );
  }

  Widget _buildDesktopHeader(BuildContext context, String title) {
    final typography = context.tfTypography;
    final spacing = context.tfSpacing;

    return Container(
      key: const ValueKey('confirmacao_form_desktop_header'),
      padding: EdgeInsets.symmetric(
        horizontal: spacing.xl,
        vertical: spacing.md,
      ),
      decoration: const BoxDecoration(
        color: TFPrimitiveColors.navy800,
      ),
      child: Row(
        children: [
          const Icon(Icons.fact_check_outlined, color: Colors.white, size: 20),
          SizedBox(width: spacing.sm),
          Expanded(
            child: Text(
              title,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: typography.sectionTitle.copyWith(color: Colors.white),
            ),
          ),
          IconButton(
            tooltip: 'Fechar',
            onPressed: _isSaving ? null : () => Navigator.pop(context),
            icon: const Icon(Icons.close, color: Colors.white, size: 20),
            visualDensity: VisualDensity.compact,
          ),
        ],
      ),
    );
  }

  Widget _buildActionFooter(BuildContext context, {required bool isMobile}) {
    final colors = context.tfColors;
    final spacing = context.tfSpacing;
    final textScale = MediaQuery.textScalerOf(context).scale(1.0);

    return Container(
      key: const ValueKey('confirmacao_form_action_footer'),
      padding: EdgeInsets.symmetric(
        horizontal: isMobile ? spacing.lg : spacing.xl,
        vertical: spacing.md,
      ),
      decoration: BoxDecoration(
        color: colors.surface,
        border: Border(top: BorderSide(color: colors.borderSubtle)),
      ),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final stackActions =
              constraints.maxWidth < 260 ||
              (constraints.maxWidth < 300 && textScale >= 1.5);

          final cancelButton = TFButton(
            label: 'Cancelar',
            variant: TFButtonVariant.secondary,
            fullWidth: isMobile || stackActions,
            onPressed: _isSaving ? null : () => Navigator.pop(context),
          );

          final saveButton = TFButton(
            label: 'Salvar',
            variant: TFButtonVariant.primary,
            fullWidth: isMobile || stackActions,
            loading: _isSaving,
            onPressed: _isSaving ? null : _save,
          );

          if (stackActions) {
            return Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                saveButton,
                SizedBox(height: spacing.sm),
                cancelButton,
              ],
            );
          }

          if (isMobile) {
            return Row(
              children: [
                Expanded(child: cancelButton),
                SizedBox(width: spacing.md),
                Expanded(child: saveButton),
              ],
            );
          }

          return Row(
            mainAxisAlignment: MainAxisAlignment.end,
            children: [
              cancelButton,
              SizedBox(width: spacing.md),
              saveButton,
            ],
          );
        },
      ),
    );
  }

  bool _isLightClaroTheme(BuildContext context) {
    final theme = Theme.of(context);
    if (theme.brightness != Brightness.light) return false;
    final colors = context.tfColors;
    final isAxia =
        colors.primary == TFPrimitiveColors.axiaBlue ||
        colors.background == TFPrimitiveColors.axiaOffWhite ||
        theme.colorScheme.secondary == TFPrimitiveColors.axiaNavy;
    return !isAxia;
  }

  Widget _buildLegacyDialog(BuildContext context) {
    final isMobile = Responsive.isMobile(context);

    final formContent = Form(
      key: _formKey,
      child: ListView(
        padding: const EdgeInsets.all(24),
        children: [
          Text(
            widget.confirmacao == null
                ? 'Nova Confirmação'
                : 'Editar Confirmação',
            style: const TextStyle(fontSize: 24, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 24),

          // Campos obrigatórios
          TextFormField(
            controller: _ordemController,
            decoration: const InputDecoration(
              labelText: 'Ordem *',
              border: OutlineInputBorder(),
            ),
            validator: (v) =>
                v == null || v.trim().isEmpty ? 'Campo obrigatório' : null,
          ),
          const SizedBox(height: 16),

          TextFormField(
            controller: _nPessoalController,
            decoration: const InputDecoration(
              labelText: 'Nº Pessoal (Matrícula) *',
              border: OutlineInputBorder(),
            ),
            validator: (v) =>
                v == null || v.trim().isEmpty ? 'Campo obrigatório' : null,
          ),
          const SizedBox(height: 16),

          Row(
            children: [
              Expanded(
                flex: 2,
                child: TextFormField(
                  controller: _trabRealController,
                  decoration: const InputDecoration(
                    labelText: 'Trabalho Real *',
                    border: OutlineInputBorder(),
                  ),
                  keyboardType: const TextInputType.numberWithOptions(
                    decimal: true,
                  ),
                  inputFormatters: [
                    FilteringTextInputFormatter.allow(
                      RegExp(r'^\d+\.?\d{0,2}'),
                    ),
                  ],
                  validator: (v) {
                    if (v == null || v.trim().isEmpty) {
                      return 'Campo obrigatório';
                    }
                    final n = double.tryParse(v.trim());
                    if (n == null || n < 0) return 'Valor inválido';
                    return null;
                  },
                ),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: TextFormField(
                  controller: _unidController,
                  decoration: const InputDecoration(
                    labelText: 'Unidade *',
                    border: OutlineInputBorder(),
                  ),
                  validator: (v) =>
                      v == null || v.trim().isEmpty ? 'Obrigatório' : null,
                ),
              ),
            ],
          ),

          const SizedBox(height: 16),

          OutlinedButton.icon(
            onPressed: () => _selectDate(
              context,
              _dataLancamento,
              (d) => setState(() => _dataLancamento = d),
            ),
            icon: const Icon(Icons.calendar_today),
            label: Text('Data Lançamento *: ${_formatDate(_dataLancamento)}'),
            style: OutlinedButton.styleFrom(
              padding: const EdgeInsets.all(16),
              alignment: Alignment.centerLeft,
            ),
          ),
          if (_dataLancamento == null)
            const Padding(
              padding: EdgeInsets.only(left: 12, top: 4),
              child: Text(
                'Campo obrigatório',
                style: TextStyle(color: Colors.red, fontSize: 12),
              ),
            ),
          const SizedBox(height: 24),

          const Divider(),
          const SizedBox(height: 16),
          const Text(
            'Informações Adicionais',
            style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 16),

          DropdownButtonFormField<String>(
            isExpanded: true,
            initialValue: _operacaoKeySelecionada,
            items: _operacoesDaOrdem
                .map(
                  (it) => DropdownMenuItem<String>(
                    value: _opKey(it),
                    child: Text(
                      '${it.operacao ?? ''} — ${it.textoBreveOperacao ?? ''}',
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                )
                .toList(),
            onChanged: _operacoesDaOrdem.isEmpty
                ? null
                : (v) {
                    if (v == null) return;
                    final sel = _operacoesDaOrdem.firstWhere(
                      (e) => _opKey(e) == v,
                      orElse: () => _operacoesDaOrdem.first,
                    );
                    _aplicarSelecaoSap(sel);
                  },
            decoration: const InputDecoration(
              labelText: 'Operação',
              border: OutlineInputBorder(),
            ),
            hint: const Text('Selecione uma operação'),
            disabledHint: const Text('Informe a ordem para carregar operações'),
          ),
          const SizedBox(height: 12),
          TextFormField(
            controller: _textoBreveOperacaoController,
            readOnly: true,
            decoration: const InputDecoration(
              labelText: 'Texto Breve da Operação',
              border: OutlineInputBorder(),
            ),
          ),
          const SizedBox(height: 16),
          // Campo "Sub Operação" oculto (preenchido internamente quando a Operação é escolhida)
          const SizedBox(height: 16),
          TextFormField(
            controller: _centroDeTrabalhoController,
            decoration: const InputDecoration(
              labelText: 'Centro de Trabalho',
              border: OutlineInputBorder(),
            ),
          ),
          const SizedBox(height: 16),
          TextFormField(
            controller: _centroController,
            decoration: const InputDecoration(
              labelText: 'Centro',
              border: OutlineInputBorder(),
            ),
          ),
          const SizedBox(height: 16),
          TextFormField(
            controller: _nomesController,
            decoration: const InputDecoration(
              labelText: 'Nomes',
              border: OutlineInputBorder(),
            ),
          ),
          const SizedBox(height: 16),
          DropdownButtonFormField<String>(
            isExpanded: true,
            initialValue:
                _tipoAtividadeOptions.contains(_tipoAtividadeController.text)
                ? _tipoAtividadeController.text
                : null,
            items: _tipoAtividadeOptions
                .map(
                  (opt) =>
                      DropdownMenuItem<String>(value: opt, child: Text(opt)),
                )
                .toList(),
            onChanged: (v) {
              setState(() {
                _tipoAtividadeController.text = v ?? '';
              });
            },
            validator: (v) => (v == null || v.isEmpty) ? 'Obrigatório' : null,
            decoration: const InputDecoration(
              labelText: 'Tipo de Atividade',
              border: OutlineInputBorder(),
            ),
            hint: const Text('Selecione'),
          ),
          const SizedBox(height: 16),
          DropdownButtonFormField<String>(
            isExpanded: true,
            initialValue:
                _simNaoOptions.contains(_confirmacaoFinalController.text)
                ? _confirmacaoFinalController.text
                : null,
            items: _simNaoOptions
                .map(
                  (opt) =>
                      DropdownMenuItem<String>(value: opt, child: Text(opt)),
                )
                .toList(),
            onChanged: (v) {
              setState(() {
                _confirmacaoFinalController.text = v ?? '';
              });
            },
            validator: (v) => (v == null || v.isEmpty) ? 'Obrigatório' : null,
            decoration: const InputDecoration(
              labelText: 'Confirmação Final (S/N)',
              border: OutlineInputBorder(),
            ),
            hint: const Text('Selecione'),
          ),
          const SizedBox(height: 16),
          DropdownButtonFormField<String>(
            isExpanded: true,
            initialValue:
                _simNaoOptions.contains(_sTrabRestanteController.text)
                ? _sTrabRestanteController.text
                : null,
            items: _simNaoOptions
                .map(
                  (opt) =>
                      DropdownMenuItem<String>(value: opt, child: Text(opt)),
                )
                .toList(),
            onChanged: (v) {
              setState(() {
                _sTrabRestanteController.text = v ?? '';
              });
            },
            validator: (v) => (v == null || v.isEmpty) ? 'Obrigatório' : null,
            decoration: const InputDecoration(
              labelText: 'S Trab Restante',
              border: OutlineInputBorder(),
            ),
            hint: const Text('Selecione'),
          ),
          const SizedBox(height: 24),

          const Divider(),
          const SizedBox(height: 16),
          const Text(
            'Datas e Horários',
            style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 16),

          Row(
            children: [
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: () => _selectDate(
                    context,
                    _datInicioExec,
                    (d) => setState(() => _datInicioExec = d),
                  ),
                  icon: const Icon(Icons.calendar_today, size: 18),
                  label: Text('Início: ${_formatDate(_datInicioExec)}'),
                  style: OutlinedButton.styleFrom(
                    padding: const EdgeInsets.all(12),
                    alignment: Alignment.centerLeft,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: () => _selectTime(
                    context,
                    _horaInicio,
                    (t) => setState(() => _horaInicio = t),
                  ),
                  icon: const Icon(Icons.access_time, size: 18),
                  label: Text(_formatTime(_horaInicio)),
                  style: OutlinedButton.styleFrom(
                    padding: const EdgeInsets.all(12),
                    alignment: Alignment.centerLeft,
                  ),
                ),
              ),
            ],
          ),

          const SizedBox(height: 16),

          Row(
            children: [
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: () => _selectDate(
                    context,
                    _datFimExec,
                    (d) => setState(() => _datFimExec = d),
                  ),
                  icon: const Icon(Icons.calendar_today, size: 18),
                  label: Text('Fim: ${_formatDate(_datFimExec)}'),
                  style: OutlinedButton.styleFrom(
                    padding: const EdgeInsets.all(12),
                    alignment: Alignment.centerLeft,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: () => _selectTime(
                    context,
                    _horaFim,
                    (t) => setState(() => _horaFim = t),
                  ),
                  icon: const Icon(Icons.access_time, size: 18),
                  label: Text(_formatTime(_horaFim)),
                  style: OutlinedButton.styleFrom(
                    padding: const EdgeInsets.all(12),
                    alignment: Alignment.centerLeft,
                  ),
                ),
              ),
            ],
          ),

          const SizedBox(height: 24),

          TextFormField(
            controller: _textoConfirmacaoController,
            decoration: const InputDecoration(
              labelText: 'Texto Confirmação',
              border: OutlineInputBorder(),
            ),
            maxLines: 4,
          ),
          const SizedBox(height: 24),
          Row(
            children: [
              Expanded(
                child: TFButton(
                  label: 'Cancelar',
                  variant: TFButtonVariant.secondary,
                  onPressed: () => Navigator.pop(context),
                ),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: TFButton(
                  label: 'Salvar',
                  variant: TFButtonVariant.primary,
                  loading: _isSaving,
                  onPressed: _isSaving ? null : _save,
                ),
              ),
            ],
          ),
        ],
      ),
    );

    final colors = context.tfColors;

    if (isMobile) {
      return Scaffold(
        backgroundColor: colors.background,
        appBar: AppBar(
          backgroundColor: colors.surface,
          foregroundColor: colors.textPrimary,
          title: Text(
            widget.confirmacao == null
                ? 'Nova Confirmação'
                : 'Editar Confirmação',
          ),
        ),
        body: formContent,
      );
    }

    return Dialog(
      backgroundColor: colors.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(color: colors.borderSubtle),
      ),
      child: SizedBox(
        width: 600,
        height: MediaQuery.of(context).size.height * 0.9,
        child: formContent,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (!_isLightClaroTheme(context)) {
      return _buildLegacyDialog(context);
    }

    final isMobile = Responsive.isMobile(context);
    final colors = context.tfColors;
    final typography = context.tfTypography;
    final spacing = context.tfSpacing;
    final textScale = MediaQuery.textScalerOf(context).scale(1.0);
    final horizontalPadding = isMobile ? spacing.lg : spacing.xl;
    final dialogTitle = widget.confirmacao == null
        ? 'Nova Confirmação'
        : 'Editar Confirmação';

    final trabRealField = TextFormField(
      controller: _trabRealController,
      decoration: _fieldDecoration(context, 'Trabalho Real *'),
      keyboardType: const TextInputType.numberWithOptions(decimal: true),
      inputFormatters: [
        FilteringTextInputFormatter.allow(RegExp(r'^\d+\.?\d{0,2}')),
      ],
      validator: (v) {
        if (v == null || v.trim().isEmpty) {
          return 'Campo obrigatório';
        }
        final n = double.tryParse(v.trim());
        if (n == null || n < 0) return 'Valor inválido';
        return null;
      },
    );

    final unidField = TextFormField(
      controller: _unidController,
      decoration: _fieldDecoration(context, 'Unidade *'),
      validator: (v) => v == null || v.trim().isEmpty ? 'Obrigatório' : null,
    );

    final formContent = Form(
      key: _formKey,
      child: LayoutBuilder(
        builder: (context, constraints) {
          final availableWidth =
              (constraints.maxWidth - (horizontalPadding * 2)).clamp(
            0.0,
            double.infinity,
          );
          final stackPairFields =
              availableWidth < 380 ||
              (availableWidth < 480 && textScale >= 1.3);

          return SingleChildScrollView(
            key: const ValueKey('confirmacao_form_scroll'),
            keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
            padding: EdgeInsets.fromLTRB(
              horizontalPadding,
              spacing.lg,
              horizontalPadding,
              spacing.xl,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // Campos obrigatórios
                TextFormField(
                  controller: _ordemController,
                  decoration: _fieldDecoration(context, 'Ordem *'),
                  validator: (v) =>
                      v == null || v.trim().isEmpty ? 'Campo obrigatório' : null,
                ),
                SizedBox(height: spacing.lg),

                TextFormField(
                  controller: _nPessoalController,
                  decoration: _fieldDecoration(
                    context,
                    'Nº Pessoal (Matrícula) *',
                  ),
                  validator: (v) =>
                      v == null || v.trim().isEmpty ? 'Campo obrigatório' : null,
                ),
                SizedBox(height: spacing.lg),

                if (stackPairFields) ...[
                  trabRealField,
                  SizedBox(height: spacing.lg),
                  unidField,
                ] else
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(flex: 2, child: trabRealField),
                      SizedBox(width: spacing.lg),
                      Expanded(child: unidField),
                    ],
                  ),

                SizedBox(height: spacing.lg),

                _buildPickerButton(
                  context: context,
                  icon: Icons.calendar_today_outlined,
                  label: 'Data Lançamento *',
                  value: _formatDate(_dataLancamento),
                  hasValue: _dataLancamento != null,
                  hasError: _dataLancamento == null,
                  onPressed: () => _selectDate(
                    context,
                    _dataLancamento,
                    (d) => setState(() => _dataLancamento = d),
                  ),
                ),
                if (_dataLancamento == null)
                  Padding(
                    padding: EdgeInsets.only(left: spacing.md, top: spacing.xs),
                    child: Text(
                      'Campo obrigatório',
                      style: typography.caption.copyWith(color: colors.danger),
                    ),
                  ),
                SizedBox(height: spacing.xxl),

                const Divider(),
                SizedBox(height: spacing.lg),
                Text(
                  'Informações Adicionais',
                  style: typography.sectionTitle.copyWith(
                    color: TFPrimitiveColors.navy800,
                  ),
                ),
                SizedBox(height: spacing.lg),

                DropdownButtonFormField<String>(
                  isExpanded: true,
                  isDense: false,
                  itemHeight: null,
                  initialValue: _operacaoKeySelecionada,
                  items: _operacoesDaOrdem
                      .map(
                        (it) => DropdownMenuItem<String>(
                          value: _opKey(it),
                          child: Text(
                            '${it.operacao ?? ''} — ${it.textoBreveOperacao ?? ''}',
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      )
                      .toList(),
                  onChanged: _operacoesDaOrdem.isEmpty
                      ? null
                      : (v) {
                          if (v == null) return;
                          final sel = _operacoesDaOrdem.firstWhere(
                            (e) => _opKey(e) == v,
                            orElse: () => _operacoesDaOrdem.first,
                          );
                          _aplicarSelecaoSap(sel);
                        },
                  decoration: _fieldDecoration(context, 'Operação'),
                  hint: const Text(
                    'Selecione uma operação',
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  ),
                  disabledHint: const Text(
                    'Informe a ordem para carregar operações',
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                SizedBox(height: spacing.md),
                TextFormField(
                  controller: _textoBreveOperacaoController,
                  readOnly: true,
                  minLines: 1,
                  maxLines: 3,
                  decoration: _fieldDecoration(
                    context,
                    'Texto Breve da Operação',
                  ),
                ),
                SizedBox(height: spacing.lg),
                // Campo "Sub Operação" oculto (preenchido internamente quando a Operação é escolhida)
                TextFormField(
                  controller: _centroDeTrabalhoController,
                  decoration: _fieldDecoration(context, 'Centro de Trabalho'),
                ),
                SizedBox(height: spacing.lg),
                TextFormField(
                  controller: _centroController,
                  decoration: _fieldDecoration(context, 'Centro'),
                ),
                SizedBox(height: spacing.lg),
                TextFormField(
                  controller: _nomesController,
                  decoration: _fieldDecoration(context, 'Nomes'),
                ),
                SizedBox(height: spacing.lg),
                DropdownButtonFormField<String>(
                  isExpanded: true,
                  isDense: false,
                  itemHeight: null,
                  initialValue:
                      _tipoAtividadeOptions.contains(
                        _tipoAtividadeController.text,
                      )
                      ? _tipoAtividadeController.text
                      : null,
                  items: _tipoAtividadeOptions
                      .map(
                        (opt) => DropdownMenuItem<String>(
                          value: opt,
                          child: Text(opt, overflow: TextOverflow.ellipsis),
                        ),
                      )
                      .toList(),
                  onChanged: (v) {
                    setState(() {
                      _tipoAtividadeController.text = v ?? '';
                    });
                  },
                  validator: (v) =>
                      (v == null || v.isEmpty) ? 'Obrigatório' : null,
                  decoration: _fieldDecoration(context, 'Tipo de Atividade'),
                  hint: const Text('Selecione', overflow: TextOverflow.ellipsis),
                ),
                SizedBox(height: spacing.lg),
                DropdownButtonFormField<String>(
                  isExpanded: true,
                  isDense: false,
                  itemHeight: null,
                  initialValue:
                      _simNaoOptions.contains(_confirmacaoFinalController.text)
                      ? _confirmacaoFinalController.text
                      : null,
                  items: _simNaoOptions
                      .map(
                        (opt) => DropdownMenuItem<String>(
                          value: opt,
                          child: Text(opt, overflow: TextOverflow.ellipsis),
                        ),
                      )
                      .toList(),
                  onChanged: (v) {
                    setState(() {
                      _confirmacaoFinalController.text = v ?? '';
                    });
                  },
                  validator: (v) =>
                      (v == null || v.isEmpty) ? 'Obrigatório' : null,
                  decoration: _fieldDecoration(
                    context,
                    'Confirmação Final (S/N)',
                  ),
                  hint: const Text('Selecione', overflow: TextOverflow.ellipsis),
                ),
                SizedBox(height: spacing.lg),
                DropdownButtonFormField<String>(
                  isExpanded: true,
                  isDense: false,
                  itemHeight: null,
                  initialValue:
                      _simNaoOptions.contains(_sTrabRestanteController.text)
                      ? _sTrabRestanteController.text
                      : null,
                  items: _simNaoOptions
                      .map(
                        (opt) => DropdownMenuItem<String>(
                          value: opt,
                          child: Text(opt, overflow: TextOverflow.ellipsis),
                        ),
                      )
                      .toList(),
                  onChanged: (v) {
                    setState(() {
                      _sTrabRestanteController.text = v ?? '';
                    });
                  },
                  validator: (v) =>
                      (v == null || v.isEmpty) ? 'Obrigatório' : null,
                  decoration: _fieldDecoration(context, 'S Trab Restante'),
                  hint: const Text('Selecione', overflow: TextOverflow.ellipsis),
                ),
                SizedBox(height: spacing.xxl),

                const Divider(),
                SizedBox(height: spacing.lg),
                Text(
                  'Datas e Horários',
                  style: typography.sectionTitle.copyWith(
                    color: TFPrimitiveColors.navy800,
                  ),
                ),
                SizedBox(height: spacing.lg),

                _buildDateTimeGroup(
                  context: context,
                  groupTitle: 'Início da Execução',
                  dateLabel: 'Data de Início',
                  dateValue: _datInicioExec,
                  onPickDate: () => _selectDate(
                    context,
                    _datInicioExec,
                    (d) => setState(() => _datInicioExec = d),
                  ),
                  timeLabel: 'Hora de Início',
                  timeValue: _horaInicio,
                  onPickTime: () => _selectTime(
                    context,
                    _horaInicio,
                    (t) => setState(() => _horaInicio = t),
                  ),
                  stackFields: stackPairFields,
                ),

                SizedBox(height: spacing.md),

                _buildDateTimeGroup(
                  context: context,
                  groupTitle: 'Fim da Execução',
                  dateLabel: 'Data de Fim',
                  dateValue: _datFimExec,
                  onPickDate: () => _selectDate(
                    context,
                    _datFimExec,
                    (d) => setState(() => _datFimExec = d),
                  ),
                  timeLabel: 'Hora de Fim',
                  timeValue: _horaFim,
                  onPickTime: () => _selectTime(
                    context,
                    _horaFim,
                    (t) => setState(() => _horaFim = t),
                  ),
                  stackFields: stackPairFields,
                ),

                SizedBox(height: spacing.xxl),

                TextFormField(
                  controller: _textoConfirmacaoController,
                  decoration: _fieldDecoration(context, 'Texto Confirmação'),
                  maxLines: 4,
                ),
              ],
            ),
          );
        },
      ),
    );

    final actionFooter = _buildActionFooter(context, isMobile: isMobile);

    if (isMobile) {
      return Scaffold(
        backgroundColor: colors.background,
        resizeToAvoidBottomInset: true,
        appBar: AppBar(
          backgroundColor: TFPrimitiveColors.navy800,
          foregroundColor: Colors.white,
          elevation: 0,
          title: Text(
            dialogTitle,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: typography.sectionTitle.copyWith(color: Colors.white),
          ),
        ),
        body: SafeArea(
          top: false,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(child: formContent),
              actionFooter,
            ],
          ),
        ),
      );
    }

    return Dialog(
      backgroundColor: colors.surface,
      clipBehavior: Clip.antiAlias,
      insetPadding: EdgeInsets.symmetric(
        horizontal: spacing.lg,
        vertical: spacing.lg,
      ),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(TFRadius.r16),
        side: BorderSide(color: colors.borderSubtle),
      ),
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxWidth: 640,
          maxHeight: MediaQuery.sizeOf(context).height * 0.9,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _buildDesktopHeader(context, dialogTitle),
            Flexible(child: formContent),
            actionFooter,
          ],
        ),
      ),
    );
  }
}
