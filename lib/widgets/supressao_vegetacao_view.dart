// Não importar dart:io aqui: quebra Flutter Web. Leitura de arquivo via platform_file_io.
import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:share_plus/share_plus.dart';

import '../design_system/taskflow_design_system.dart';
import '../services/supressao_vegetacao_service.dart';
import '../utils/platform_file_io.dart';
import '../utils/web_download.dart';

bool _isTemaClaroExclusivo(BuildContext context) {
  final theme = Theme.of(context);
  if (theme.brightness != Brightness.light) return false;
  final colors = context.tfColors;
  final isAxia = colors.primary == TFPrimitiveColors.axiaBlue ||
      colors.background == TFPrimitiveColors.axiaOffWhite ||
      colors.textPrimary == TFPrimitiveColors.axiaNavy;
  return !isAxia;
}

class SupressaoVegetacaoView extends StatefulWidget {
  const SupressaoVegetacaoView({super.key});

  @override
  State<SupressaoVegetacaoView> createState() => _SupressaoVegetacaoViewState();
}

enum _EstadoConsultaVaos { inicial, carregando, concluida, falhou }

class _SupressaoVegetacaoViewState extends State<SupressaoVegetacaoView> {
  final _formKey = GlobalKey<FormState>();
  final _linhaController = TextEditingController();
  final _tensaoController = TextEditingController();
  final _ufController = TextEditingController();
  final _concessionariaController = TextEditingController();
  String _selectedLinhaId = '';
  String? _selectedLinhaNome;

  final _service = SupressaoVegetacaoService();
  bool _isImporting = false;
  String? _lastResult;
  List<String> _avisos = [];
  List<String> _erros = [];
  _EstadoConsultaVaos _estadoConsultaVaos = _EstadoConsultaVaos.inicial;
  int _consultaVaosAtual = 0;
  bool _importandoTabela = false;
  bool get _isLoadingTabela =>
      _importandoTabela || _estadoConsultaVaos == _EstadoConsultaVaos.carregando;
  List<Map<String, dynamic>> _vaos = [];
  List<Map<String, dynamic>> _linhas = [];
  List<String> _ltEstruturas = [];
  bool _loadingLinhas = true;
  int _selectedSection = 0; // 0 = Importar, 1 = Tabela
  String _selectedLinhaNomeTabela = '';
  int _currentPage = 0;
  final int _pageSize = 20;
  final ScrollController _tableVController = ScrollController();

  @override
  void dispose() {
    _tableVController.dispose();
    _linhaController.dispose();
    _tensaoController.dispose();
    _ufController.dispose();
    _concessionariaController.dispose();
    super.dispose();
  }

  @override
  void initState() {
    super.initState();
    _carregarLinhas();
  }

  Future<void> _carregarLinhas() async {
    try {
      final linhas = await _service.listarLinhasTransmissao();
      final lts = await _service.listarLtEstruturasDistinct();
      if (!mounted) return;
      setState(() {
        _linhas = linhas;
        _ltEstruturas = lts;
        _selectedLinhaId = '';
        _loadingLinhas = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _loadingLinhas = false;
      });
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Erro ao carregar linhas: $e'),
          backgroundColor: Colors.red,
        ),
      );
    }
  }

  Future<void> _carregarVaos() async {
    if (!mounted) return;
    final consulta = ++_consultaVaosAtual;
    setState(() {
      _estadoConsultaVaos = _EstadoConsultaVaos.carregando;
    });
    try {
      final dados = await _service.listarMapeamentoCompleto(
        ltNome: _selectedLinhaNomeTabela,
        limit: null, // sem limite para trazer todos da LT
      );
      if (!mounted || consulta != _consultaVaosAtual) return;
      setState(() {
        _vaos = dados;
        _estadoConsultaVaos = _EstadoConsultaVaos.concluida;
        _currentPage = 0;
      });
    } catch (_) {
      if (!mounted || consulta != _consultaVaosAtual) return;
      setState(() {
        _vaos = [];
        _estadoConsultaVaos = _EstadoConsultaVaos.falhou;
      });
    }
  }

  String? _nomeDaLinhaPorId(String? id) {
    if (id == null || id.isEmpty) return null;
    final match = _linhas.where((l) => l['id'] == id);
    if (match.isEmpty) return null;
    return match.first['nome'] as String?;
  }

  /// Exporta vãos para XLSX. Web: download via Blob URL (Safari/iOS compatível).
  /// Mobile/desktop: compartilha via share_plus (Salvar em arquivos / enviar).
  Future<void> _exportarXlsx() async {
    if (_vaos.isEmpty) return;
    const mime =
        'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet';
    try {
      final bytes = await _service.exportarXlsx(_vaos);
      final linhaLabel = _selectedLinhaNomeTabela.trim().isEmpty
          ? 'todas'
          : _selectedLinhaNomeTabela
                .replaceAll(RegExp(r'[^\w\s-]'), '_')
                .replaceAll(RegExp(r'\s+'), '_');
      final filename =
          'supressao_vegetacao_${linhaLabel}_${DateTime.now().millisecondsSinceEpoch}.xlsx';

      if (kDebugMode) {
        // ignore: avoid_print
        print('Exportar XLSX: $filename, ${bytes.length} bytes');
      }

      if (kIsWeb) {
        try {
          downloadBytesWeb(bytes, filename, mime);
          if (mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(
                content: Text('Exportado: $filename (${bytes.length} bytes)'),
                backgroundColor: Colors.green,
              ),
            );
          }
        } catch (e) {
          if (kDebugMode) {
            // ignore: avoid_print
            print('downloadBytesWeb falhou: $e');
          }
          if (mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(
                content: Text(
                  'Falha no download. Tente outro navegador ou salve pelo menu do navegador.',
                ),
                backgroundColor: Colors.orange,
              ),
            );
          }
        }
      } else {
        try {
          final xFile = XFile.fromData(bytes, name: filename, mimeType: mime);
          await Share.shareXFiles([
            xFile,
          ], text: 'Supressão de vegetação - $linhaLabel');
          if (mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(
                content: Text(
                  'Compartilhar: $filename (${bytes.length} bytes)',
                ),
                backgroundColor: Colors.green,
              ),
            );
          }
        } catch (e) {
          if (mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(
                content: Text(
                  'Exportação indisponível neste dispositivo. Use a versão web para baixar o arquivo.',
                ),
                backgroundColor: Colors.orange,
              ),
            );
          }
        }
      }
    } catch (e, st) {
      if (kDebugMode) {
        // ignore: avoid_print
        print('Erro ao exportar XLSX: $e\n$st');
      }
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              'Erro ao exportar: ${e.toString().length > 80 ? 'falha ao gerar planilha.' : e}',
            ),
            backgroundColor: Colors.red,
          ),
        );
      }
    }
  }

  Future<void> _importarDaTabela() async {
    final linhaSelecionada = _selectedLinhaNomeTabela;
    setState(() => _importandoTabela = true);
    try {
      // withData: true para Web / desktop funcionar perfeitamente
      FilePickerResult? result = await FilePicker.platform.pickFiles(
        type: FileType.custom,
        allowedExtensions: ['xlsx'],
        withData: true,
      );

      if (!mounted || result == null || result.files.isEmpty) return;

      final file = result.files.single;
      final bytes = await readFileBytes(file);
      if (!mounted) return;
      if (bytes == null || bytes.isEmpty) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'Arquivo vazio ou não foi possível ler. Tente novamente.',
            ),
            backgroundColor: Colors.red,
          ),
        );
        return;
      }

      final res = await _service.importarXlsx(
        bytes: bytes,
        filename: file.name,
        linhaNome: linhaSelecionada,
      );

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              'Importação concluída: ${res.linhasProcessadas} linhas lidas, ${res.registrosUpsertados} registros atualizados.',
            ),
            backgroundColor: Colors.green,
          ),
        );
      }

      // Recarrega a view
      if (mounted) {
        await _carregarLinhas();
        await _carregarVaos();
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Erro na importação: $e'),
            backgroundColor: Colors.red,
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _importandoTabela = false);
    }
  }

  Future<void> _importar() async {
    if (!_formKey.currentState!.validate()) return;

    try {
      setState(() {
        _isImporting = true;
        _lastResult = null;
        _avisos = [];
        _erros = [];
      });

      // withData: true para ter PlatformFile.bytes em todas as plataformas (evita dart:io na view).
      FilePickerResult? result = await FilePicker.platform.pickFiles(
        type: FileType.custom,
        allowedExtensions: ['xlsx'],
        withData: true,
      );

      if (result == null || result.files.isEmpty) {
        setState(() {
          _isImporting = false;
        });
        return;
      }

      final file = result.files.single;
      final bytes = await readFileBytes(file);
      if (bytes == null || bytes.isEmpty) {
        setState(() {
          _isImporting = false;
        });
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text(
                'Arquivo vazio ou não foi possível ler. Tente novamente com withData.',
              ),
              backgroundColor: Colors.red,
            ),
          );
        }
        return;
      }

      final res = await _service.importarXlsx(
        bytes: bytes,
        filename: file.name,
        linhaNome: _selectedLinhaNome ?? _linhaController.text.trim(),
        tensaoKv: _tensaoController.text.trim().isEmpty
            ? null
            : _tensaoController.text.trim(),
        uf: _ufController.text.trim().isEmpty
            ? null
            : _ufController.text.trim(),
        concessionaria: _concessionariaController.text.trim().isEmpty
            ? null
            : _concessionariaController.text.trim(),
      );

      setState(() {
        _isImporting = false;
        _lastResult =
            'Processadas: ${res.linhasProcessadas}, Upsertadas: ${res.registrosUpsertados}';
        _avisos = res.avisos;
        _erros = res.erros;
      });

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(_lastResult ?? 'Importação finalizada.'),
            backgroundColor: Colors.green,
          ),
        );
      }
    } catch (e) {
      setState(() {
        _isImporting = false;
        _erros = [e.toString()];
      });
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Erro na importação: $e'),
            backgroundColor: Colors.red,
          ),
        );
      }
    }
  }

  Future<void> _handleEditVao(Map<String, dynamic> vao) async {
    final updated = await showDialog<Map<String, dynamic>>(
      context: context,
      builder: (context) => _EditarVaoDialog(vao: vao),
    );
    if (updated != null && updated.isNotEmpty) {
      try {
        final vaoId = vao['vao_id'] as String?;
        if (vaoId != null) {
          await _service.atualizarVao(vaoId, updated);
        } else {
          final ltNome =
              ((vao['lt'] as String?) ?? _selectedLinhaNomeTabela).trim();
          final est =
              (((updated['est_codigo'] as String?) ??
                      (vao['est_codigo'] as String?) ??
                      ''))
                  .trim();
          if (ltNome.isEmpty || est.isEmpty) {
            throw Exception(
              'Não foi possível localizar linha ou est_codigo para criar o mapeamento.',
            );
          }
          final linhaId = await _service.obterOuCriarLinhaPorNome(nome: ltNome);
          await _service.upsertVaoComLinha(
            linhaId: linhaId,
            estCodigo: est,
            dados: updated,
          );
        }
        await _carregarVaos();
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Vão atualizado com sucesso'),
              backgroundColor: Colors.green,
            ),
          );
        }
      } catch (e) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('Erro ao salvar: $e'),
              backgroundColor: Colors.red,
            ),
          );
        }
      }
    }
  }

  Future<void> _handleQuickEditVao(
    Map<String, dynamic> vao,
    String field,
    dynamic value,
  ) async {
    final vaoId = vao['vao_id'] as String?;
    final ltNome =
        ((vao['linhas_transmissao']?['nome'] as String?) ??
                (vao['lt'] as String?) ??
                _selectedLinhaNomeTabela)
            .trim();
    final est = (vao['est_codigo'] as String?)?.trim() ?? '';
    if (ltNome.isEmpty || est.isEmpty) return;
    try {
      if (vaoId != null) {
        await _service.atualizarVao(vaoId, {field: value});
      } else {
        final linhaId = await _service.obterOuCriarLinhaPorNome(nome: ltNome);
        await _service.upsertVaoComLinha(
          linhaId: linhaId,
          estCodigo: est,
          dados: {field: value},
        );
      }
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Campo atualizado'),
            backgroundColor: Colors.green,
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

  void _handleViewVao(Map<String, dynamic> vao) {
    showDialog(
      context: context,
      builder: (context) => _VerVaoDialog(vao: vao),
    );
  }

  List<String> _buildLinhaFilterOptions() {
    final Set<String> opts = {
      '',
      ..._linhas.map((l) => (l['nome'] as String?)?.trim() ?? ''),
      ..._ltEstruturas.map((lt) => lt.trim()),
    };
    return opts.where((e) => e.isNotEmpty || e == '').toList()..sort();
  }

  InputDecoration _claroInputDecoration(
    BuildContext context, {
    required String labelText,
    bool isDense = false,
  }) {
    final colors = context.tfColors;
    final typography = context.tfTypography;
    final radius = context.tfRadius;

    return InputDecoration(
      labelText: labelText,
      isDense: isDense,
      filled: true,
      fillColor: colors.surface,
      labelStyle: typography.bodyMedium.copyWith(color: colors.textSecondary),
      floatingLabelStyle: typography.labelMedium.copyWith(
        color: colors.primary,
        fontWeight: FontWeight.w600,
      ),
      border: OutlineInputBorder(
        borderRadius: radius.borderSm,
        borderSide: BorderSide(color: colors.borderDefault),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: radius.borderSm,
        borderSide: BorderSide(color: colors.borderDefault),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: radius.borderSm,
        borderSide: BorderSide(color: colors.borderFocus, width: 1.5),
      ),
      errorBorder: OutlineInputBorder(
        borderRadius: radius.borderSm,
        borderSide: BorderSide(color: colors.danger),
      ),
      focusedErrorBorder: OutlineInputBorder(
        borderRadius: radius.borderSm,
        borderSide: BorderSide(color: colors.danger, width: 1.5),
      ),
    );
  }

  Widget _buildSectionChip(
    BuildContext context, {
    required String label,
    required bool selected,
    required bool isClaro,
    required VoidCallback onTap,
  }) {
    if (!isClaro) {
      return ChoiceChip(
        label: Text(label),
        selected: selected,
        onSelected: (_) => onTap(),
      );
    }
    final colors = context.tfColors;
    final typography = context.tfTypography;
    final radius = context.tfRadius;
    return ChoiceChip(
      label: Text(
        label,
        style: typography.labelMedium.copyWith(
          color: selected ? colors.primaryForeground : colors.textPrimary,
          fontWeight: FontWeight.w600,
        ),
      ),
      selected: selected,
      selectedColor: colors.primary,
      backgroundColor: colors.surface,
      checkmarkColor: colors.primaryForeground,
      side: BorderSide(
        color: selected ? colors.primary : colors.borderDefault,
      ),
      shape: RoundedRectangleBorder(borderRadius: radius.borderSm),
      onSelected: (_) => onTap(),
    );
  }

  Widget _buildCardFrame(
    BuildContext context, {
    required bool isClaro,
    required EdgeInsetsGeometry padding,
    required Widget child,
  }) {
    if (!isClaro) {
      return Card(
        elevation: 2,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        child: Padding(padding: padding, child: child),
      );
    }
    final colors = context.tfColors;
    final radius = context.tfRadius;
    return Card(
      elevation: 0,
      color: colors.surface,
      surfaceTintColor: Colors.transparent,
      margin: EdgeInsets.zero,
      shape: RoundedRectangleBorder(
        borderRadius: radius.borderMd,
        side: BorderSide(color: colors.borderSubtle),
      ),
      child: Padding(padding: padding, child: child),
    );
  }

  Widget _buildClaroIconBadge(BuildContext context, IconData icon, double size) {
    final colors = context.tfColors;
    final spacing = context.tfSpacing;
    final radius = context.tfRadius;
    return Container(
      padding: EdgeInsets.all(spacing.sm),
      decoration: BoxDecoration(
        color: colors.infoBackground,
        borderRadius: radius.borderSm,
        border: Border.all(color: colors.borderSubtle),
      ),
      child: Icon(icon, size: size, color: colors.primary),
    );
  }

  Widget _buildClaroBanner(
    BuildContext context, {
    required Color background,
    required Color borderColor,
    required Widget child,
  }) {
    final spacing = context.tfSpacing;
    final radius = context.tfRadius;
    return Container(
      width: double.infinity,
      padding: EdgeInsets.all(spacing.md),
      decoration: BoxDecoration(
        color: background,
        borderRadius: radius.borderSm,
        border: Border.all(color: borderColor),
      ),
      child: child,
    );
  }

  @override
  Widget build(BuildContext context) {
    final isClaro = _isTemaClaroExclusivo(context);
    final colors = context.tfColors;
    final spacing = context.tfSpacing;
    final screenWidth = MediaQuery.sizeOf(context).width;
    final textScale = MediaQuery.textScalerOf(context).scale(1.0);
    final isCompact = screenWidth < TFBreakpoints.sm;

    return Scaffold(
      backgroundColor: isClaro ? colors.background : null,
      appBar: AppBar(
        title: Text(
          'Supressão de Vegetação',
          maxLines: isClaro ? 1 : null,
          overflow: isClaro ? TextOverflow.ellipsis : null,
        ),
      ),
      body: SingleChildScrollView(
        padding: EdgeInsets.all(
          isClaro ? (isCompact ? spacing.md : spacing.lg) : 16.0,
        ),
        child: Form(
          key: _formKey,
          child: Column(
            crossAxisAlignment:
                isClaro ? CrossAxisAlignment.stretch : CrossAxisAlignment.start,
            children: [
              Wrap(
                spacing: isClaro ? spacing.sm : 8,
                runSpacing: isClaro ? spacing.sm : 8,
                children: [
                  _buildSectionChip(
                    context,
                    label: 'Importar',
                    selected: _selectedSection == 0,
                    isClaro: isClaro,
                    onTap: () => setState(() => _selectedSection = 0),
                  ),
                  _buildSectionChip(
                    context,
                    label: 'Tabela',
                    selected: _selectedSection == 1,
                    isClaro: isClaro,
                    onTap: () => setState(() => _selectedSection = 1),
                  ),
                ],
              ),
              SizedBox(height: isClaro ? spacing.md : 12),
              if (_selectedSection == 0)
                _buildImportCard(
                  context,
                  isClaro: isClaro,
                  isCompact: isCompact,
                  textScale: textScale,
                )
              else
                _buildTabelaCard(
                  context,
                  isClaro: isClaro,
                  isCompact: isCompact,
                  textScale: textScale,
                ),
            ],
          ),
        ),
      ),
    );
  }

  String? _validateLinhaObrigatoria(String? _) {
    if (_selectedLinhaId.isEmpty && _linhaController.text.trim().isEmpty) {
      return 'Selecione ou informe o nome da linha';
    }
    return null;
  }

  Widget _buildImportCard(
    BuildContext context, {
    required bool isClaro,
    required bool isCompact,
    required double textScale,
  }) {
    final colors = context.tfColors;
    final typography = context.tfTypography;
    final spacing = context.tfSpacing;
    final radius = context.tfRadius;

    final hasSelectedLinha = _linhas.any((l) => l['id'] == _selectedLinhaId);
    final selectedLinhaValue = isClaro
        ? ((_selectedLinhaId.isNotEmpty && hasSelectedLinha)
            ? _selectedLinhaId
            : null)
        : (_selectedLinhaId.isEmpty ? null : _selectedLinhaId);

    InputDecoration fieldDecoration(String labelText) => isClaro
        ? _claroInputDecoration(context, labelText: labelText)
        : InputDecoration(
            labelText: labelText,
            border: const OutlineInputBorder(),
          );

    final tensaoField = TextFormField(
      controller: _tensaoController,
      decoration: fieldDecoration('Tensão (kV) opcional'),
      keyboardType: TextInputType.number,
    );
    final ufField = TextFormField(
      controller: _ufController,
      decoration: fieldDecoration('UF (opcional)'),
    );
    final concessionariaField = TextFormField(
      controller: _concessionariaController,
      decoration: fieldDecoration('Concessionária (opcional)'),
    );

    final linhaDropdown = _loadingLinhas
        ? (isClaro
            ? LinearProgressIndicator(
                color: colors.primary,
                backgroundColor: colors.surfaceSecondary,
              )
            : const LinearProgressIndicator())
        : DropdownButtonFormField<String>(
            initialValue: selectedLinhaValue,
            isExpanded: isClaro,
            isDense: !isClaro,
            itemHeight: isClaro ? null : kMinInteractiveDimension,
            dropdownColor: isClaro ? colors.surfaceElevated : null,
            decoration: fieldDecoration('Linha de Transmissão *'),
            selectedItemBuilder: isClaro
                ? (context) => _linhas
                    .map(
                      (linha) => Align(
                        alignment: AlignmentDirectional.centerStart,
                        child: Text(
                          linha['nome'] as String? ?? '',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          softWrap: false,
                          style: typography.bodyMedium.copyWith(
                            color: colors.textPrimary,
                          ),
                        ),
                      ),
                    )
                    .toList()
                : null,
            items: _linhas
                .map(
                  (linha) => DropdownMenuItem<String>(
                    value: linha['id'] as String,
                    child: Text(
                      linha['nome'] as String? ?? '',
                      maxLines: isClaro ? 2 : null,
                      overflow: isClaro ? TextOverflow.ellipsis : null,
                      style: isClaro
                          ? typography.bodyMedium.copyWith(
                              color: colors.textPrimary,
                            )
                          : null,
                    ),
                  ),
                )
                .toList(),
            onChanged: (val) {
              setState(() {
                _selectedLinhaId = val ?? '';
                _selectedLinhaNome = _nomeDaLinhaPorId(val);
              });
            },
            validator: _validateLinhaObrigatoria,
          );

    final importButton = FilledButton.icon(
      onPressed: _isImporting ? null : _importar,
      style: isClaro
          ? FilledButton.styleFrom(
              backgroundColor: colors.primary,
              foregroundColor: colors.primaryForeground,
              disabledBackgroundColor: colors.disabled,
              disabledForegroundColor: colors.textDisabled,
              minimumSize: const Size(0, 44),
              padding: EdgeInsets.symmetric(
                horizontal: spacing.lg,
                vertical: spacing.md,
              ),
              shape: RoundedRectangleBorder(borderRadius: radius.borderSm),
            )
          : null,
      icon: Icon(Icons.cloud_upload, size: isClaro ? 18 : null),
      label: Text(
        _isImporting ? 'Importando...' : 'Selecionar e importar XLSX',
        softWrap: isClaro ? true : null,
      ),
    );

    return _buildCardFrame(
      context,
      isClaro: isClaro,
      padding: EdgeInsets.all(
        isClaro ? (isCompact ? spacing.md : spacing.lg) : 16.0,
      ),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final stackOptionalFields =
              isClaro && (constraints.maxWidth < 560 || textScale >= 1.35);

          return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (isClaro) ...[
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _buildClaroIconBadge(context, Icons.upload_file, 20),
                    SizedBox(width: spacing.md),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            'Importar mapeamento (XLSX)',
                            style: typography.sectionTitle.copyWith(
                              color: colors.textPrimary,
                              fontWeight: FontWeight.w700,
                            ),
                            softWrap: true,
                          ),
                          SizedBox(height: spacing.xxs),
                          Text(
                            'Selecione a linha de transmissão e importe a planilha de vãos.',
                            style: typography.bodySmall.copyWith(
                              color: colors.textSecondary,
                            ),
                            softWrap: true,
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                Divider(height: spacing.xl, color: colors.borderSubtle),
              ] else ...[
                Row(
                  children: const [
                    Icon(Icons.upload_file, size: 20),
                    SizedBox(width: 8),
                    Text(
                      'Importar mapeamento (XLSX)',
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
              ],
              linhaDropdown,
              SizedBox(height: isClaro ? spacing.md : 8),
              TextFormField(
                controller: _linhaController,
                decoration: fieldDecoration(
                  'Nome da Linha (customizar, opcional)',
                ),
                validator: _validateLinhaObrigatoria,
              ),
              SizedBox(height: isClaro ? spacing.md : 12),
              if (stackOptionalFields) ...[
                tensaoField,
                SizedBox(height: spacing.md),
                ufField,
                SizedBox(height: spacing.md),
                concessionariaField,
              ] else
                Row(
                  crossAxisAlignment: isClaro
                      ? CrossAxisAlignment.start
                      : CrossAxisAlignment.center,
                  children: [
                    Expanded(child: tensaoField),
                    SizedBox(width: isClaro ? spacing.md : 12),
                    Expanded(child: ufField),
                    SizedBox(width: isClaro ? spacing.md : 12),
                    Expanded(child: concessionariaField),
                  ],
                ),
              SizedBox(height: isClaro ? spacing.lg : 16),
              if (isClaro)
                ConstrainedBox(
                  constraints: BoxConstraints(maxWidth: constraints.maxWidth),
                  child: importButton,
                )
              else ...[
                importButton,
                const SizedBox(height: 12),
              ],
              if (_lastResult != null) ...[
                if (isClaro) ...[
                  SizedBox(height: spacing.md),
                  _buildClaroBanner(
                    context,
                    background: colors.successBackground,
                    borderColor: colors.success.withValues(alpha: 0.35),
                    child: Text(
                      _lastResult!,
                      style: typography.bodyMedium.copyWith(
                        fontWeight: FontWeight.w700,
                        color: colors.textPrimary,
                      ),
                      softWrap: true,
                    ),
                  ),
                ] else
                  Text(
                    _lastResult!,
                    style: const TextStyle(fontWeight: FontWeight.bold),
                  ),
              ],
              if (_avisos.isNotEmpty) ...[
                SizedBox(height: isClaro ? spacing.sm : 8),
                if (isClaro)
                  _buildClaroBanner(
                    context,
                    background: colors.warningBackground,
                    borderColor: colors.warning.withValues(alpha: 0.35),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Avisos:',
                          style: typography.labelMedium.copyWith(
                            fontWeight: FontWeight.w700,
                            color: colors.textPrimary,
                          ),
                        ),
                        SizedBox(height: spacing.xs),
                        ..._avisos.map(
                          (a) => Text(
                            '- $a',
                            style: typography.bodySmall.copyWith(
                              color: colors.textPrimary,
                            ),
                            softWrap: true,
                          ),
                        ),
                      ],
                    ),
                  )
                else ...[
                  const Text(
                    'Avisos:',
                    style: TextStyle(fontWeight: FontWeight.bold),
                  ),
                  ..._avisos.map((a) => Text('- $a')),
                ],
              ],
              if (_erros.isNotEmpty) ...[
                SizedBox(height: isClaro ? spacing.sm : 8),
                if (isClaro)
                  _buildClaroBanner(
                    context,
                    background: colors.dangerBackground,
                    borderColor: colors.danger.withValues(alpha: 0.35),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Erros:',
                          style: typography.labelMedium.copyWith(
                            fontWeight: FontWeight.w700,
                            color: colors.danger,
                          ),
                        ),
                        SizedBox(height: spacing.xs),
                        ..._erros.map(
                          (e) => Text(
                            '- $e',
                            style: typography.bodySmall.copyWith(
                              color: colors.danger,
                            ),
                            softWrap: true,
                          ),
                        ),
                      ],
                    ),
                  )
                else ...[
                  const Text(
                    'Erros:',
                    style: TextStyle(
                      fontWeight: FontWeight.bold,
                      color: Colors.red,
                    ),
                  ),
                  ..._erros.map(
                    (e) =>
                        Text('- $e', style: const TextStyle(color: Colors.red)),
                  ),
                ],
              ],
            ],
          );
        },
      ),
    );
  }

  Widget _buildTabelaCard(
    BuildContext context, {
    required bool isClaro,
    required bool isCompact,
    required double textScale,
  }) {
    final colors = context.tfColors;
    final typography = context.tfTypography;
    final spacing = context.tfSpacing;
    final radius = context.tfRadius;

    final primaryButtonStyle = isClaro
        ? FilledButton.styleFrom(
            backgroundColor: colors.primary,
            foregroundColor: colors.primaryForeground,
            disabledBackgroundColor: colors.disabled,
            disabledForegroundColor: colors.textDisabled,
            minimumSize: const Size(0, 40),
            padding: EdgeInsets.symmetric(
              horizontal: spacing.md,
              vertical: spacing.sm,
            ),
            shape: RoundedRectangleBorder(borderRadius: radius.borderSm),
          )
        : null;

    final secondaryButtonStyle = isClaro
        ? FilledButton.styleFrom(
            backgroundColor: colors.surfaceSecondary,
            foregroundColor: colors.textPrimary,
            disabledBackgroundColor: colors.disabled,
            disabledForegroundColor: colors.textDisabled,
            side: BorderSide(color: colors.borderDefault),
            minimumSize: const Size(0, 40),
            padding: EdgeInsets.symmetric(
              horizontal: spacing.md,
              vertical: spacing.sm,
            ),
            shape: RoundedRectangleBorder(borderRadius: radius.borderSm),
          )
        : null;

    final actionsWrap = Wrap(
      spacing: isClaro ? spacing.sm : 8,
      runSpacing: isClaro ? spacing.sm : 8,
      children: [
        FilledButton.icon(
          onPressed: _isLoadingTabela ? null : _carregarVaos,
          style: primaryButtonStyle,
          icon: Icon(Icons.refresh, size: isClaro ? 18 : null),
          label: Text(
            _estadoConsultaVaos == _EstadoConsultaVaos.carregando
                ? 'Carregando...'
                : 'Atualizar',
            softWrap: isClaro ? true : null,
          ),
        ),
        FilledButton.icon(
          onPressed: _isLoadingTabela ? null : _importarDaTabela,
          style: secondaryButtonStyle,
          icon: Icon(Icons.upload_file, size: isClaro ? 18 : null),
          label: Text('Importar XLSX', softWrap: isClaro ? true : null),
        ),
        FilledButton.icon(
          onPressed: (_vaos.isEmpty || _isLoadingTabela) ? null : _exportarXlsx,
          style: secondaryButtonStyle,
          icon: Icon(Icons.download, size: isClaro ? 18 : null),
          label: Text('Exportar XLSX', softWrap: isClaro ? true : null),
        ),
      ],
    );

    final filterField = _loadingLinhas
        ? (isClaro
            ? LinearProgressIndicator(
                color: colors.primary,
                backgroundColor: colors.surfaceSecondary,
              )
            : const LinearProgressIndicator())
        : Builder(
            builder: (context) {
              final linhaOptions = _buildLinhaFilterOptions();
              final dropdownValue =
                  linhaOptions.contains(_selectedLinhaNomeTabela)
                      ? _selectedLinhaNomeTabela
                      : '';
              return DropdownButtonFormField<String>(
                initialValue: dropdownValue,
                isExpanded: isClaro,
                isDense: !isClaro,
                itemHeight: isClaro ? null : kMinInteractiveDimension,
                dropdownColor: isClaro ? colors.surfaceElevated : null,
                decoration: isClaro
                    ? _claroInputDecoration(
                        context,
                        labelText: 'Filtrar por linha',
                      )
                    : const InputDecoration(
                        labelText: 'Filtrar por linha',
                        border: OutlineInputBorder(),
                        isDense: true,
                      ),
                selectedItemBuilder: isClaro
                    ? (context) => linhaOptions
                        .map(
                          (opt) => Align(
                            alignment: AlignmentDirectional.centerStart,
                            child: Text(
                              opt.isEmpty ? 'Todas as linhas' : opt,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              softWrap: false,
                              style: typography.bodyMedium.copyWith(
                                color: colors.textPrimary,
                              ),
                            ),
                          ),
                        )
                        .toList()
                    : null,
                items: linhaOptions
                    .map(
                      (opt) => DropdownMenuItem<String>(
                        value: opt,
                        child: Text(
                          opt.isEmpty ? 'Todas as linhas' : opt,
                          maxLines: isClaro ? 2 : null,
                          overflow: isClaro ? TextOverflow.ellipsis : null,
                          style: isClaro
                              ? typography.bodyMedium.copyWith(
                                  color: colors.textPrimary,
                                )
                              : null,
                        ),
                      ),
                    )
                    .toList(),
                onChanged: _importandoTabela
                    ? null
                    : (val) {
                        _selectedLinhaNomeTabela = val ?? '';
                        _carregarVaos();
                      },
              );
            },
          );

    return _buildCardFrame(
      context,
      isClaro: isClaro,
      padding: EdgeInsets.all(
        isClaro ? (isCompact ? spacing.md : spacing.lg) : 12.0,
      ),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final useSingleRowHeader =
              constraints.maxWidth >= 860 && textScale < 1.25;

          return Column(
            crossAxisAlignment:
                isClaro ? CrossAxisAlignment.stretch : CrossAxisAlignment.start,
            children: [
              if (isClaro) ...[
                Builder(
                  builder: (context) {
                    final titleBlock = Row(
                      crossAxisAlignment: CrossAxisAlignment.center,
                      children: [
                        _buildClaroIconBadge(context, Icons.table_chart, 18),
                        SizedBox(width: spacing.sm),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(
                                'Vãos importados (todos da linha)',
                                style: typography.sectionTitle.copyWith(
                                  color: colors.textPrimary,
                                  fontWeight: FontWeight.w700,
                                ),
                                softWrap: true,
                              ),
                              if (_estadoConsultaVaos ==
                                      _EstadoConsultaVaos.concluida &&
                                  _vaos.isNotEmpty)
                                Text(
                                  '${_vaos.length} ${_vaos.length == 1 ? 'vão carregado' : 'vãos carregados'}',
                                  style: typography.caption.copyWith(
                                    color: colors.textSecondary,
                                  ),
                                  softWrap: true,
                                ),
                            ],
                          ),
                        ),
                      ],
                    );
                    if (useSingleRowHeader) {
                      return Row(
                        crossAxisAlignment: CrossAxisAlignment.center,
                        children: [
                          Expanded(child: titleBlock),
                          SizedBox(width: spacing.md),
                          actionsWrap,
                        ],
                      );
                    }
                    return Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        titleBlock,
                        SizedBox(height: spacing.md),
                        actionsWrap,
                      ],
                    );
                  },
                ),
                SizedBox(height: spacing.md),
                Container(
                  padding: EdgeInsets.all(isCompact ? spacing.sm : spacing.md),
                  decoration: BoxDecoration(
                    color: colors.background,
                    borderRadius: radius.borderSm,
                    border: Border.all(color: colors.borderSubtle),
                  ),
                  child: filterField,
                ),
              ] else ...[
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  alignment: WrapAlignment.spaceBetween,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: const [
                        Icon(Icons.table_chart, size: 20),
                        SizedBox(width: 8),
                        Text(
                          'Vãos importados (todos da linha)',
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ],
                    ),
                    actionsWrap,
                  ],
                ),
                const SizedBox(height: 12),
                filterField,
              ],
              SizedBox(height: isClaro ? spacing.md : 12),
              if (_estadoConsultaVaos == _EstadoConsultaVaos.carregando)
                const TFLoading(message: 'Carregando vãos...')
              else if (_importandoTabela)
                const TFLoading(message: 'Importando planilha...')
              else if (_estadoConsultaVaos == _EstadoConsultaVaos.inicial)
                const TFEmptyState(
                  icon: Icons.table_rows_outlined,
                  title: 'Vãos ainda não carregados',
                  description:
                      'Selecione uma linha ou clique em Atualizar para carregar os vãos.',
                )
              else if (_estadoConsultaVaos == _EstadoConsultaVaos.falhou)
                TFEmptyState(
                  icon: Icons.error_outline,
                  title: 'Não foi possível carregar os vãos',
                  description: 'Tente novamente para consultar a linha selecionada.',
                  action: OutlinedButton(
                    onPressed: _carregarVaos,
                    child: const Text('Tentar novamente'),
                  ),
                )
              else
                _VaosTable(
                  vaos: _vaos,
                  pageSize: _pageSize,
                  currentPage: _currentPage,
                  onPageChanged: (p) => setState(() => _currentPage = p),
                  vController: _tableVController,
                  onEdit: _handleEditVao,
                  onQuickEdit: _handleQuickEditVao,
                  onView: _handleViewVao,
                ),
            ],
          );
        },
      ),
    );
  }
}

class _VaosTable extends StatefulWidget {
  final List<Map<String, dynamic>> vaos;
  final int pageSize;
  final int currentPage;
  final void Function(int page) onPageChanged;
  final ScrollController vController;
  final Future<void> Function(Map<String, dynamic> vao) onEdit;
  final void Function(Map<String, dynamic> vao) onView;
  final Future<void> Function(
    Map<String, dynamic> vao,
    String field,
    dynamic value,
  )?
  onQuickEdit;
  const _VaosTable({
    required this.vaos,
    required this.pageSize,
    required this.currentPage,
    required this.onPageChanged,
    required this.vController,
    required this.onEdit,
    required this.onView,
    this.onQuickEdit,
  });

  @override
  State<_VaosTable> createState() => _VaosTableState();
}

class _VaosTableState extends State<_VaosTable> {
  final ScrollController _leftV = ScrollController();
  final ScrollController _rightV = ScrollController();
  final ScrollController _horizontalScroll = ScrollController();
  final TextEditingController _inlineController = TextEditingController();
  // Visibilidade dos grupos de colunas (cabeçalho único com 2+ colunas)
  bool _mapMecVisible = true;
  bool _mapManVisible = true;
  bool _execMecVisible = true;
  bool _execManVisible = true;
  bool _execucaoMecVisible = true;
  bool _execucaoManVisible = true;

  /// Bloco fixo (VÃO): 110/140/80/90/90; área rolável 60% (90 por coluna).
  static const double _widthRight = 90.0;
  static final Map<String, double> _colWidths = {
    '__actions__': 110.0,
    'linhas_transmissao.nome': 140.0,
    'est_codigo': 80.0,
    'vao_frente_m': 90.0,
    'vao_largura_m': 90.0,
  };
  double _colWidth(String key) => _colWidths[key] ?? _widthRight;

  /// Fonte menor nas células de data para caber na coluna
  static const double _dateCellFontSize = 10.0;

  /// Altura fixa das linhas do body para evitar células com tamanhos diferentes
  static const double bodyRowHeight = 52.0;

  final Set<String> _editableKeys = {
    'est_codigo',
    'vao_frente_m',
    'vao_largura_m',
    'map_mec_extensao_m',
    'map_mec_largura_m',
    'map_data',
    'map_man_extensao_m',
    'map_man_largura_m',
    'exec_mec_extensao_m',
    'exec_mec_largura_m',
    'exec_mec_data',
    'execucao_mec_data_inicio',
    'execucao_mec_data_fim',
    'execucao_man_data_inicio',
    'execucao_man_data_fim',
    'exec_man_extensao_m',
    'exec_man_largura_m',
    'exec_man_data',
    'vao_data_conclusao',
    'numeracao_ggt',
    'mapeamento_ggt',
    'codigo_ggt_execucao',
    'descricao_servicos',
    'prioridade',
    'conferencia_vao',
    'pend_manual',
    'pend_mecanizado',
    'pend_seletivo',
    'pend_manual_extra',
    'pend_mecanizado_extra',
    'pend_seletivo_extra',
    'pendencias_execucao',
  };
  String? _editingRowKey;
  String? _editingField;

  String _rowKey(Map<String, dynamic> row) {
    final id = row['vao_id']?.toString();
    if (id != null && id.isNotEmpty) return id;
    final lt = (row['linhas_transmissao']?['nome'] ?? row['lt'] ?? '')
        .toString();
    final est = (row['est_codigo'] ?? '').toString();
    return '$lt::$est';
  }

  @override
  void initState() {
    super.initState();
    _leftV.addListener(_syncRight);
    _rightV.addListener(_syncLeft);
  }

  static const List<Map<String, String>> _allColumns = <Map<String, String>>[
    {'key': 'linhas_transmissao.nome', 'label': 'Linha'},
    {'key': 'est_codigo', 'label': 'EST.'},
    {'key': 'vao_frente_m', 'label': 'Extensão'},
    {'key': 'vao_largura_m', 'label': 'Largura'},
    {'key': 'map_mec_extensao_m', 'label': 'Extensão'},
    {'key': 'map_mec_largura_m', 'label': 'Largura'},
    {'key': 'map_man_extensao_m', 'label': 'Extensão'},
    {'key': 'map_man_largura_m', 'label': 'Largura'},
    {'key': 'map_data', 'label': 'Data'},
    {'key': 'execucao_mec_data_inicio', 'label': 'Data Início'},
    {'key': 'execucao_mec_data_fim', 'label': 'Data Fim'},
    {'key': 'execucao_man_data_inicio', 'label': 'Data Início'},
    {'key': 'execucao_man_data_fim', 'label': 'Data Fim'},
    {'key': 'exec_mec_extensao_m', 'label': 'Extensão'},
    {'key': 'exec_mec_largura_m', 'label': 'Largura'},
    {'key': 'exec_mec_data', 'label': 'Data'},
    {'key': 'exec_man_extensao_m', 'label': 'Extensão'},
    {'key': 'exec_man_largura_m', 'label': 'Largura'},
    {'key': 'exec_man_data', 'label': 'Data'},
    {'key': 'vao_data_conclusao', 'label': 'Conclusão Vão'},
    {'key': 'roco_concluido', 'label': 'Roço Concluído'},
    {'key': 'numeracao_ggt', 'label': 'Numeração GGT'},
    {'key': 'mapeamento_ggt', 'label': 'Mapeamento GGT'},
    {'key': 'codigo_ggt_execucao', 'label': 'Código GGT Execução'},
    {'key': 'descricao_servicos', 'label': 'Descrição Serviços'},
    {'key': 'prioridade', 'label': 'Prioridade'},
    {'key': 'conferencia_vao', 'label': 'Conf. Vão'},
    {'key': 'pend_manual', 'label': 'Pend. Manual'},
    {'key': 'pend_mecanizado', 'label': 'Pend. Mecanizado'},
    {'key': 'pend_seletivo', 'label': 'Pend. Seletivo'},
    {'key': 'pend_manual_extra', 'label': 'Pend. Manual Extra'},
    {'key': 'pend_mecanizado_extra', 'label': 'Pend. Mecanizado Extra'},
    {'key': 'pend_seletivo_extra', 'label': 'Pend. Seletivo Extra'},
    {'key': 'pendencias_execucao', 'label': 'Pendências Execução'},
  ];

  void _syncRight() {
    if (_rightV.hasClients &&
        _leftV.hasClients &&
        _rightV.offset != _leftV.offset) {
      _rightV.jumpTo(_leftV.offset);
    }
  }

  void _syncLeft() {
    if (_leftV.hasClients &&
        _rightV.hasClients &&
        _leftV.offset != _rightV.offset) {
      _leftV.jumpTo(_rightV.offset);
    }
  }

  @override
  void dispose() {
    _leftV.removeListener(_syncRight);
    _rightV.removeListener(_syncLeft);
    _leftV.dispose();
    _rightV.dispose();
    _horizontalScroll.dispose();
    _inlineController.dispose();
    super.dispose();
  }

  Widget _buildCellForColumn(
    BuildContext context,
    Map<String, String> c,
    Map<String, dynamic> row,
    String linhaNome, {
    required bool isClaro,
    required double width,
    required double rowHeight,
  }) {
    final key = c['key']!;
    dynamic val = key == 'linhas_transmissao.nome' ? linhaNome : row[key];
    final label = c['label'] ?? key;
    final isDate = key.contains('_data') || key.contains('conclusao');
    final isNumber = key.contains('_m');

    final bool isMapeamentoField = [
      'map_mec_extensao_m',
      'map_mec_largura_m',
      'map_man_extensao_m',
      'map_man_largura_m',
      'map_data',
    ].contains(key);

    // Regra adicional: se é coluna de Execução Mecanizada, esmaecer caso não tenha Mapeamento Mecanizado
    final bool isExecucaoMecField = [
      'execucao_mec_data_inicio',
      'execucao_mec_data_fim',
      'exec_mec_extensao_m',
      'exec_mec_largura_m',
      'exec_mec_data',
    ].contains(key);
    final bool hasMapMec =
        row['map_mec_extensao_m'] != null &&
        row['map_mec_extensao_m'].toString().trim().isNotEmpty;

    // Regra adicional: se é coluna de Execução Manual, esmaecer caso não tenha Mapeamento Manual
    final bool isExecucaoManField = [
      'execucao_man_data_inicio',
      'execucao_man_data_fim',
      'exec_man_extensao_m',
      'exec_man_largura_m',
      'exec_man_data',
    ].contains(key);
    final bool hasMapMan =
        row['map_man_extensao_m'] != null &&
        row['map_man_extensao_m'].toString().trim().isNotEmpty;

    final bool appliesEsmaecerSeVazio = isMapeamentoField;
    final bool appliesEsmaecerSempre =
        (isExecucaoMecField && !hasMapMec) ||
        (isExecucaoManField && !hasMapMan);

    if (key == 'roco_concluido') {
      return _cell(
        context,
        val == true ? 'Sim' : 'Não',
        width,
        isClaro: isClaro,
        height: rowHeight,
      );
    }
    if (widget.onQuickEdit != null && _editableKeys.contains(key)) {
      return _editableCell(
        context,
        row: row,
        key: key,
        label: label,
        width: width,
        rowHeight: rowHeight,
        isClaro: isClaro,
        isNumber: isNumber,
        isDate: isDate,
        esmaecerSeVazio: appliesEsmaecerSeVazio,
        esmaecerSempre: appliesEsmaecerSempre,
      );
    }
    if (isDate) {
      return _cell(
        context,
        _fmtDate(val),
        width,
        isClaro: isClaro,
        height: rowHeight,
        fontSize: _dateCellFontSize,
        esmaecerSeVazio: appliesEsmaecerSeVazio,
        esmaecerSempre: appliesEsmaecerSempre,
      );
    }
    if (isNumber) {
      return _cell(
        context,
        _fmtNum(val),
        width,
        isClaro: isClaro,
        height: rowHeight,
        esmaecerSeVazio: appliesEsmaecerSeVazio,
        esmaecerSempre: appliesEsmaecerSempre,
      );
    }
    return _cell(
      context,
      _fmt(val),
      width,
      isClaro: isClaro,
      height: rowHeight,
      esmaecerSeVazio: appliesEsmaecerSeVazio,
      esmaecerSempre: appliesEsmaecerSempre,
    );
  }

  void _startInlineEdit(
    Map<String, dynamic> row,
    String key,
    String displayValue,
  ) {
    if (widget.onQuickEdit == null) return;
    setState(() {
      _editingRowKey = _rowKey(row);
      _editingField = key;
      _inlineController.text = displayValue;
    });
  }

  Future<void> _startDateEdit(Map<String, dynamic> row, String key) async {
    if (widget.onQuickEdit == null) return;
    final current = row[key];
    DateTime? initial = current is DateTime
        ? current
        : DateTime.tryParse(current?.toString() ?? '');
    initial ??= DateTime.now();
    final now = DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: initial,
      firstDate: DateTime(now.year - 10),
      lastDate: DateTime(now.year + 10),
    );
    if (picked != null) {
      await _submitInlineEditWithValue(
        row,
        key,
        picked.toIso8601String().split('T').first,
      );
    }
  }

  Future<void> _submitInlineEditWithValue(
    Map<String, dynamic> row,
    String key,
    dynamic newValue,
  ) async {
    if (widget.onQuickEdit == null) return;
    try {
      row[key] = newValue;
      await widget.onQuickEdit!(row, key, newValue);
    } finally {
      if (mounted) {
        setState(() {
          _editingRowKey = null;
          _editingField = null;
          _inlineController.clear();
        });
      }
    }
  }

  Future<void> _submitInlineEdit(Map<String, dynamic> row, String key) async {
    if (widget.onQuickEdit == null) return;
    final original = row[key];
    var input = _inlineController.text.trim();
    dynamic newValue = input;
    if (original is num) {
      final parsed = double.tryParse(input.replaceAll(',', '.'));
      if (parsed != null) newValue = parsed;
    }
    try {
      row[key] = newValue;
      await widget.onQuickEdit!(row, key, newValue);
    } finally {
      if (mounted) {
        setState(() {
          _editingRowKey = null;
          _editingField = null;
          _inlineController.clear();
        });
      }
    }
  }

  String _fmt(dynamic v) => v == null ? '' : v.toString();
  String _fmtNum(dynamic v) {
    if (v == null) return '';
    if (v is num) return v.round().toString();
    return v.toString();
  }

  String _fmtDate(dynamic v) {
    if (v == null) return '';
    final dt = v is DateTime ? v : DateTime.tryParse(v.toString());
    if (dt == null) return '';
    return '${dt.day.toString().padLeft(2, '0')}/${dt.month.toString().padLeft(2, '0')}/${dt.year}';
  }

  Widget _cell(
    BuildContext context,
    String text,
    double width, {
    required bool isClaro,
    FontWeight? fontWeight,
    bool isHeader = false,
    bool isTopGroup = false,
    Color? background,
    double? height,
    double? fontSize,
    bool esmaecerSeVazio = false,
    bool esmaecerSempre = false,
    int maxLines = 1,
  }) {
    final bool isEmpty = text.trim().isEmpty;
    final bool isFaded = esmaecerSempre || (isEmpty && esmaecerSeVazio);

    if (!isClaro) {
      final bg =
          background ??
          (isHeader || isFaded ? Colors.grey.shade100 : Colors.white);
      return Container(
        alignment: Alignment.center,
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 12),
        width: width,
        height: height,
        decoration: BoxDecoration(
          color: bg,
          border: Border.all(color: Colors.grey.shade300, width: 1),
        ),
        child: Text(
          text,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(fontWeight: fontWeight, fontSize: fontSize),
          textAlign: TextAlign.center,
        ),
      );
    }

    final colors = context.tfColors;
    final typography = context.tfTypography;
    final Color bg = background ??
        (isTopGroup
            ? TFPrimitiveColors.navy800
            : isHeader
                ? colors.background
                : isFaded
                    ? colors.surfaceSecondary
                    : colors.surface);

    final BoxBorder border = isTopGroup
        ? Border.all(color: Colors.white.withValues(alpha: 0.18), width: 1)
        : isHeader
            ? Border(
                left: BorderSide(color: colors.borderSubtle, width: 1),
                right: BorderSide(color: colors.borderSubtle, width: 1),
                top: BorderSide(color: colors.borderDefault, width: 1),
                bottom: BorderSide(color: colors.borderDefault, width: 1.5),
              )
            : Border.all(color: colors.borderSubtle, width: 1);

    final TextStyle style = isTopGroup
        ? typography.labelMedium.copyWith(
            color: colors.textInverse,
            fontWeight: fontWeight ?? FontWeight.w700,
            fontSize: fontSize,
          )
        : isHeader
            ? typography.labelSmall.copyWith(
                color: colors.textSecondary,
                fontWeight: fontWeight ?? FontWeight.w700,
                fontSize: fontSize,
                height: 1.15,
              )
            : typography.bodySmall.copyWith(
                color: isFaded ? colors.textSecondary : colors.textPrimary,
                fontWeight: fontWeight,
                fontSize: fontSize,
              );

    return Container(
      alignment: Alignment.center,
      padding: EdgeInsets.symmetric(
        horizontal: 6,
        vertical: isHeader || isTopGroup ? 4 : 6,
      ),
      width: width,
      height: height,
      decoration: BoxDecoration(color: bg, border: border),
      child: Text(
        text,
        maxLines: maxLines,
        overflow: TextOverflow.ellipsis,
        style: style,
        textAlign: TextAlign.center,
      ),
    );
  }

  Widget _editableCell(
    BuildContext context, {
    required Map<String, dynamic> row,
    required String key,
    required String label,
    required double width,
    required double rowHeight,
    required bool isClaro,
    bool isNumber = false,
    bool isDate = false,
    bool esmaecerSeVazio = false,
    bool esmaecerSempre = false,
  }) {
    final rowKey = _rowKey(row);
    final isEditing = _editingRowKey == rowKey && _editingField == key;
    final displayText = isDate
        ? _fmtDate(row[key])
        : isNumber
            ? _fmtNum(row[key])
            : _fmt(row[key]);

    if (isDate) {
      return GestureDetector(
        onTap: (widget.onQuickEdit != null && _editableKeys.contains(key))
            ? () => _startDateEdit(row, key)
            : null,
        child: _cell(
          context,
          displayText,
          width,
          isClaro: isClaro,
          height: rowHeight,
          fontSize: _dateCellFontSize,
          esmaecerSeVazio: esmaecerSeVazio,
          esmaecerSempre: esmaecerSempre,
        ),
      );
    }

    if (!isEditing) {
      return GestureDetector(
        onTap: (widget.onQuickEdit != null && _editableKeys.contains(key))
            ? () => _startInlineEdit(row, key, displayText)
            : null,
        child: _cell(
          context,
          displayText,
          width,
          isClaro: isClaro,
          height: rowHeight,
          esmaecerSeVazio: esmaecerSeVazio,
          esmaecerSempre: esmaecerSempre,
        ),
      );
    }

    final colors = context.tfColors;
    final typography = context.tfTypography;
    final radius = context.tfRadius;

    return Container(
      width: width,
      height: rowHeight,
      padding: EdgeInsets.symmetric(
        horizontal: isClaro ? 6 : 8,
        vertical: isClaro ? 4 : 8,
      ),
      decoration: BoxDecoration(
        color: isClaro ? colors.surface : Colors.white,
        border: Border.all(
          color: isClaro ? colors.borderFocus : Colors.blue.shade200,
          width: 1.5,
        ),
      ),
      alignment: Alignment.center,
      child: TextField(
        controller: _inlineController,
        autofocus: true,
        textAlign: TextAlign.center,
        style: isClaro
            ? typography.bodySmall.copyWith(color: colors.textPrimary)
            : null,
        onSubmitted: (_) => _submitInlineEdit(row, key),
        onEditingComplete: () => _submitInlineEdit(row, key),
        decoration: InputDecoration(
          isDense: true,
          filled: isClaro ? true : null,
          fillColor: isClaro ? colors.surface : null,
          border: OutlineInputBorder(
            borderRadius: isClaro ? radius.borderXs : BorderRadius.circular(6),
            borderSide: isClaro
                ? BorderSide(color: colors.borderFocus)
                : const BorderSide(),
          ),
          contentPadding: EdgeInsets.symmetric(
            horizontal: isClaro ? 6 : 8,
            vertical: isClaro ? 6 : 8,
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isClaro = _isTemaClaroExclusivo(context);
    final colors = context.tfColors;
    final typography = context.tfTypography;
    final spacing = context.tfSpacing;
    final radius = context.tfRadius;

    if (widget.vaos.isEmpty) {
      if (!isClaro) {
        return const Text('Nenhum vão encontrado.');
      }
      return Container(
        width: double.infinity,
        padding: EdgeInsets.all(spacing.xl),
        decoration: BoxDecoration(
          color: colors.background,
          borderRadius: radius.borderSm,
          border: Border.all(color: colors.borderSubtle),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.table_rows_outlined, size: 28, color: colors.textMuted),
            SizedBox(height: spacing.sm),
            Text(
              'Nenhum vão encontrado.',
              style: typography.bodyMedium.copyWith(
                color: colors.textSecondary,
                fontWeight: FontWeight.w500,
              ),
              textAlign: TextAlign.center,
            ),
          ],
        ),
      );
    }

    final double textScale = isClaro
        ? MediaQuery.textScalerOf(context).scale(1.0).clamp(1.0, 2.5)
        : 1.0;
    final double widthScale =
        (isClaro && textScale > 1.2) ? (1.0 + (textScale - 1.0) * 0.35) : 1.0;
    double colW(String key) =>
        isClaro ? (_colWidth(key) * widthScale).ceilToDouble() : _colWidth(key);

    final double headerGroupHeight = (isClaro && textScale > 1.0)
        ? (36.0 + (textScale - 1.0) * 18.0).ceilToDouble()
        : 36.0;
    final double headerCellHeight = (isClaro && textScale > 1.0)
        ? (44.0 + (textScale - 1.0) * 24.0).ceilToDouble()
        : 44.0;
    final double effectiveBodyRowHeight = (isClaro && textScale > 1.0)
        ? (bodyRowHeight + (textScale - 1.0) * 22.0).ceilToDouble()
        : bodyRowHeight;
    const double headerRow3FontSize = 11.0;
    final double iconGroupWidth = isClaro ? 40.0 : 31.0;

    final totalPages = (widget.vaos.length / widget.pageSize).ceil();
    final safePage =
        totalPages == 0 ? 0 : widget.currentPage.clamp(0, totalPages - 1);
    final start = safePage * widget.pageSize;
    final end = (start + widget.pageSize) > widget.vaos.length
        ? widget.vaos.length
        : (start + widget.pageSize);
    final pageItems = widget.vaos.sublist(start, end);
    final double bodyHeight = pageItems.length * effectiveBodyRowHeight;

    final dynamicCols = _allColumns
        .where(
          (c) => ![
            'linhas_transmissao.nome',
            'est_codigo',
            'vao_frente_m',
            'vao_largura_m',
          ].contains(c['key']),
        )
        .toList();

    final fixedCols = <Map<String, dynamic>>[
      {'key': '__actions__', 'label': 'Ações', 'width': colW('__actions__')},
      {
        'key': 'linhas_transmissao.nome',
        'label': 'Linha',
        'width': colW('linhas_transmissao.nome'),
      },
      {'key': 'est_codigo', 'label': 'EST.', 'width': colW('est_codigo')},
      {'key': 'vao_frente_m', 'label': 'Extensão', 'width': colW('vao_frente_m')},
      {'key': 'vao_largura_m', 'label': 'Largura', 'width': colW('vao_largura_m')},
    ];

    const mapMecKeys = ['map_mec_extensao_m', 'map_mec_largura_m'];
    const mapManKeys = ['map_man_extensao_m', 'map_man_largura_m'];
    const mapDataKey = 'map_data';
    const execucaoMecKeys = [
      'execucao_mec_data_inicio',
      'execucao_mec_data_fim',
    ];
    const execucaoManKeys = [
      'execucao_man_data_inicio',
      'execucao_man_data_fim',
    ];
    const execMecKeys = [
      'exec_mec_extensao_m',
      'exec_mec_largura_m',
      'exec_mec_data',
    ];
    const execManKeys = [
      'exec_man_extensao_m',
      'exec_man_largura_m',
      'exec_man_data',
    ];

    double groupWidth(List<String> keys, bool visible) => visible
        ? keys.fold<double>(0, (s, k) => s + colW(k))
        : iconGroupWidth;

    final double totalMapeamentoW =
        groupWidth(mapMecKeys, _mapMecVisible) +
        groupWidth(mapManKeys, _mapManVisible) +
        colW(mapDataKey);
    final double totalExecucaoMidW =
        groupWidth(execucaoMecKeys, _execucaoMecVisible) +
        groupWidth(execucaoManKeys, _execucaoManVisible);
    final double totalExecucaoW =
        groupWidth(execMecKeys, _execMecVisible) +
        groupWidth(execManKeys, _execManVisible);

    final groups = <({
      String spanKey,
      String label,
      List<String> keys,
      bool visible,
      VoidCallback onToggle,
      String? topGroupLabel,
      double? topGroupWidth,
    })>[
      (
        spanKey: 'map-mec-span',
        label: 'Mecanizado',
        keys: mapMecKeys,
        visible: _mapMecVisible,
        onToggle: () => setState(() => _mapMecVisible = !_mapMecVisible),
        topGroupLabel: 'Mapeamento',
        topGroupWidth: totalMapeamentoW,
      ),
      (
        spanKey: 'map-man-span',
        label: 'Manual',
        keys: mapManKeys,
        visible: _mapManVisible,
        onToggle: () => setState(() => _mapManVisible = !_mapManVisible),
        topGroupLabel: null,
        topGroupWidth: null,
      ),
      (
        spanKey: 'execucao-mec-span',
        label: 'Mecanizado',
        keys: execucaoMecKeys,
        visible: _execucaoMecVisible,
        onToggle: () =>
            setState(() => _execucaoMecVisible = !_execucaoMecVisible),
        topGroupLabel: 'Execução',
        topGroupWidth: totalExecucaoMidW,
      ),
      (
        spanKey: 'execucao-man-span',
        label: 'Manual',
        keys: execucaoManKeys,
        visible: _execucaoManVisible,
        onToggle: () =>
            setState(() => _execucaoManVisible = !_execucaoManVisible),
        topGroupLabel: null,
        topGroupWidth: null,
      ),
      (
        spanKey: 'exec-mec-span',
        label: 'Mecanizado',
        keys: execMecKeys,
        visible: _execMecVisible,
        onToggle: () => setState(() => _execMecVisible = !_execMecVisible),
        topGroupLabel: 'Fiscalização da Execução',
        topGroupWidth: totalExecucaoW,
      ),
      (
        spanKey: 'exec-man-span',
        label: 'Manual',
        keys: execManKeys,
        visible: _execManVisible,
        onToggle: () => setState(() => _execManVisible = !_execManVisible),
        topGroupLabel: null,
        topGroupWidth: null,
      ),
    ];

    final double fixedWidth = fixedCols.fold<double>(
      0,
      (sum, c) => sum + (c['width'] as double),
    );
    final Color sectionDividerColor = isClaro
        ? TFPrimitiveColors.navy800.withValues(alpha: 0.45)
        : Colors.grey.shade700;

    Widget buildHeaderLabelCell(String label, double width) => _cell(
      context,
      label,
      width,
      isClaro: isClaro,
      fontWeight: isClaro ? FontWeight.w700 : FontWeight.bold,
      isHeader: true,
      height: headerCellHeight,
      fontSize: headerRow3FontSize,
      maxLines: isClaro ? 2 : 1,
    );

    Widget buildSimpleGroupCell(
      String label,
      double width, {
      bool isFixedBlock = false,
    }) {
      if (isClaro) {
        return _cell(
          context,
          label,
          width,
          isClaro: true,
          isTopGroup: true,
          height: headerGroupHeight,
        );
      }
      return Container(
        width: width,
        height: headerGroupHeight,
        alignment: Alignment.center,
        padding: const EdgeInsets.symmetric(vertical: 8),
        decoration: BoxDecoration(
          color: isFixedBlock ? Colors.grey.shade200 : Colors.grey.shade100,
          border: Border.all(color: Colors.grey.shade300, width: 1),
        ),
        child: Text(
          label,
          style: const TextStyle(fontWeight: FontWeight.bold),
          textAlign: TextAlign.center,
        ),
      );
    }

    Widget buildGroupHeaderCell({
      required String label,
      required bool visible,
      required VoidCallback onToggle,
      required double totalWidth,
    }) {
      if (!isClaro) {
        return Container(
          width: visible ? totalWidth : iconGroupWidth,
          height: headerGroupHeight,
          decoration: BoxDecoration(
            color: Colors.grey.shade100,
            border: Border.all(color: Colors.grey.shade300, width: 1),
          ),
          padding: const EdgeInsets.symmetric(vertical: 4, horizontal: 6),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            mainAxisSize: MainAxisSize.min,
            children: [
              if (visible)
                Expanded(
                  child: Text(
                    label,
                    style: const TextStyle(fontWeight: FontWeight.bold),
                    overflow: TextOverflow.ellipsis,
                    textAlign: TextAlign.center,
                  ),
                ),
              IconButton(
                padding: EdgeInsets.zero,
                constraints: const BoxConstraints(minWidth: 36, minHeight: 36),
                icon: Icon(
                  visible ? Icons.visibility : Icons.visibility_off,
                  size: 20,
                ),
                tooltip: visible ? 'Ocultar colunas' : 'Mostrar colunas',
                onPressed: onToggle,
              ),
            ],
          ),
        );
      }

      return Container(
        width: visible ? totalWidth : iconGroupWidth,
        height: headerGroupHeight,
        decoration: BoxDecoration(
          color: colors.surfaceSecondary,
          border: Border.all(color: colors.borderDefault, width: 1),
        ),
        padding: visible
            ? const EdgeInsets.symmetric(vertical: 2, horizontal: 6)
            : EdgeInsets.zero,
        child: visible
            ? Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Expanded(
                    child: Text(
                      label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: typography.labelMedium.copyWith(
                        color: colors.textPrimary,
                        fontWeight: FontWeight.w700,
                      ),
                      textAlign: TextAlign.center,
                    ),
                  ),
                  IconButton(
                    padding: EdgeInsets.zero,
                    visualDensity: VisualDensity.compact,
                    constraints: const BoxConstraints(
                      minWidth: 28,
                      minHeight: 28,
                    ),
                    icon: Icon(
                      Icons.visibility,
                      size: 18,
                      color: colors.textSecondary,
                    ),
                    tooltip: 'Ocultar colunas',
                    onPressed: onToggle,
                  ),
                ],
              )
            : Center(
                child: IconButton(
                  padding: EdgeInsets.zero,
                  visualDensity: VisualDensity.compact,
                  constraints: const BoxConstraints(
                    minWidth: 28,
                    minHeight: 28,
                  ),
                  icon: Icon(
                    Icons.visibility_off,
                    size: 18,
                    color: colors.primary,
                  ),
                  tooltip: 'Mostrar colunas',
                  onPressed: onToggle,
                ),
              ),
      );
    }

    Widget buildFixedHeader() {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          buildSimpleGroupCell(
            'Lista de Estruturas',
            fixedWidth,
            isFixedBlock: true,
          ),
          Container(
            width: fixedWidth,
            height: headerGroupHeight,
            alignment: Alignment.center,
            padding: EdgeInsets.symmetric(
              horizontal: isClaro ? 6 : 0,
              vertical: isClaro ? 4 : 8,
            ),
            decoration: BoxDecoration(
              color: isClaro ? colors.surfaceSecondary : Colors.grey.shade200,
              border: Border.all(
                color: isClaro ? colors.borderDefault : Colors.grey.shade300,
                width: 1,
              ),
            ),
            child: Text(
              'VÃO',
              maxLines: isClaro ? 1 : null,
              overflow: isClaro ? TextOverflow.ellipsis : null,
              style: isClaro
                  ? typography.labelMedium.copyWith(
                      color: colors.textPrimary,
                      fontWeight: FontWeight.w700,
                    )
                  : const TextStyle(fontWeight: FontWeight.bold),
              textAlign: TextAlign.center,
            ),
          ),
          Row(
            children: fixedCols
                .map(
                  (c) => buildHeaderLabelCell(
                    c['label'] as String,
                    c['width'] as double,
                  ),
                )
                .toList(),
          ),
        ],
      );
    }

    Widget buildRightHeader() {
      final headerRow0 = <Widget>[];
      final headerRow1 = <Widget>[];
      final headerRow2 = <Widget>[];

      for (final c in dynamicCols) {
        final key = c['key']!;
        final matched = groups.where((g) => g.keys.contains(key));
        if (matched.isNotEmpty) {
          final g = matched.first;
          if (!headerRow1.any(
            (w) => (w.key as ValueKey?)?.value == g.spanKey,
          )) {
            final totalW = g.keys.fold<double>(0, (s, k) => s + colW(k));
            if (g.topGroupLabel != null && g.topGroupWidth != null) {
              headerRow0.add(
                buildSimpleGroupCell(g.topGroupLabel!, g.topGroupWidth!),
              );
            }
            headerRow1.add(
              KeyedSubtree(
                key: ValueKey(g.spanKey),
                child: buildGroupHeaderCell(
                  label: g.label,
                  visible: g.visible,
                  onToggle: g.onToggle,
                  totalWidth: totalW,
                ),
              ),
            );
          }
          if (g.visible) {
            headerRow2.add(buildHeaderLabelCell(c['label']!, colW(key)));
          } else if (key == g.keys.first) {
            headerRow2.add(buildHeaderLabelCell('', iconGroupWidth));
          }
        } else if (key == mapDataKey) {
          final w = colW(mapDataKey);
          headerRow1.add(
            Container(
              width: w,
              height: headerGroupHeight,
              decoration: BoxDecoration(
                color: isClaro ? colors.surfaceSecondary : Colors.grey.shade100,
                border: Border.all(
                  color: isClaro ? colors.borderDefault : Colors.grey.shade300,
                  width: 1,
                ),
              ),
              alignment: Alignment.center,
              child: Icon(
                Icons.calendar_today,
                size: isClaro ? 18 : 20,
                color: isClaro ? colors.textSecondary : Colors.grey.shade700,
              ),
            ),
          );
          headerRow2.add(buildHeaderLabelCell('Data', w));
        } else {
          final w = colW(key);
          headerRow0.add(
            _cell(
              context,
              '',
              w,
              isClaro: isClaro,
              isHeader: !isClaro,
              isTopGroup: isClaro,
              height: headerGroupHeight,
            ),
          );
          headerRow1.add(
            isClaro
                ? Container(
                    width: w,
                    height: headerGroupHeight,
                    decoration: BoxDecoration(
                      color: colors.surfaceSecondary,
                      border: Border.all(color: colors.borderDefault, width: 1),
                    ),
                  )
                : _cell(
                    context,
                    '',
                    w,
                    isClaro: false,
                    isHeader: true,
                    height: headerGroupHeight,
                  ),
          );
          headerRow2.add(buildHeaderLabelCell(c['label']!, w));
        }
      }

      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(children: headerRow0),
          Row(children: headerRow1),
          Row(children: headerRow2),
        ],
      );
    }

    List<Widget> buildFixedRowCells(Map<String, dynamic> row) {
      final linhaNome =
          (row['linhas_transmissao']?['nome'] ?? row['lt'] ?? '').toString();
      return [
        Container(
          width: fixedCols.first['width'] as double,
          height: effectiveBodyRowHeight,
          padding: const EdgeInsets.symmetric(horizontal: 4),
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: isClaro ? colors.surface : Colors.white,
            border: Border.all(
              color: isClaro ? colors.borderSubtle : Colors.grey.shade300,
              width: 1,
            ),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            mainAxisSize: MainAxisSize.min,
            children: [
              IconButton(
                padding: isClaro ? EdgeInsets.zero : null,
                visualDensity: isClaro ? VisualDensity.compact : null,
                constraints: isClaro
                    ? const BoxConstraints(minWidth: 36, minHeight: 36)
                    : null,
                icon: Icon(
                  Icons.visibility,
                  size: isClaro ? 19 : null,
                  color: isClaro ? colors.primary : null,
                ),
                tooltip: 'Visualizar',
                onPressed: () => widget.onView(row),
              ),
              IconButton(
                padding: isClaro ? EdgeInsets.zero : null,
                visualDensity: isClaro ? VisualDensity.compact : null,
                constraints: isClaro
                    ? const BoxConstraints(minWidth: 36, minHeight: 36)
                    : null,
                icon: Icon(
                  Icons.edit,
                  size: isClaro ? 19 : null,
                  color: isClaro ? colors.textSecondary : null,
                ),
                onPressed: () => widget.onEdit(row),
                tooltip: 'Editar / Mapear',
              ),
            ],
          ),
        ),
        _cell(
          context,
          linhaNome,
          fixedCols[1]['width'] as double,
          isClaro: isClaro,
          height: effectiveBodyRowHeight,
        ),
        _editableCell(
          context,
          row: row,
          key: 'est_codigo',
          label: 'EST.',
          width: fixedCols[2]['width'] as double,
          rowHeight: effectiveBodyRowHeight,
          isClaro: isClaro,
        ),
        _editableCell(
          context,
          row: row,
          key: 'vao_frente_m',
          label: 'Extensão',
          width: fixedCols[3]['width'] as double,
          rowHeight: effectiveBodyRowHeight,
          isClaro: isClaro,
          isNumber: true,
        ),
        _editableCell(
          context,
          row: row,
          key: 'vao_largura_m',
          label: 'Largura',
          width: fixedCols[4]['width'] as double,
          rowHeight: effectiveBodyRowHeight,
          isClaro: isClaro,
          isNumber: true,
        ),
      ];
    }

    List<Widget> buildRightRowCells(Map<String, dynamic> row) {
      final linhaNome =
          (row['linhas_transmissao']?['nome'] ?? row['lt'] ?? '').toString();
      final cells = <Widget>[];
      for (final c in dynamicCols) {
        final key = c['key']!;
        final matched = groups.where((g) => g.keys.contains(key));
        if (matched.isNotEmpty && !matched.first.visible) {
          if (key == matched.first.keys.first) {
            cells.add(
              _cell(
                context,
                '',
                iconGroupWidth,
                isClaro: isClaro,
                height: effectiveBodyRowHeight,
                background: isClaro ? colors.surfaceSecondary : null,
              ),
            );
          }
          continue;
        }
        cells.add(
          _buildCellForColumn(
            context,
            c,
            row,
            linhaNome,
            isClaro: isClaro,
            width: colW(key),
            rowHeight: effectiveBodyRowHeight,
          ),
        );
      }
      return cells;
    }

    List<Widget> buildFixedRows() => pageItems
        .map((row) => Row(children: buildFixedRowCells(row)))
        .toList();

    List<Widget> buildRightRows() => pageItems
        .map((row) => Row(children: buildRightRowCells(row)))
        .toList();

    List<Widget> buildUnifiedRows() => pageItems
        .map(
          (row) => Row(
            children: [
              ...buildFixedRowCells(row),
              ...buildRightRowCells(row),
            ],
          ),
        )
        .toList();

    Widget buildVerticalDivider(double left) => Positioned(
      left: left,
      top: 0,
      bottom: 0,
      width: 2,
      child: IgnorePointer(child: Container(color: sectionDividerColor)),
    );

    Widget buildRightScrollableStack() => Scrollbar(
      controller: _horizontalScroll,
      thumbVisibility: true,
      child: SingleChildScrollView(
        controller: _horizontalScroll,
        scrollDirection: Axis.horizontal,
        child: Stack(
          clipBehavior: Clip.none,
          children: [
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                buildRightHeader(),
                SizedBox(
                  height: bodyHeight,
                  child: Scrollbar(
                    controller: _rightV,
                    thumbVisibility: true,
                    child: SingleChildScrollView(
                      controller: _rightV,
                      scrollDirection: Axis.vertical,
                      child: Column(children: buildRightRows()),
                    ),
                  ),
                ),
              ],
            ),
            buildVerticalDivider(totalMapeamentoW - 1),
            buildVerticalDivider(totalMapeamentoW + totalExecucaoMidW - 1),
          ],
        ),
      ),
    );

    Widget buildFixedPane() => Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        buildFixedHeader(),
        SizedBox(
          height: bodyHeight,
          child: Scrollbar(
            controller: _leftV,
            thumbVisibility: true,
            child: SingleChildScrollView(
              controller: _leftV,
              scrollDirection: Axis.vertical,
              child: Column(children: buildFixedRows()),
            ),
          ),
        ),
      ],
    );

    if (!isClaro) {
      return LayoutBuilder(
        builder: (context, constraints) {
          final availableWidth = constraints.maxWidth.isFinite
              ? constraints.maxWidth
              : MediaQuery.sizeOf(context).width;
          final horizontalScrollWidth = (availableWidth - fixedWidth - 8).clamp(
            200.0,
            double.infinity,
          );
          return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  buildFixedPane(),
                  const SizedBox(width: 8),
                  SizedBox(
                    width: horizontalScrollWidth,
                    child: buildRightScrollableStack(),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  Text('Página ${safePage + 1} de $totalPages'),
                  const SizedBox(width: 12),
                  IconButton(
                    icon: const Icon(Icons.chevron_left),
                    onPressed: safePage > 0
                        ? () => widget.onPageChanged(safePage - 1)
                        : null,
                  ),
                  IconButton(
                    icon: const Icon(Icons.chevron_right),
                    onPressed: (safePage + 1) < totalPages
                        ? () => widget.onPageChanged(safePage + 1)
                        : null,
                  ),
                ],
              ),
            ],
          );
        },
      );
    }

    final double totalTableHeight =
        (headerGroupHeight * 2) + headerCellHeight + bodyHeight;

    return Container(
      decoration: BoxDecoration(
        color: colors.surface,
        borderRadius: radius.borderSm,
        border: Border.all(color: colors.borderDefault),
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          LayoutBuilder(
            builder: (context, tableConstraints) {
              final double tableWidth = tableConstraints.maxWidth.isFinite
                  ? tableConstraints.maxWidth
                  : MediaQuery.sizeOf(context).width;
              final bool useSplitPane = tableWidth >= (fixedWidth + 240.0);

              if (useSplitPane) {
                return Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    buildFixedPane(),
                    Container(
                      width: 2,
                      height: totalTableHeight,
                      color: sectionDividerColor,
                    ),
                    Expanded(child: buildRightScrollableStack()),
                  ],
                );
              }

              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Container(
                    padding: EdgeInsets.symmetric(
                      horizontal: spacing.sm,
                      vertical: spacing.xs + 2,
                    ),
                    decoration: BoxDecoration(
                      color: colors.background,
                      border: Border(
                        bottom: BorderSide(color: colors.borderSubtle),
                      ),
                    ),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.center,
                      children: [
                        Icon(
                          Icons.swipe_outlined,
                          size: 16,
                          color: colors.primary,
                        ),
                        SizedBox(width: spacing.xs),
                        Expanded(
                          child: Text(
                            'Deslize horizontalmente para acessar todas as colunas',
                            style: typography.caption.copyWith(
                              color: colors.textSecondary,
                            ),
                            softWrap: true,
                          ),
                        ),
                      ],
                    ),
                  ),
                  SizedBox(
                    width: tableWidth,
                    child: Scrollbar(
                      controller: _horizontalScroll,
                      thumbVisibility: true,
                      child: SingleChildScrollView(
                        controller: _horizontalScroll,
                        scrollDirection: Axis.horizontal,
                        child: Stack(
                          clipBehavior: Clip.none,
                          children: [
                            Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    buildFixedHeader(),
                                    buildRightHeader(),
                                  ],
                                ),
                                SizedBox(
                                  height: bodyHeight,
                                  child: Scrollbar(
                                    controller: _leftV,
                                    thumbVisibility: true,
                                    child: SingleChildScrollView(
                                      controller: _leftV,
                                      scrollDirection: Axis.vertical,
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: buildUnifiedRows(),
                                      ),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            buildVerticalDivider(fixedWidth - 1),
                            buildVerticalDivider(
                              fixedWidth + totalMapeamentoW - 1,
                            ),
                            buildVerticalDivider(
                              fixedWidth +
                                  totalMapeamentoW +
                                  totalExecucaoMidW -
                                  1,
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ],
              );
            },
          ),
          Container(
            width: double.infinity,
            padding: EdgeInsets.symmetric(
              horizontal: spacing.md,
              vertical: spacing.sm,
            ),
            decoration: BoxDecoration(
              color: colors.background,
              border: Border(top: BorderSide(color: colors.borderSubtle)),
            ),
            child: Wrap(
              spacing: spacing.md,
              runSpacing: spacing.xs,
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                Text(
                  'Página ${safePage + 1} de $totalPages',
                  style: typography.labelMedium.copyWith(
                    color: colors.textPrimary,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    IconButton(
                      tooltip: 'Página anterior',
                      visualDensity: VisualDensity.compact,
                      constraints: const BoxConstraints(
                        minWidth: 36,
                        minHeight: 36,
                      ),
                      icon: Icon(
                        Icons.chevron_left,
                        color: safePage > 0
                            ? colors.textPrimary
                            : colors.textDisabled,
                      ),
                      onPressed: safePage > 0
                          ? () => widget.onPageChanged(safePage - 1)
                          : null,
                    ),
                    SizedBox(width: spacing.xs),
                    IconButton(
                      tooltip: 'Próxima página',
                      visualDensity: VisualDensity.compact,
                      constraints: const BoxConstraints(
                        minWidth: 36,
                        minHeight: 36,
                      ),
                      icon: Icon(
                        Icons.chevron_right,
                        color: (safePage + 1) < totalPages
                            ? colors.textPrimary
                            : colors.textDisabled,
                      ),
                      onPressed: (safePage + 1) < totalPages
                          ? () => widget.onPageChanged(safePage + 1)
                          : null,
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

}

class _EditarVaoDialog extends StatefulWidget {
  final Map<String, dynamic> vao;
  const _EditarVaoDialog({required this.vao});

  @override
  State<_EditarVaoDialog> createState() => _EditarVaoDialogState();
}

class _EditarVaoDialogState extends State<_EditarVaoDialog> {
  late TextEditingController _prioridadeController;
  late TextEditingController _pendenciasController;
  late TextEditingController _estController;
  late TextEditingController _vaoFrenteController;
  late TextEditingController _vaoLarguraController;
  late TextEditingController _mapMecExtController;
  late TextEditingController _mapMecLargController;
  late TextEditingController _mapManExtController;
  late TextEditingController _mapManLargController;
  late TextEditingController _execMecExtController;
  late TextEditingController _execMecLargController;
  late TextEditingController _execManExtController;
  late TextEditingController _execManLargController;
  late TextEditingController _numeracaoGgtController;
  late TextEditingController _mapeamentoGgtController;
  late TextEditingController _codigoGgtController;
  late TextEditingController _descricaoServicosController;
  late TextEditingController _conferenciaController;
  late TextEditingController _pendManualController;
  late TextEditingController _pendMecanizadoController;
  late TextEditingController _pendSeletivoController;
  late TextEditingController _pendManualExtraController;
  late TextEditingController _pendMecanizadoExtraController;
  late TextEditingController _pendSeletivoExtraController;
  DateTime? _mapData;
  DateTime? _execucaoMecDataInicio;
  DateTime? _execucaoMecDataFim;
  DateTime? _execucaoManDataInicio;
  DateTime? _execucaoManDataFim;
  DateTime? _execMecData;
  DateTime? _execManData;
  DateTime? _vaoConclusao;
  bool _rocoConcluido = false;

  @override
  void initState() {
    super.initState();
    _prioridadeController = TextEditingController(
      text: widget.vao['prioridade']?.toString() ?? '',
    );
    _pendenciasController = TextEditingController(
      text: widget.vao['pendencias_execucao']?.toString() ?? '',
    );
    _estController = TextEditingController(
      text: widget.vao['est_codigo']?.toString() ?? '',
    );
    _vaoFrenteController = TextEditingController(
      text: _numStr(widget.vao['vao_frente_m']),
    );
    _vaoLarguraController = TextEditingController(
      text: _numStr(widget.vao['vao_largura_m']),
    );
    _mapMecExtController = TextEditingController(
      text: _numStr(widget.vao['map_mec_extensao_m']),
    );
    _mapMecLargController = TextEditingController(
      text: _numStr(widget.vao['map_mec_largura_m']),
    );
    _mapManExtController = TextEditingController(
      text: _numStr(widget.vao['map_man_extensao_m']),
    );
    _mapManLargController = TextEditingController(
      text: _numStr(widget.vao['map_man_largura_m']),
    );
    _execMecExtController = TextEditingController(
      text: _numStr(widget.vao['exec_mec_extensao_m']),
    );
    _execMecLargController = TextEditingController(
      text: _numStr(widget.vao['exec_mec_largura_m']),
    );
    _execManExtController = TextEditingController(
      text: _numStr(widget.vao['exec_man_extensao_m']),
    );
    _execManLargController = TextEditingController(
      text: _numStr(widget.vao['exec_man_largura_m']),
    );
    _numeracaoGgtController = TextEditingController(
      text: widget.vao['numeracao_ggt']?.toString() ?? '',
    );
    _mapeamentoGgtController = TextEditingController(
      text: widget.vao['mapeamento_ggt']?.toString() ?? '',
    );
    _codigoGgtController = TextEditingController(
      text: widget.vao['codigo_ggt_execucao']?.toString() ?? '',
    );
    _descricaoServicosController = TextEditingController(
      text: widget.vao['descricao_servicos']?.toString() ?? '',
    );
    _conferenciaController = TextEditingController(
      text: widget.vao['conferencia_vao']?.toString() ?? '',
    );
    _pendManualController = TextEditingController(
      text: widget.vao['pend_manual']?.toString() ?? '',
    );
    _pendMecanizadoController = TextEditingController(
      text: widget.vao['pend_mecanizado']?.toString() ?? '',
    );
    _pendSeletivoController = TextEditingController(
      text: widget.vao['pend_seletivo']?.toString() ?? '',
    );
    _pendManualExtraController = TextEditingController(
      text: widget.vao['pend_manual_extra']?.toString() ?? '',
    );
    _pendMecanizadoExtraController = TextEditingController(
      text: widget.vao['pend_mecanizado_extra']?.toString() ?? '',
    );
    _pendSeletivoExtraController = TextEditingController(
      text: widget.vao['pend_seletivo_extra']?.toString() ?? '',
    );
    _rocoConcluido = (widget.vao['roco_concluido'] == true);
    _mapData = _parseDate(widget.vao['map_data']);
    _execucaoMecDataInicio = _parseDate(widget.vao['execucao_mec_data_inicio']);
    _execucaoMecDataFim = _parseDate(widget.vao['execucao_mec_data_fim']);
    _execucaoManDataInicio = _parseDate(widget.vao['execucao_man_data_inicio']);
    _execucaoManDataFim = _parseDate(widget.vao['execucao_man_data_fim']);
    _execMecData = _parseDate(widget.vao['exec_mec_data']);
    _execManData = _parseDate(widget.vao['exec_man_data']);
    _vaoConclusao = _parseDate(widget.vao['vao_data_conclusao']);
  }

  String _numStr(dynamic v) {
    if (v == null) return '';
    if (v is num) return v.toString();
    return v.toString();
  }

  DateTime? _parseDate(dynamic v) {
    if (v == null) return null;
    if (v is DateTime) return v;
    return DateTime.tryParse(v.toString());
  }

  Future<void> _pickDate(
    DateTime? current,
    void Function(DateTime?) setVal,
  ) async {
    final now = DateTime.now();
    final first = DateTime(now.year - 5);
    final last = DateTime(now.year + 5);
    final picked = await showDatePicker(
      context: context,
      initialDate: current ?? now,
      firstDate: first,
      lastDate: last,
    );
    if (picked != null) {
      setState(() => setVal(picked));
    }
  }

  @override
  void dispose() {
    _prioridadeController.dispose();
    _pendenciasController.dispose();
    _estController.dispose();
    _vaoFrenteController.dispose();
    _vaoLarguraController.dispose();
    _mapMecExtController.dispose();
    _mapMecLargController.dispose();
    _mapManExtController.dispose();
    _mapManLargController.dispose();
    _execMecExtController.dispose();
    _execMecLargController.dispose();
    _execManExtController.dispose();
    _execManLargController.dispose();
    _numeracaoGgtController.dispose();
    _mapeamentoGgtController.dispose();
    _codigoGgtController.dispose();
    _descricaoServicosController.dispose();
    _conferenciaController.dispose();
    _pendManualController.dispose();
    _pendMecanizadoController.dispose();
    _pendSeletivoController.dispose();
    _pendManualExtraController.dispose();
    _pendMecanizadoExtraController.dispose();
    _pendSeletivoExtraController.dispose();
    super.dispose();
  }

  Map<String, dynamic> _buildPayload() {
    return <String, dynamic>{
      'est_codigo': _estController.text.trim(),
      'vao_frente_m': _toDouble(_vaoFrenteController.text),
      'vao_largura_m': _toDouble(_vaoLarguraController.text),
      'map_mec_extensao_m': _toDouble(_mapMecExtController.text),
      'map_mec_largura_m': _toDouble(_mapMecLargController.text),
      'map_man_extensao_m': _toDouble(_mapManExtController.text),
      'map_man_largura_m': _toDouble(_mapManLargController.text),
      'map_data': _mapData?.toIso8601String(),
      'execucao_mec_data_inicio': _execucaoMecDataInicio?.toIso8601String(),
      'execucao_mec_data_fim': _execucaoMecDataFim?.toIso8601String(),
      'execucao_man_data_inicio': _execucaoManDataInicio?.toIso8601String(),
      'execucao_man_data_fim': _execucaoManDataFim?.toIso8601String(),
      'exec_mec_extensao_m': _toDouble(_execMecExtController.text),
      'exec_mec_largura_m': _toDouble(_execMecLargController.text),
      'exec_man_extensao_m': _toDouble(_execManExtController.text),
      'exec_man_largura_m': _toDouble(_execManLargController.text),
      'roco_concluido': _rocoConcluido,
      'prioridade': _prioridadeController.text.trim(),
      'pendencias_execucao': _pendenciasController.text.trim(),
      'numeracao_ggt': _numeracaoGgtController.text.trim(),
      'mapeamento_ggt': _mapeamentoGgtController.text.trim(),
      'codigo_ggt_execucao': _codigoGgtController.text.trim(),
      'descricao_servicos': _descricaoServicosController.text.trim(),
      'conferencia_vao': _conferenciaController.text.trim(),
      'pend_manual': _pendManualController.text.trim(),
      'pend_mecanizado': _pendMecanizadoController.text.trim(),
      'pend_seletivo': _pendSeletivoController.text.trim(),
      'pend_manual_extra': _pendManualExtraController.text.trim(),
      'pend_mecanizado_extra': _pendMecanizadoExtraController.text.trim(),
      'pend_seletivo_extra': _pendSeletivoExtraController.text.trim(),
      'exec_mec_data': _execMecData?.toIso8601String(),
      'exec_man_data': _execManData?.toIso8601String(),
      'vao_data_conclusao': _vaoConclusao?.toIso8601String(),
    };
  }

  List<Widget> _buildFormFields({
    required bool isClaro,
    bool isNarrowLayout = false,
  }) {
    final fields = <Widget>[
      SwitchListTile(
        contentPadding: isClaro ? EdgeInsets.zero : null,
        title: const Text('Roço concluído'),
        value: _rocoConcluido,
        onChanged: (v) => setState(() => _rocoConcluido = v),
      ),
      _txt(_estController, 'EST.', isClaro: isClaro),
      _txt(_vaoFrenteController, 'Extensão', isNumber: true, isClaro: isClaro),
      _txt(_vaoLarguraController, 'Largura', isNumber: true, isClaro: isClaro),
      _txt(
        _mapMecExtController,
        'Map. Mec Extensão (m)',
        isNumber: true,
        isClaro: isClaro,
      ),
      _txt(
        _mapMecLargController,
        'Map. Mec Largura (m)',
        isNumber: true,
        isClaro: isClaro,
      ),
      _txt(
        _mapManExtController,
        'Map. Man Extensão (m)',
        isNumber: true,
        isClaro: isClaro,
      ),
      _txt(
        _mapManLargController,
        'Map. Man Largura (m)',
        isNumber: true,
        isClaro: isClaro,
      ),
      _DateField(
        label: 'Data do mapeamento',
        value: _mapData,
        onPick: () => _pickDate(_mapData, (v) => _mapData = v),
        isClaro: isClaro,
        isNarrowLayout: isNarrowLayout,
      ),
      _DateField(
        label: 'Execução Mec. Data Início',
        value: _execucaoMecDataInicio,
        onPick: () => _pickDate(
          _execucaoMecDataInicio,
          (v) => _execucaoMecDataInicio = v,
        ),
        isClaro: isClaro,
        isNarrowLayout: isNarrowLayout,
      ),
      _DateField(
        label: 'Execução Mec. Data Fim',
        value: _execucaoMecDataFim,
        onPick: () => _pickDate(
          _execucaoMecDataFim,
          (v) => _execucaoMecDataFim = v,
        ),
        isClaro: isClaro,
        isNarrowLayout: isNarrowLayout,
      ),
      _DateField(
        label: 'Execução Man. Data Início',
        value: _execucaoManDataInicio,
        onPick: () => _pickDate(
          _execucaoManDataInicio,
          (v) => _execucaoManDataInicio = v,
        ),
        isClaro: isClaro,
        isNarrowLayout: isNarrowLayout,
      ),
      _DateField(
        label: 'Execução Man. Data Fim',
        value: _execucaoManDataFim,
        onPick: () => _pickDate(
          _execucaoManDataFim,
          (v) => _execucaoManDataFim = v,
        ),
        isClaro: isClaro,
        isNarrowLayout: isNarrowLayout,
      ),
      _txt(
        _execMecExtController,
        'Exec. Mec Extensão (m)',
        isNumber: true,
        isClaro: isClaro,
      ),
      _txt(
        _execMecLargController,
        'Exec. Mec Largura (m)',
        isNumber: true,
        isClaro: isClaro,
      ),
      _txt(
        _execManExtController,
        'Exec. Man Extensão (m)',
        isNumber: true,
        isClaro: isClaro,
      ),
      _txt(
        _execManLargController,
        'Exec. Man Largura (m)',
        isNumber: true,
        isClaro: isClaro,
      ),
      _DateField(
        label: 'Execução Mecânica',
        value: _execMecData,
        onPick: () => _pickDate(_execMecData, (v) => _execMecData = v),
        isClaro: isClaro,
        isNarrowLayout: isNarrowLayout,
      ),
      _DateField(
        label: 'Execução Manual',
        value: _execManData,
        onPick: () => _pickDate(_execManData, (v) => _execManData = v),
        isClaro: isClaro,
        isNarrowLayout: isNarrowLayout,
      ),
      _DateField(
        label: 'Conclusão do Vão',
        value: _vaoConclusao,
        onPick: () => _pickDate(_vaoConclusao, (v) => _vaoConclusao = v),
        isClaro: isClaro,
        isNarrowLayout: isNarrowLayout,
      ),
      _txt(_numeracaoGgtController, 'Numeração GGT', isClaro: isClaro),
      _txt(_mapeamentoGgtController, 'Mapeamento GGT', isClaro: isClaro),
      _txt(_codigoGgtController, 'Código GGT Execução', isClaro: isClaro),
      _txt(
        _descricaoServicosController,
        'Descrição dos Serviços',
        maxLines: 2,
        isClaro: isClaro,
      ),
      _txt(_prioridadeController, 'Prioridade', isClaro: isClaro),
      _txt(_conferenciaController, 'Conferência do Vão', isClaro: isClaro),
      _txt(_pendManualController, 'Pend. Manual', isClaro: isClaro),
      _txt(_pendMecanizadoController, 'Pend. Mecanizado', isClaro: isClaro),
      _txt(_pendSeletivoController, 'Pend. Seletivo', isClaro: isClaro),
      _txt(_pendManualExtraController, 'Pend. Manual Extra', isClaro: isClaro),
      _txt(
        _pendMecanizadoExtraController,
        'Pend. Mecanizado Extra',
        isClaro: isClaro,
      ),
      _txt(
        _pendSeletivoExtraController,
        'Pend. Seletivo Extra',
        isClaro: isClaro,
      ),
      _txt(
        _pendenciasController,
        'Pendências na execução',
        maxLines: 3,
        isClaro: isClaro,
      ),
    ];

    return fields
        .map((w) => Padding(padding: const EdgeInsets.only(bottom: 8), child: w))
        .toList();
  }

  @override
  Widget build(BuildContext context) {
    if (_isTemaClaroExclusivo(context)) {
      return _buildClaroDialog(context);
    }
    return _buildLegacyDialog(context);
  }

  Widget _buildClaroDialog(BuildContext context) {
    final colors = context.tfColors;
    final radius = context.tfRadius;
    return _ClaroDialogShell(
      icon: Icons.edit_outlined,
      title: 'Editar Vão',
      bodyBuilder: (context, isNarrowLayout) => Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: _buildFormFields(
          isClaro: true,
          isNarrowLayout: isNarrowLayout,
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          style: TextButton.styleFrom(foregroundColor: colors.textSecondary),
          child: const Text('Cancelar'),
        ),
        ElevatedButton(
          onPressed: () => Navigator.of(context).pop(_buildPayload()),
          style: ElevatedButton.styleFrom(
            backgroundColor: colors.primary,
            foregroundColor: colors.primaryForeground,
            elevation: 0,
            shape: RoundedRectangleBorder(borderRadius: radius.borderSm),
          ),
          child: const Text('Salvar'),
        ),
      ],
    );
  }

  Widget _buildLegacyDialog(BuildContext context) {
    return AlertDialog(
      title: const Text('Editar Vão'),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: _buildFormFields(isClaro: false),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Cancelar'),
        ),
        ElevatedButton(
          onPressed: () => Navigator.of(context).pop(_buildPayload()),
          child: const Text('Salvar'),
        ),
      ],
    );
  }

  Widget _txt(
    TextEditingController c,
    String label, {
    bool isNumber = false,
    int maxLines = 1,
    bool isClaro = false,
  }) {
    if (isClaro) {
      final colors = context.tfColors;
      final typography = context.tfTypography;
      final radius = context.tfRadius;
      return TextField(
        controller: c,
        keyboardType: isNumber ? TextInputType.number : TextInputType.text,
        decoration: InputDecoration(
          labelText: label,
          filled: true,
          fillColor: colors.surface,
          labelStyle: typography.bodyMedium.copyWith(
            color: colors.textSecondary,
          ),
          border: OutlineInputBorder(
            borderRadius: radius.borderSm,
            borderSide: BorderSide(color: colors.borderDefault),
          ),
          enabledBorder: OutlineInputBorder(
            borderRadius: radius.borderSm,
            borderSide: BorderSide(color: colors.borderDefault),
          ),
          focusedBorder: OutlineInputBorder(
            borderRadius: radius.borderSm,
            borderSide: BorderSide(color: colors.borderFocus, width: 1.5),
          ),
        ),
        maxLines: maxLines,
      );
    }
    return TextField(
      controller: c,
      keyboardType: isNumber ? TextInputType.number : TextInputType.text,
      decoration: InputDecoration(
        labelText: label,
        border: const OutlineInputBorder(),
      ),
      maxLines: maxLines,
    );
  }

  double? _toDouble(String s) {
    final t = s.trim();
    if (t.isEmpty) return null;
    return double.tryParse(t.replaceAll(',', '.'));
  }
}

class _ClaroDialogShell extends StatelessWidget {
  final IconData icon;
  final String title;
  final String? subtitle;
  final Widget Function(BuildContext context, bool isNarrowLayout) bodyBuilder;
  final List<Widget> actions;

  const _ClaroDialogShell({
    required this.icon,
    required this.title,
    this.subtitle,
    required this.bodyBuilder,
    required this.actions,
  });

  @override
  Widget build(BuildContext context) {
    final colors = context.tfColors;
    final typography = context.tfTypography;
    final spacing = context.tfSpacing;
    final radius = context.tfRadius;

    final size = MediaQuery.sizeOf(context);
    final screenWidth = size.width;
    final screenHeight = size.height;
    final textScale = MediaQuery.textScalerOf(context).scale(1.0);
    final isCompact = screenWidth < TFBreakpoints.sm;
    final isNarrowLayout = isCompact || textScale >= 1.3;

    final horizontalInset = isCompact ? spacing.md : spacing.xxl;
    final verticalInset = isCompact ? spacing.md : spacing.xxl;
    final double availableWidth = screenWidth - (horizontalInset * 2);
    final double dialogWidth = availableWidth < 280.0
        ? (availableWidth > 0 ? availableWidth : 280.0)
        : (availableWidth > 620.0 ? 620.0 : availableWidth);
    final double availableHeight = screenHeight - (verticalInset * 2);
    final double ninetyPercentHeight = screenHeight * 0.90;
    final double dialogMaxHeight = availableHeight < ninetyPercentHeight
        ? availableHeight
        : ninetyPercentHeight;

    return Dialog(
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
                  isCompact ? spacing.md : spacing.xl,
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
                        icon,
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
                            title,
                            style: (isCompact
                                    ? typography.cardTitle
                                    : typography.sectionTitle)
                                .copyWith(
                                  color: colors.textPrimary,
                                  fontWeight: FontWeight.w700,
                                ),
                            softWrap: true,
                          ),
                          if (subtitle != null && subtitle!.isNotEmpty) ...[
                            SizedBox(height: spacing.xxs),
                            Text(
                              subtitle!,
                              style: typography.bodySmall.copyWith(
                                color: colors.textSecondary,
                                fontWeight: FontWeight.w600,
                              ),
                              softWrap: true,
                            ),
                          ],
                        ],
                      ),
                    ),
                    IconButton(
                      icon: Icon(
                        Icons.close,
                        size: 18,
                        color: colors.textSecondary,
                      ),
                      tooltip: 'Fechar',
                      visualDensity: VisualDensity.compact,
                      onPressed: () => Navigator.of(context).pop(),
                    ),
                  ],
                ),
              ),
              Divider(height: 1, thickness: 1, color: colors.borderSubtle),
              Flexible(
                child: SingleChildScrollView(
                  padding: EdgeInsets.all(isCompact ? spacing.md : spacing.xl),
                  child: bodyBuilder(context, isNarrowLayout),
                ),
              ),
              Divider(height: 1, thickness: 1, color: colors.borderSubtle),
              Container(
                color: colors.background,
                padding: EdgeInsets.symmetric(
                  horizontal: isCompact ? spacing.md : spacing.xl,
                  vertical: isCompact ? spacing.sm : spacing.md,
                ),
                child: Wrap(
                  spacing: spacing.sm,
                  runSpacing: spacing.sm,
                  alignment: WrapAlignment.end,
                  children: actions,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _DateField extends StatelessWidget {
  final String label;
  final DateTime? value;
  final VoidCallback onPick;
  final bool isClaro;
  final bool isNarrowLayout;
  const _DateField({
    required this.label,
    required this.value,
    required this.onPick,
    this.isClaro = false,
    this.isNarrowLayout = false,
  });

  @override
  Widget build(BuildContext context) {
    final text = value == null
        ? 'Selecione'
        : '${value!.day.toString().padLeft(2, '0')}/${value!.month.toString().padLeft(2, '0')}/${value!.year}';
    if (!isClaro) {
      return Row(
        children: [
          Expanded(child: Text(label)),
          TextButton(onPressed: onPick, child: Text(text)),
        ],
      );
    }

    final colors = context.tfColors;
    final typography = context.tfTypography;
    final spacing = context.tfSpacing;
    final radius = context.tfRadius;

    final actionButton = TextButton.icon(
      onPressed: onPick,
      style: TextButton.styleFrom(
        foregroundColor: colors.primary,
        padding: EdgeInsets.symmetric(
          horizontal: spacing.sm,
          vertical: spacing.xs,
        ),
        minimumSize: const Size(0, 36),
        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
      ),
      icon: const Icon(Icons.calendar_today, size: 15),
      label: Text(text, softWrap: true),
    );

    return Container(
      padding: EdgeInsets.symmetric(
        horizontal: spacing.md,
        vertical: spacing.xs + 2,
      ),
      decoration: BoxDecoration(
        color: colors.background,
        borderRadius: radius.borderSm,
        border: Border.all(color: colors.borderSubtle),
      ),
      child: isNarrowLayout
          ? Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  label,
                  style: typography.labelMedium.copyWith(
                    color: colors.textSecondary,
                    fontWeight: FontWeight.w600,
                  ),
                  softWrap: true,
                ),
                SizedBox(height: spacing.xs),
                actionButton,
              ],
            )
          : Row(
              children: [
                Expanded(
                  child: Text(
                    label,
                    style: typography.bodyMedium.copyWith(
                      color: colors.textPrimary,
                    ),
                    softWrap: true,
                  ),
                ),
                SizedBox(width: spacing.sm),
                actionButton,
              ],
            ),
    );
  }
}

class _VerVaoDialog extends StatelessWidget {
  final Map<String, dynamic> vao;
  const _VerVaoDialog({required this.vao});

  static const Map<String, String> _labels = {
    'lt': 'LT',
    'est_codigo': 'Estrutura',
    'familia': 'Família',
    'tipo': 'Tipo',
    'progressiva': 'Progressiva',
    'vao_m': 'Vão (m)',
    'altura_util_m': 'Altura útil (m)',
    'deflexao': 'Deflexão',
    'equipe': 'Equipe',
    'geo_lat': 'Geo Lat',
    'geo_lon': 'Geo Lon',
    'numeracao_antiga': 'Numeração antiga',
    'vao_frente_m': 'Extensão',
    'vao_largura_m': 'Largura',
    'map_mec_extensao_m': 'Map. Mec Ext (m)',
    'map_mec_largura_m': 'Map. Mec Larg (m)',
    'map_data': 'Data do mapeamento',
    'execucao_mec_data_inicio': 'Exec. Mec. Data Início',
    'execucao_mec_data_fim': 'Exec. Mec. Data Fim',
    'execucao_man_data_inicio': 'Exec. Man. Data Início',
    'execucao_man_data_fim': 'Exec. Man. Data Fim',
    'map_man_extensao_m': 'Map. Man Ext (m)',
    'map_man_largura_m': 'Map. Man Larg (m)',
    'exec_mec_extensao_m': 'Exec. Mec Ext (m)',
    'exec_mec_largura_m': 'Exec. Mec Larg (m)',
    'exec_mec_data': 'Exec. Mec Data',
    'exec_man_extensao_m': 'Exec. Man Ext (m)',
    'exec_man_largura_m': 'Exec. Man Larg (m)',
    'exec_man_data': 'Exec. Man Data',
    'vao_data_conclusao': 'Conclusão do Vão',
    'roco_concluido': 'Roço concluído',
    'numeracao_ggt': 'Numeração GGT',
    'mapeamento_ggt': 'Mapeamento GGT',
    'codigo_ggt_execucao': 'Código GGT Execução',
    'descricao_servicos': 'Descrição Serviços',
    'prioridade': 'Prioridade',
    'conferencia_vao': 'Conf. Vão',
    'pend_manual': 'Pend. Manual',
    'pend_mecanizado': 'Pend. Mecanizado',
    'pend_seletivo': 'Pend. Seletivo',
    'pend_manual_extra': 'Pend. Manual Extra',
    'pend_mecanizado_extra': 'Pend. Mecanizado Extra',
    'pend_seletivo_extra': 'Pend. Seletivo Extra',
    'pendencias_execucao': 'Pendências Execução',
  };

  static const List<String> _estruturaKeys = [
    'lt',
    'est_codigo',
    'familia',
    'tipo',
    'progressiva',
    'vao_m',
    'altura_util_m',
    'deflexao',
    'equipe',
    'geo_lat',
    'geo_lon',
    'numeracao_antiga',
  ];

  static const List<String> _mapeamentoKeys = [
    'vao_frente_m',
    'vao_largura_m',
    'map_mec_extensao_m',
    'map_mec_largura_m',
    'map_data',
    'execucao_mec_data_inicio',
    'execucao_mec_data_fim',
    'execucao_man_data_inicio',
    'execucao_man_data_fim',
    'map_man_extensao_m',
    'map_man_largura_m',
    'exec_mec_extensao_m',
    'exec_mec_largura_m',
    'exec_mec_data',
    'exec_man_extensao_m',
    'exec_man_largura_m',
    'exec_man_data',
    'vao_data_conclusao',
    'roco_concluido',
    'numeracao_ggt',
    'mapeamento_ggt',
    'codigo_ggt_execucao',
    'descricao_servicos',
    'prioridade',
    'conferencia_vao',
    'pend_manual',
    'pend_mecanizado',
    'pend_seletivo',
    'pend_manual_extra',
    'pend_mecanizado_extra',
    'pend_seletivo_extra',
    'pendencias_execucao',
  ];

  String _fmt(dynamic v) => v == null ? '' : v.toString();
  String _fmtNum(dynamic v) {
    if (v == null) return '';
    if (v is num) return v.round().toString();
    return v.toString();
  }

  String _fmtDate(dynamic v) {
    if (v == null) return '';
    final dt = v is DateTime ? v : DateTime.tryParse(v.toString());
    if (dt == null) return '';
    return '${dt.day.toString().padLeft(2, '0')}/${dt.month.toString().padLeft(2, '0')}/${dt.year}';
  }

  String _formatFieldValue(String k, dynamic val) {
    if (k.contains('_m')) {
      return _fmtNum(val);
    } else if (k.contains('data')) {
      return _fmtDate(val);
    } else if (k == 'roco_concluido') {
      return val == true ? 'Sim' : 'Não';
    }
    return _fmt(val);
  }

  @override
  Widget build(BuildContext context) {
    if (_isTemaClaroExclusivo(context)) {
      return _buildClaroDialog(context);
    }
    return _buildLegacyDialog(context);
  }

  Widget _buildClaroDialog(BuildContext context) {
    final colors = context.tfColors;
    final typography = context.tfTypography;
    final spacing = context.tfSpacing;
    final radius = context.tfRadius;

    final linhaNome =
        (vao['linhas_transmissao']?['nome'] ?? _fmt(vao['lt'])).toString();
    final est = _fmt(vao['est_codigo']);

    Widget? buildSectionCard(
      String title,
      IconData icon,
      List<String> keys,
      bool isNarrowLayout,
    ) {
      final entries = <(String, String)>[];
      for (final k in keys) {
        final val = vao[k];
        if (val == null || val.toString().trim().isEmpty) continue;
        entries.add((_labels[k] ?? k, _formatFieldValue(k, val)));
      }
      if (entries.isEmpty) return null;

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
                    softWrap: true,
                  ),
                ),
              ],
            ),
            SizedBox(height: spacing.sm),
            Divider(height: 1, thickness: 1, color: colors.borderSubtle),
            SizedBox(height: spacing.xs),
            for (int i = 0; i < entries.length; i++) ...[
              Padding(
                padding: EdgeInsets.symmetric(vertical: spacing.xs + 2),
                child: isNarrowLayout
                    ? Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            entries[i].$1,
                            style: typography.labelMedium.copyWith(
                              color: colors.textSecondary,
                              fontWeight: FontWeight.w600,
                            ),
                            softWrap: true,
                          ),
                          SizedBox(height: spacing.xxs),
                          Text(
                            entries[i].$2,
                            style: typography.bodyMedium.copyWith(
                              color: colors.textPrimary,
                            ),
                            softWrap: true,
                          ),
                        ],
                      )
                    : Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          SizedBox(
                            width: 176,
                            child: Text(
                              entries[i].$1,
                              style: typography.bodyMedium.copyWith(
                                fontWeight: FontWeight.w600,
                                color: colors.textSecondary,
                              ),
                              softWrap: true,
                            ),
                          ),
                          SizedBox(width: spacing.md),
                          Expanded(
                            child: Text(
                              entries[i].$2,
                              style: typography.bodyMedium.copyWith(
                                color: colors.textPrimary,
                              ),
                              softWrap: true,
                            ),
                          ),
                        ],
                      ),
              ),
              if (i < entries.length - 1)
                Divider(height: 1, thickness: 1, color: colors.borderSubtle),
            ],
          ],
        ),
      );
    }

    return _ClaroDialogShell(
      icon: Icons.visibility_outlined,
      title: 'Vão $est',
      subtitle: linhaNome.isNotEmpty ? 'Linha: $linhaNome' : null,
      bodyBuilder: (context, isNarrowLayout) {
        final estruturaSection = buildSectionCard(
          'Estrutura',
          Icons.electrical_services_outlined,
          _estruturaKeys,
          isNarrowLayout,
        );
        final mapeamentoSection = buildSectionCard(
          'Mapeamento',
          Icons.forest_outlined,
          _mapeamentoKeys,
          isNarrowLayout,
        );
        final sections = <Widget>[
          if (estruturaSection != null) estruturaSection,
          if (mapeamentoSection != null) mapeamentoSection,
        ];
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: [
            for (int i = 0; i < sections.length; i++) ...[
              sections[i],
              if (i < sections.length - 1) SizedBox(height: spacing.md),
            ],
          ],
        );
      },
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          style: TextButton.styleFrom(foregroundColor: colors.primary),
          child: const Text('Fechar'),
        ),
      ],
    );
  }

  Widget _buildLegacyDialog(BuildContext context) {
    final linhaNome = vao['linhas_transmissao']?['nome'] ?? _fmt(vao['lt']);
    final est = _fmt(vao['est_codigo']);

    List<Widget> buildSection(String title, List<String> keys) {
      final rows = <Widget>[];
      for (final k in keys) {
        final val = vao[k];
        if (val == null || val.toString().trim().isEmpty) continue;
        final display = _formatFieldValue(k, val);
        rows.add(
          Padding(
            padding: const EdgeInsets.only(bottom: 6),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SizedBox(
                  width: 160,
                  child: Text(
                    _labels[k] ?? k,
                    style: const TextStyle(fontWeight: FontWeight.w600),
                  ),
                ),
                Expanded(child: Text(display)),
              ],
            ),
          ),
        );
      }
      if (rows.isEmpty) return [];
      return [
        Padding(
          padding: const EdgeInsets.only(top: 8, bottom: 4),
          child: Text(
            title,
            style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15),
          ),
        ),
        ...rows,
      ];
    }

    return AlertDialog(
      title: Text('Vão $est'),
      content: SizedBox(
        width: 520,
        child: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (linhaNome.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: Text(
                    'Linha: $linhaNome',
                    style: const TextStyle(fontWeight: FontWeight.w600),
                  ),
                ),
              ...buildSection('Estrutura', _estruturaKeys),
              ...buildSection('Mapeamento', _mapeamentoKeys),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Fechar'),
        ),
      ],
    );
  }
}
