import 'dart:io';
import 'dart:math' as math;
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import '../../application/controllers/upload_controller.dart';
import '../../application/controllers/gallery_controller.dart';
import '../../data/models/segment.dart';
import '../../data/models/room.dart';
import '../../data/models/status_album.dart';
import '../../data/repositories/supabase_media_repository.dart';
import '../../util/user_locais_helper.dart';
import '../../../../services/auth_service_simples.dart';
import '../../../../services/regional_service.dart';
import '../../../../services/divisao_service.dart';
import '../../../../models/regional.dart';
import '../../../../models/divisao.dart';
import '../../../../models/local.dart';
import 'package:dropdown_search/dropdown_search.dart';
import '../../../../design_system/taskflow_design_system.dart';
import '../widgets/status_badge.dart';

/// Conjunto local de referências hierárquicas utilizado pelo formulário de upload.
class UploadReferencesData {
  final List<Regional> regionais;
  final List<Divisao> divisoes;
  final List<Segment> segments;
  final List<Local> locais;
  final List<Room> rooms;

  const UploadReferencesData({
    this.regionais = const [],
    this.divisoes = const [],
    this.segments = const [],
    this.locais = const [],
    this.rooms = const [],
  });
}

/// Página TFDS para upload de imagens técnicas e fotos operacionais.
class UploadPage extends StatefulWidget {
  final UploadController? controller;
  final Future<UploadReferencesData> Function()? loadReferencesOverride;
  final Future<List<Room>> Function(Local local)? loadRoomsForLocalOverride;
  final Future<List<String>> Function(String localInstalacaoSap)?
      loadEquipmentIdsOverride;
  final Future<Room> Function(Local local, String roomName)? addRoomOverride;
  final Widget Function(BuildContext context, XFile file)? imagePreviewBuilder;
  final Duration successPopDelay;

  const UploadPage({
    super.key,
    this.controller,
    this.loadReferencesOverride,
    this.loadRoomsForLocalOverride,
    this.loadEquipmentIdsOverride,
    this.addRoomOverride,
    this.imagePreviewBuilder,
    this.successPopDelay = const Duration(milliseconds: 600),
  });

  @override
  State<UploadPage> createState() => _UploadPageState();
}

class _UploadPageState extends State<UploadPage> {
  late final UploadController _uploadController;
  late final bool _ownsUploadController;
  GalleryController? _galleryController;
  final _formKey = GlobalKey<FormState>();
  final _titleController = TextEditingController();
  final _descriptionController = TextEditingController();
  final _tagController = TextEditingController();
  SupabaseMediaRepository? _mediaRepositoryInstance;
  SupabaseMediaRepository get _mediaRepository =>
      _mediaRepositoryInstance ??= SupabaseMediaRepository();

  List<Regional> _regionais = [];
  List<Divisao> _divisoes = [];
  List<Segment> _segments = [];
  List<Local> _locais = [];
  List<Room> _rooms = [];
  bool _loadingReferences = false;

  @override
  void initState() {
    super.initState();
    _ownsUploadController = widget.controller == null;
    _uploadController = widget.controller ?? UploadController();
    _uploadController.addListener(_onUploadControllerChanged);
    if (_ownsUploadController && widget.loadReferencesOverride == null) {
      _galleryController = GalleryController();
    }
    _loadReferences();
    _uploadController.loadStatusAlbums();
  }

  @override
  void dispose() {
    _uploadController.removeListener(_onUploadControllerChanged);
    if (_ownsUploadController) {
      _uploadController.dispose();
    }
    _galleryController?.dispose();
    _titleController.dispose();
    _descriptionController.dispose();
    _tagController.dispose();
    super.dispose();
  }

  bool _isClaroTheme(BuildContext context) {
    if (Theme.of(context).brightness != Brightness.light) {
      return false;
    }
    final colors = context.tfColors;
    final isAxia = colors.primary == TFPrimitiveColors.axiaBlue ||
        colors.background == TFPrimitiveColors.axiaOffWhite ||
        colors.textPrimary == TFPrimitiveColors.axiaNavy;
    return !isAxia;
  }

  double _measureSingleLineWidth(
    BuildContext context,
    String text,
    TextStyle style,
  ) {
    final painter = TextPainter(
      text: TextSpan(text: text, style: style),
      maxLines: 1,
      textDirection: Directionality.of(context),
      textScaler: MediaQuery.textScalerOf(context),
      locale: Localizations.maybeLocaleOf(context),
    )..layout();
    final width = painter.width;
    painter.dispose();
    return width;
  }

  double _estimateMediumButtonWidth(
    BuildContext context, {
    required String label,
    required bool hasLeadingIcon,
  }) {
    final spacing = context.tfSpacing;
    final typography = context.tfTypography;
    final density = context.tfDensity;

    final double minWidth = switch (density.mode) {
      TFDensityMode.dense => 34.0,
      TFDensityMode.comfortable => 44.0,
      TFDensityMode.compact => 40.0,
    };
    final double horizontalPadding = math.min(spacing.base, spacing.md) * 2;
    final effectiveStyle =
        DefaultTextStyle.of(context).style.merge(typography.labelMedium);
    final textWidth = _measureSingleLineWidth(context, label, effectiveStyle);
    final iconWidth = hasLeadingIcon ? (18.0 + spacing.sm) : 0.0;
    return math.max(minWidth, textWidth + iconWidth + horizontalPadding + 6.0);
  }

  Future<void> _pickImages({required bool fromCamera}) async {
    try {
      await _uploadController.pickImages(fromCamera: fromCamera);
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              _uploadController.error ?? 'Erro ao selecionar imagens: $e',
            ),
            backgroundColor: Colors.red,
          ),
        );
      }
    }
  }

  void _onUploadControllerChanged() {
    if (mounted) {
      setState(() {});
    }
  }

  Future<void> _loadReferences() async {
    if (!mounted) return;

    setState(() => _loadingReferences = true);
    try {
      if (widget.loadReferencesOverride != null) {
        final data = await widget.loadReferencesOverride!();
        if (!mounted) return;

        _regionais = List<Regional>.from(data.regionais);
        if (_regionais.length == 1) {
          _uploadController.setRegionalId(_regionais.first.id);
        }

        if (_uploadController.selectedRegionalId != null) {
          _divisoes = data.divisoes
              .where(
                (d) =>
                    d.regionalId == _uploadController.selectedRegionalId ||
                    d.atuaNaRegional(_uploadController.selectedRegionalId),
              )
              .toList();
        } else {
          _divisoes = List<Divisao>.from(data.divisoes);
        }
        if (_divisoes.length == 1) {
          _uploadController.setDivisaoId(_divisoes.first.id);
        }

        if (_uploadController.selectedDivisaoId != null) {
          final selectedDivisao = _divisoes
              .where((d) => d.id == _uploadController.selectedDivisaoId)
              .toList();
          final segmentoIdsDaDivisao = selectedDivisao.isNotEmpty
              ? List<String>.from(selectedDivisao.first.segmentoIds)
              : <String>[];
          if (segmentoIdsDaDivisao.isNotEmpty) {
            final filteredSegments = data.segments
                .where(
                  (s) =>
                      segmentoIdsDaDivisao.contains(s.id) ||
                      (s.segmentoId != null &&
                          segmentoIdsDaDivisao.contains(s.segmentoId)),
                )
                .toList();
            _segments = filteredSegments.isNotEmpty
                ? filteredSegments
                : List<Segment>.from(data.segments);
          } else {
            _segments = List<Segment>.from(data.segments);
          }
        } else {
          _segments = List<Segment>.from(data.segments);
        }
        if (_segments.length == 1) {
          _uploadController.setSegmentId(_segments.first.id);
        }

        _locais = List<Local>.from(data.locais);

        if (_uploadController.selectedLocalId != null) {
          final selectedLocalList = _locais
              .where((l) => l.id == _uploadController.selectedLocalId)
              .toList();
          if (selectedLocalList.isNotEmpty &&
              widget.loadRoomsForLocalOverride != null) {
            _rooms =
                await widget.loadRoomsForLocalOverride!(selectedLocalList.first);
          } else {
            _rooms = List<Room>.from(data.rooms);
          }
        } else {
          _rooms = List<Room>.from(data.rooms);
        }

        if (mounted) {
          setState(() {
            _loadingReferences = false;
          });
        }
        return;
      }

      final repository = SupabaseMediaRepository();
      final regionalService = RegionalService();
      final divisaoService = DivisaoService();
      final authService = AuthServiceSimples();
      final usuario = authService.currentUser;
      final userRegionalIds = usuario?.regionalIds;
      final userDivisaoIds = usuario?.divisaoIds;
      final userSegmentoIds = usuario?.segmentoIds;
      final isRootOrNoProfile = (usuario?.isRoot ?? false) ||
          ((userRegionalIds?.isEmpty ?? true) && (userDivisaoIds?.isEmpty ?? true) && (userSegmentoIds?.isEmpty ?? true));

      final allRegionais = await regionalService.getAllRegionais();
      _regionais = isRootOrNoProfile || (userRegionalIds?.isEmpty ?? true)
          ? allRegionais
          : allRegionais.where((r) => userRegionalIds!.contains(r.id)).toList();
      if (_regionais.length == 1) {
        _uploadController.setRegionalId(_regionais.first.id);
      }

      if (!mounted) return;

      final allDivisoes = await divisaoService.getAllDivisoes();
      if (_uploadController.selectedRegionalId != null) {
        _divisoes = allDivisoes
            .where((d) => d.regionalId == _uploadController.selectedRegionalId)
            .toList();
        if (!isRootOrNoProfile && (userDivisaoIds?.isNotEmpty ?? false)) {
          _divisoes = _divisoes.where((d) => userDivisaoIds!.contains(d.id)).toList();
        }
      } else {
        _divisoes = isRootOrNoProfile || (userDivisaoIds?.isEmpty ?? true)
            ? allDivisoes
            : allDivisoes.where((d) => userDivisaoIds!.contains(d.id)).toList();
      }
      if (_divisoes.length == 1) {
        _uploadController.setDivisaoId(_divisoes.first.id);
      }

      if (!mounted) return;

      final segmentoIdsList = userSegmentoIds != null ? List<String>.from(userSegmentoIds) : null;
      if (_uploadController.selectedDivisaoId != null) {
        final selectedDivisao = _divisoes.where((d) => d.id == _uploadController.selectedDivisaoId).toList();
        final segmentoIdsDaDivisao = selectedDivisao.isNotEmpty ? List<String>.from(selectedDivisao.first.segmentoIds) : <String>[];
        _segments = await repository.getSegments(
          userSegmentoIds: segmentoIdsDaDivisao.isEmpty
              ? (isRootOrNoProfile ? null : segmentoIdsList)
              : (isRootOrNoProfile ? segmentoIdsDaDivisao : segmentoIdsDaDivisao.where((id) => segmentoIdsList?.contains(id) ?? false).toList()),
        );
        if (segmentoIdsDaDivisao.isNotEmpty && _segments.isEmpty) {
          _segments = await repository.getSegments(userSegmentoIds: segmentoIdsDaDivisao);
        }
      } else {
        _segments = await repository.getSegments(
          userSegmentoIds: isRootOrNoProfile || (segmentoIdsList?.isEmpty ?? true) ? null : segmentoIdsList,
        );
      }
      if (_segments.length == 1) {
        _uploadController.setSegmentId(_segments.first.id);
      }

      if (!mounted) return;

      _locais = await getLocaisForUsuario(usuario);

      if (!mounted) return;

      if (_uploadController.selectedLocalId != null) {
        final selectedLocalList = _locais.where((l) => l.id == _uploadController.selectedLocalId).toList();
        if (selectedLocalList.isNotEmpty && selectedLocalList.first.localInstalacaoSap != null) {
          _rooms = await repository.getRooms(
            localInstalacao: selectedLocalList.first.localInstalacaoSap,
            userLocalNames: null,
          );
        }
      }

      if (mounted) {
        setState(() {
          _loadingReferences = false;
        });
      }
    } catch (e) {
      debugPrint('Erro ao carregar referências: $e');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Erro ao carregar referências: $e'),
            backgroundColor: Colors.red,
          ),
        );
        setState(() {
          _loadingReferences = false;
        });
      }
    }
  }

  Future<void> _handleRegionalChanged(String? regionalId) async {
    if (!mounted) return;
    _uploadController.setRegionalId(regionalId);
    await _loadReferences();
  }

  Future<void> _handleDivisaoChanged(String? divisaoId) async {
    if (!mounted) return;
    _uploadController.setDivisaoId(divisaoId);
    await _loadReferences();
  }

  Future<void> _handleSegmentChanged(String? segmentId) async {
    if (!mounted) return;
    _uploadController.setSegmentId(segmentId);
    _rooms = [];
    if (mounted) setState(() {});
  }

  Future<void> _handleLocalChanged(String? localId) async {
    if (!mounted) return;
    _uploadController.setLocalId(localId);
    if (localId != null) {
      final selectedLocalList = _locais.where((l) => l.id == localId).toList();
      if (selectedLocalList.isNotEmpty) {
        final selectedLocal = selectedLocalList.first;
        final localSap = selectedLocal.localInstalacaoSap;
        if (widget.loadRoomsForLocalOverride != null) {
          _uploadController.setRoomId(null);
          _rooms = await widget.loadRoomsForLocalOverride!(selectedLocal);
          if (widget.loadEquipmentIdsOverride != null &&
              localSap != null &&
              localSap.trim().isNotEmpty) {
            final equipmentIds =
                await widget.loadEquipmentIdsOverride!(localSap);
            _uploadController.setEquipmentId(
              equipmentIds.isNotEmpty ? equipmentIds.first : null,
            );
          }
        } else if (localSap != null && localSap.trim().isNotEmpty) {
          _uploadController.setRoomId(null);
          _rooms = await _mediaRepository.getRooms(
            localInstalacao: localSap,
            userLocalNames: null,
          );
          final equipmentIds = widget.loadEquipmentIdsOverride != null
              ? await widget.loadEquipmentIdsOverride!(localSap)
              : await _mediaRepository
                  .getEquipmentIdsForLocalInstalacaoSap(localSap);
          _uploadController.setEquipmentId(
            equipmentIds.isNotEmpty ? equipmentIds.first : null,
          );
        }
      }
      if (mounted) setState(() {});
    } else {
      _rooms = [];
      _uploadController.setRoomId(null);
      _uploadController.setEquipmentId(null);
      if (mounted) setState(() {});
    }
  }

  void _addTag() {
    final tag = _tagController.text.trim();
    if (tag.isNotEmpty) {
      _uploadController.addTag(tag);
      _tagController.clear();
    }
  }

  Future<void> _handleUpload() async {
    if (!_formKey.currentState!.validate()) {
      return;
    }

    if (_uploadController.selectedFiles.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Selecione pelo menos uma imagem para upload.'),
          backgroundColor: Colors.orange,
        ),
      );
      return;
    }

    if (!mounted) return;

    _uploadController.setTitle(_titleController.text);
    _uploadController.setDescription(_descriptionController.text);

    try {
      final success = await _uploadController.uploadAll();

      if (!mounted) return;

      if (success) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Imagens salvas com sucesso!'),
            backgroundColor: Color(0xFF10b981),
          ),
        );
        if (widget.successPopDelay > Duration.zero) {
          await Future.delayed(widget.successPopDelay);
        }
        if (mounted) {
          Navigator.of(context).pop(true);
        }
      } else if (_uploadController.error != null) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(_uploadController.error!),
            backgroundColor: Colors.red,
            duration: const Duration(seconds: 5),
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Erro ao fazer upload: $e'),
            backgroundColor: Colors.red,
          ),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.tfColors;
    final typography = context.tfTypography;
    final spacing = context.tfSpacing;
    final isMobile = TFBreakpoints.isMobile(context);
    final isClaro = _isClaroTheme(context);
    final width = MediaQuery.of(context).size.width;
    final textScale = MediaQuery.textScalerOf(context).scale(14.0) / 14.0;
    final useSingleColumn =
        isClaro ? (isMobile || (width < 1024 && textScale > 1.2)) : isMobile;
    final isCompactWidth = isClaro && width < 400;
    final scrollHeaderWithContent =
        isClaro && (isCompactWidth || textScale >= 1.5);

    final header = TFPageHeader(
      title: 'Adicionar Imagens Técnicas',
      subtitle: 'Upload de fotos de ativos, anomalias e registros operacionais.',
      leading: TFIconButton(
        icon: TFIcons.chevronLeft,
        tooltip: 'Voltar',
        variant: TFIconButtonVariant.subtle,
        onPressed: () => Navigator.of(context).pop(),
      ),
    );

    final claroHeader = Container(
      width: double.infinity,
      decoration: BoxDecoration(
        color: colors.surface,
        border: Border(
          top: const BorderSide(
            color: TFPrimitiveColors.navy800,
            width: 3,
          ),
          bottom: BorderSide(color: colors.borderSubtle),
        ),
      ),
      padding: EdgeInsets.fromLTRB(
        isCompactWidth ? spacing.md : spacing.lg,
        spacing.sm,
        isCompactWidth ? spacing.md : spacing.lg,
        0,
      ),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 1280),
          child: header,
        ),
      ),
    );

    final formBody = Padding(
      padding: EdgeInsets.all(
        isCompactWidth ? spacing.md : spacing.lg,
      ),
      child: Center(
        child: Container(
          constraints: const BoxConstraints(maxWidth: 1280),
          child: Form(
            key: _formKey,
            child: useSingleColumn
                ? _buildMobileLayout(colors, typography, spacing)
                : _buildDesktopLayout(colors, typography, spacing),
          ),
        ),
      ),
    );

    return Scaffold(
      backgroundColor: colors.background,
      body: _uploadController.isUploading
          ? _buildUploadProgress(colors, typography, spacing)
          : scrollHeaderWithContent
              ? SingleChildScrollView(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      claroHeader,
                      formBody,
                    ],
                  ),
                )
              : Column(
                  children: [
                    if (isClaro) claroHeader else header,
                    Expanded(
                      child: SingleChildScrollView(
                        child: formBody,
                      ),
                    ),
                  ],
                ),
    );
  }

  Widget _buildUploadProgress(
    TFSemanticColors colors,
    TFTypography typography,
    TFSpacing spacing,
  ) {
    final isClaro = _isClaroTheme(context);
    final isCompactWidth = isClaro && MediaQuery.of(context).size.width < 400;

    final progressCard = TFCard(
      padding: isCompactWidth ? EdgeInsets.all(spacing.md) : null,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const TFLoading(message: 'Enviando imagens...'),
          SizedBox(height: spacing.lg),
          ..._uploadController.uploadProgress.map((progress) => Padding(
                padding: EdgeInsets.symmetric(vertical: spacing.xs),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    ClipRRect(
                      borderRadius: TFRadius.borderRadiusFull,
                      child: LinearProgressIndicator(
                        value: progress.progress,
                        backgroundColor: colors.surfaceSecondary,
                        valueColor: AlwaysStoppedAnimation<Color>(
                          isClaro ? TFPrimitiveColors.navy800 : colors.primary,
                        ),
                        minHeight: 6,
                      ),
                    ),
                    SizedBox(height: spacing.xxs),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Expanded(
                          child: Text(
                            progress.fileName,
                            style: typography.bodySmall.copyWith(color: colors.textSecondary),
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        if (isClaro) SizedBox(width: spacing.sm),
                        Text(
                          '${(progress.progress * 100).toInt()}%',
                          style: typography.bodySmall.copyWith(
                            color: colors.textPrimary,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ),
                    if (progress.error != null)
                      Text(
                        progress.error!,
                        softWrap: true,
                        style: typography.bodySmall.copyWith(color: colors.danger),
                      ),
                  ],
                ),
              )),
        ],
      ),
    );

    if (isClaro) {
      return Center(
        child: SingleChildScrollView(
          padding: EdgeInsets.all(isCompactWidth ? spacing.md : spacing.xl),
          child: Container(
            constraints: const BoxConstraints(maxWidth: 480),
            child: progressCard,
          ),
        ),
      );
    }

    return Center(
      child: Container(
        constraints: const BoxConstraints(maxWidth: 480),
        padding: EdgeInsets.all(spacing.xl),
        child: progressCard,
      ),
    );
  }

  Widget _buildMobileLayout(
    TFSemanticColors colors,
    TFTypography typography,
    TFSpacing spacing,
  ) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _buildImagePicker(colors, typography, spacing),
        SizedBox(height: spacing.lg),
        _buildImagePreviews(colors, typography, spacing),
        SizedBox(height: spacing.lg),
        _buildFormFields(colors, typography, spacing),
        SizedBox(height: spacing.lg),
        _buildActionButtons(spacing),
        SizedBox(height: spacing.lg),
        _buildInfoCard(colors, typography, spacing),
      ],
    );
  }

  Widget _buildDesktopLayout(
    TFSemanticColors colors,
    TFTypography typography,
    TFSpacing spacing,
  ) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          flex: 7,
          child: Column(
            children: [
              _buildImagePicker(colors, typography, spacing),
              SizedBox(height: spacing.lg),
              _buildImagePreviews(colors, typography, spacing),
            ],
          ),
        ),
        SizedBox(width: spacing.xl),
        Expanded(
          flex: 5,
          child: Column(
            children: [
              _buildFormFields(colors, typography, spacing),
              SizedBox(height: spacing.lg),
              _buildActionButtons(spacing),
              SizedBox(height: spacing.lg),
              _buildInfoCard(colors, typography, spacing),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildClaroPickerActions(TFSpacing spacing) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final galeriaWidth = _estimateMediumButtonWidth(
          context,
          label: 'Galeria',
          hasLeadingIcon: true,
        );
        final cameraWidth = _estimateMediumButtonWidth(
          context,
          label: 'Câmera',
          hasLeadingIcon: true,
        );
        final fitsInRow = constraints.maxWidth.isFinite &&
            (galeriaWidth + spacing.md + cameraWidth + 4.0) <=
                constraints.maxWidth;

        if (fitsInRow) {
          return Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              TFButton(
                label: 'Galeria',
                leadingIcon: Icons.folder_open_rounded,
                variant: TFButtonVariant.secondary,
                allowMultiline: true,
                onPressed: () => _pickImages(fromCamera: false),
              ),
              SizedBox(width: spacing.md),
              TFButton(
                label: 'Câmera',
                leadingIcon: Icons.camera_alt_outlined,
                variant: TFButtonVariant.secondary,
                allowMultiline: true,
                onPressed: () => _pickImages(fromCamera: true),
              ),
            ],
          );
        }

        return Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            TFButton(
              label: 'Galeria',
              leadingIcon: Icons.folder_open_rounded,
              variant: TFButtonVariant.secondary,
              fullWidth: true,
              allowMultiline: true,
              onPressed: () => _pickImages(fromCamera: false),
            ),
            SizedBox(height: spacing.sm),
            TFButton(
              label: 'Câmera',
              leadingIcon: Icons.camera_alt_outlined,
              variant: TFButtonVariant.secondary,
              fullWidth: true,
              allowMultiline: true,
              onPressed: () => _pickImages(fromCamera: true),
            ),
          ],
        );
      },
    );
  }

  Widget _buildImagePicker(
    TFSemanticColors colors,
    TFTypography typography,
    TFSpacing spacing,
  ) {
    final isClaro = _isClaroTheme(context);
    final isCompactWidth = isClaro && MediaQuery.of(context).size.width < 400;

    return TFCard(
      padding: isCompactWidth ? EdgeInsets.all(spacing.md) : null,
      child: InkWell(
        onTap: () => _pickImages(fromCamera: false),
        borderRadius: TFRadius.borderRadiusMd,
        child: Container(
          padding: EdgeInsets.symmetric(
            vertical: isCompactWidth ? spacing.lg : spacing.xxl,
            horizontal: isCompactWidth ? spacing.md : spacing.lg,
          ),
          decoration: BoxDecoration(
            color: isClaro
                ? TFPrimitiveColors.navy50.withValues(alpha: 0.45)
                : null,
            borderRadius: TFRadius.borderRadiusMd,
            border: Border.all(
              color: isClaro
                  ? TFPrimitiveColors.navy800.withValues(alpha: 0.24)
                  : colors.borderDefault,
              style: BorderStyle.solid,
            ),
          ),
          child: Column(
            children: [
              Container(
                width: 64,
                height: 64,
                decoration: BoxDecoration(
                  color: isClaro
                      ? TFPrimitiveColors.navy800.withValues(alpha: 0.10)
                      : colors.primary.withValues(alpha: 0.12),
                  borderRadius: TFRadius.borderRadiusLg,
                ),
                child: Icon(
                  TFIcons.upload,
                  size: 32,
                  color: isClaro ? TFPrimitiveColors.navy800 : colors.primary,
                ),
              ),
              SizedBox(height: spacing.md),
              Text(
                'Upload de Imagens Técnicas',
                textAlign: isClaro ? TextAlign.center : null,
                style: typography.cardTitle.copyWith(
                  color: isClaro ? TFPrimitiveColors.navy900 : colors.textPrimary,
                ),
              ),
              SizedBox(height: spacing.xs),
              Text(
                'Selecione ou capture fotos de inspeção e anomalias. Formatos: JPG, PNG, WEBP.',
                style: typography.bodyMedium.copyWith(color: colors.textSecondary),
                textAlign: TextAlign.center,
              ),
              SizedBox(height: spacing.lg),
              if (isClaro)
                _buildClaroPickerActions(spacing)
              else
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    TFButton(
                      label: 'Galeria',
                      leadingIcon: Icons.folder_open_rounded,
                      variant: TFButtonVariant.secondary,
                      onPressed: () => _pickImages(fromCamera: false),
                    ),
                    SizedBox(width: spacing.md),
                    TFButton(
                      label: 'Câmera',
                      leadingIcon: Icons.camera_alt_outlined,
                      variant: TFButtonVariant.secondary,
                      onPressed: () => _pickImages(fromCamera: true),
                    ),
                  ],
                ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildPreviewThumbnail(
    BuildContext context,
    XFile file,
    TFSemanticColors colors,
  ) {
    if (widget.imagePreviewBuilder != null) {
      return widget.imagePreviewBuilder!(context, file);
    }

    if (kIsWeb || file.path.isEmpty) {
      return FutureBuilder<Uint8List>(
        future: file.readAsBytes(),
        builder: (context, snapshot) {
          if (snapshot.hasData && snapshot.data!.isNotEmpty) {
            return Image.memory(
              snapshot.data!,
              fit: BoxFit.cover,
              errorBuilder: (context, error, stackTrace) {
                return Container(
                  color: colors.surfaceSecondary,
                  child: Icon(Icons.image_outlined, color: colors.textSecondary),
                );
              },
            );
          }
          if (snapshot.hasError) {
            return Container(
              color: colors.surfaceSecondary,
              child: Icon(Icons.image_outlined, color: colors.textSecondary),
            );
          }
          return Container(
            color: colors.surfaceSecondary,
            child: const Center(child: CircularProgressIndicator(strokeWidth: 2)),
          );
        },
      );
    }

    return Image.file(
      File(file.path),
      fit: BoxFit.cover,
      errorBuilder: (context, error, stackTrace) {
        return Container(
          color: colors.surfaceSecondary,
          child: Icon(Icons.image_outlined, color: colors.textSecondary),
        );
      },
    );
  }

  Widget _buildImagePreviews(
    TFSemanticColors colors,
    TFTypography typography,
    TFSpacing spacing,
  ) {
    if (_uploadController.selectedFiles.isEmpty) {
      return const SizedBox.shrink();
    }

    final isClaro = _isClaroTheme(context);
    final width = MediaQuery.of(context).size.width;
    final textScale = MediaQuery.textScalerOf(context).scale(14.0) / 14.0;
    final isMobile = TFBreakpoints.isMobile(context);
    final useSingleColumn =
        isClaro ? (isMobile || (width < 1024 && textScale > 1.2)) : isMobile;
    final crossAxisCount = isClaro
        ? (width < 360 ? 2 : (useSingleColumn ? 3 : 4))
        : (isMobile ? 3 : 4);

    final grid = GridView.builder(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: crossAxisCount,
        crossAxisSpacing: spacing.md,
        mainAxisSpacing: spacing.md,
        childAspectRatio: 1,
      ),
      itemCount: _uploadController.selectedFiles.length + 1,
      itemBuilder: (context, index) {
        if (index == _uploadController.selectedFiles.length) {
          final addTile = InkWell(
            onTap: () => _pickImages(fromCamera: false),
            borderRadius: TFRadius.borderRadiusMd,
            child: Container(
              decoration: BoxDecoration(
                color: isClaro
                    ? TFPrimitiveColors.navy50.withValues(alpha: 0.5)
                    : colors.surfaceSecondary.withValues(alpha: 0.4),
                borderRadius: TFRadius.borderRadiusMd,
                border: Border.all(
                  color: isClaro
                      ? TFPrimitiveColors.navy800.withValues(alpha: 0.25)
                      : colors.borderDefault,
                ),
              ),
              child: Center(
                child: Icon(
                  TFIcons.add,
                  color: isClaro ? TFPrimitiveColors.navy800 : colors.textSecondary,
                  size: 28,
                ),
              ),
            ),
          );
          if (isClaro) {
            return Semantics(
              button: true,
              label: 'Adicionar mais imagens',
              child: Tooltip(
                message: 'Adicionar mais imagens',
                child: addTile,
              ),
            );
          }
          return addTile;
        }

        final file = _uploadController.selectedFiles[index];
        return Stack(
          fit: StackFit.expand,
          children: [
            Container(
              decoration: isClaro
                  ? BoxDecoration(
                      borderRadius: TFRadius.borderRadiusMd,
                      border: Border.all(color: colors.borderSubtle),
                    )
                  : null,
              child: ClipRRect(
                borderRadius: TFRadius.borderRadiusMd,
                child: _buildPreviewThumbnail(context, file, colors),
              ),
            ),
            Positioned(
              top: 4,
              right: 4,
              child: Container(
                decoration: BoxDecoration(
                  color: Colors.black.withValues(alpha: isClaro ? 0.72 : 0.6),
                  shape: BoxShape.circle,
                ),
                child: IconButton(
                  icon: const Icon(Icons.close_rounded, size: 16),
                  tooltip: isClaro ? 'Remover imagem ${index + 1}' : null,
                  color: Colors.white,
                  padding: EdgeInsets.zero,
                  constraints: const BoxConstraints(minWidth: 28, minHeight: 28),
                  onPressed: () => _uploadController.removeFile(index),
                ),
              ),
            ),
          ],
        );
      },
    );

    if (!isClaro) {
      return grid;
    }

    final count = _uploadController.selectedFiles.length;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: EdgeInsets.only(bottom: spacing.sm),
          child: Text(
            count == 1
                ? '1 imagem selecionada'
                : '$count imagens selecionadas',
            softWrap: true,
            style: typography.labelMedium.copyWith(
              color: TFPrimitiveColors.navy800,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
        grid,
      ],
    );
  }

  Widget _buildFormFields(
    TFSemanticColors colors,
    TFTypography typography,
    TFSpacing spacing,
  ) {
    final isClaro = _isClaroTheme(context);
    final isCompactWidth = isClaro && MediaQuery.of(context).size.width < 400;

    return TFCard(
      padding: isCompactWidth ? EdgeInsets.all(spacing.md) : null,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          TFTextField(
            label: 'Título *',
            controller: _titleController,
            hint: 'Identificação da imagem técnica',
            validator: (value) {
              if (value == null || value.trim().isEmpty) {
                return 'O título é obrigatório';
              }
              return null;
            },
          ),
          SizedBox(height: spacing.md),
          TFTextField(
            label: 'Descrição',
            controller: _descriptionController,
            hint: 'Observações, anomalias ou notas de inspeção',
            maxLines: 3,
          ),
          SizedBox(height: spacing.lg),
          if (isClaro) ...[
            Divider(color: colors.borderSubtle, height: 1),
            SizedBox(height: spacing.md),
          ],

          // Hierarquia de Ativos
          Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              if (isClaro) ...[
                Container(
                  width: 3,
                  height: 14,
                  decoration: BoxDecoration(
                    color: TFPrimitiveColors.navy800,
                    borderRadius: TFRadius.borderRadiusFull,
                  ),
                ),
                SizedBox(width: spacing.sm),
                Expanded(
                  child: Text(
                    'HIERARQUIA DE ATIVOS',
                    softWrap: true,
                    style: typography.labelMedium.copyWith(
                      color: TFPrimitiveColors.navy800,
                      letterSpacing: 0.9,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ] else
                Text(
                  'HIERARQUIA DE ATIVOS',
                  style: typography.labelMedium.copyWith(
                    color: colors.textSecondary,
                    letterSpacing: 1.1,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              if (_loadingReferences) ...[
                SizedBox(width: spacing.sm),
                SizedBox(
                  width: 14,
                  height: 14,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    color: isClaro ? TFPrimitiveColors.navy800 : null,
                  ),
                ),
              ],
            ],
          ),
          SizedBox(height: spacing.md),
          TFDropdown<String?>(
            label: 'Regional',
            value: _uploadController.selectedRegionalId,
            items: [null, ..._regionais.map((r) => r.id)],
            displayText: (id) => id == null ? 'Nenhuma' : (_regionais.where((r) => r.id == id).firstOrNull?.regional ?? 'Nenhuma'),
            onChanged: _handleRegionalChanged,
          ),
          SizedBox(height: spacing.md),
          TFDropdown<String?>(
            label: 'Divisão',
            value: _uploadController.selectedDivisaoId,
            items: [null, ..._divisoes.map((d) => d.id)],
            displayText: (id) => id == null ? 'Nenhuma' : (_divisoes.where((d) => d.id == id).firstOrNull?.divisao ?? 'Nenhuma'),
            onChanged: _handleDivisaoChanged,
          ),
          SizedBox(height: spacing.md),
          TFDropdown<String?>(
            label: 'Segmento',
            value: _uploadController.selectedSegmentId,
            items: [null, ..._segments.map((s) => s.id)],
            displayText: (id) => id == null ? 'Nenhum' : (_segments.where((s) => s.id == id).firstOrNull?.name ?? 'Nenhum'),
            onChanged: _handleSegmentChanged,
          ),
          SizedBox(height: spacing.md),
          _buildLocalDropdown(context, colors, typography, spacing),
          SizedBox(height: spacing.md),
          if (isClaro) ...[
            _buildSalaDropdown(context, colors, typography, spacing),
            SizedBox(height: spacing.md),
            _buildStatusField(context, colors, typography, spacing),
          ] else
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: _buildSalaDropdown(context, colors, typography, spacing),
                ),
                SizedBox(width: spacing.md),
                Expanded(
                  child: _buildStatusField(context, colors, typography, spacing),
                ),
              ],
            ),
          SizedBox(height: spacing.lg),

          // Tags
          Text(
            'Tags',
            style: typography.labelMedium.copyWith(
              color: colors.textPrimary,
              fontWeight: FontWeight.w600,
            ),
          ),
          SizedBox(height: spacing.xs),
          _buildTagsContainer(colors, typography, spacing),
        ],
      ),
    );
  }

  Widget _buildLocalDropdown(
    BuildContext context,
    TFSemanticColors colors,
    TFTypography typography,
    TFSpacing spacing,
  ) {
    final isClaro = _isClaroTheme(context);
    final selectedLocal = _uploadController.selectedLocalId != null
        ? _locais.where((l) => l.id == _uploadController.selectedLocalId).firstOrNull
        : null;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Local',
          style: typography.labelMedium.copyWith(
            color: colors.textPrimary,
            fontWeight: isClaro ? FontWeight.w600 : null,
          ),
        ),
        SizedBox(height: spacing.xs),
        DropdownSearch<Local>(
          popupProps: PopupProps.menu(
            showSearchBox: true,
            searchFieldProps: TextFieldProps(
              autofocus: true,
              decoration: InputDecoration(
                hintText: 'Digite para buscar local...',
                contentPadding: EdgeInsets.symmetric(horizontal: spacing.md, vertical: spacing.sm),
                border: OutlineInputBorder(
                  borderRadius: TFRadius.borderRadiusMd,
                  borderSide: BorderSide(color: colors.borderDefault),
                ),
              ),
            ),
            menuProps: MenuProps(
              elevation: 4,
              color: colors.surface,
            ),
            constraints: BoxConstraints(
              maxHeight: MediaQuery.of(context).size.height * 0.45,
              minHeight: 180,
            ),
          ),
          items: (String filter, LoadProps? loadProps) async => _locais,
          selectedItem: selectedLocal,
          onChanged: (Local? value) => _handleLocalChanged(value?.id),
          itemAsString: (Local l) => l.local,
          compareFn: (Local a, Local b) => a.id == b.id,
          filterFn: (Local item, String filter) {
            if (filter.isEmpty || filter.trim().isEmpty) return true;
            final lower = filter.toLowerCase().trim();
            return item.local.toLowerCase().contains(lower) ||
                (item.descricao?.toLowerCase().contains(lower) ?? false) ||
                (item.localInstalacaoSap?.toLowerCase().contains(lower) ?? false);
          },
          decoratorProps: DropDownDecoratorProps(
            decoration: InputDecoration(
              contentPadding: EdgeInsets.symmetric(horizontal: spacing.md, vertical: spacing.sm),
              border: OutlineInputBorder(
                borderRadius: TFRadius.borderRadiusMd,
                borderSide: BorderSide(color: colors.borderDefault),
              ),
              enabledBorder: OutlineInputBorder(
                borderRadius: TFRadius.borderRadiusMd,
                borderSide: BorderSide(color: colors.borderDefault),
              ),
              focusedBorder: OutlineInputBorder(
                borderRadius: TFRadius.borderRadiusMd,
                borderSide: BorderSide(color: colors.primary, width: 2),
              ),
              filled: true,
              fillColor: colors.surface,
            ),
          ),
          dropdownBuilder: (context, selectedItem) {
            return Text(
              selectedItem?.local ?? 'Nenhum local selecionado',
              softWrap: isClaro ? true : null,
              style: typography.bodyMedium.copyWith(
                color: selectedItem != null ? colors.textPrimary : colors.textMuted,
              ),
              overflow: isClaro ? null : TextOverflow.ellipsis,
            );
          },
        ),
      ],
    );
  }

  Widget _buildSalaDropdown(
    BuildContext context,
    TFSemanticColors colors,
    TFTypography typography,
    TFSpacing spacing,
  ) {
    final isClaro = _isClaroTheme(context);
    final enabled = _uploadController.selectedLocalId != null;
    final selectedRoom = _uploadController.selectedRoomId != null
        ? _rooms.where((r) => r.id == _uploadController.selectedRoomId).firstOrNull
        : null;

    final addRoomAction = InkWell(
      onTap: _handleAddRoom,
      borderRadius: isClaro ? TFRadius.borderRadiusSm : null,
      child: Padding(
        padding: isClaro
            ? EdgeInsets.symmetric(horizontal: spacing.xs, vertical: spacing.xxs)
            : EdgeInsets.zero,
        child: Text(
          '+ Nova sala',
          style: typography.bodySmall.copyWith(
            color: isClaro ? TFPrimitiveColors.navy800 : colors.primary,
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (isClaro)
          SizedBox(
            width: double.infinity,
            child: Wrap(
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: spacing.sm,
              runSpacing: spacing.xs,
              children: [
                Text(
                  'Sala',
                  style: typography.labelMedium.copyWith(
                    color: colors.textPrimary,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                if (enabled) addRoomAction,
              ],
            ),
          )
        else
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                'Sala',
                style: typography.labelMedium.copyWith(color: colors.textPrimary),
              ),
              if (enabled) addRoomAction,
            ],
          ),
        SizedBox(height: spacing.xs),
        DropdownSearch<Room>(
          popupProps: PopupProps.menu(
            showSearchBox: true,
            searchFieldProps: TextFieldProps(
              autofocus: true,
              decoration: InputDecoration(
                hintText: 'Digite para buscar sala...',
                contentPadding: EdgeInsets.symmetric(horizontal: spacing.md, vertical: spacing.sm),
                border: OutlineInputBorder(
                  borderRadius: TFRadius.borderRadiusMd,
                  borderSide: BorderSide(color: colors.borderDefault),
                ),
              ),
            ),
            menuProps: MenuProps(
              elevation: 4,
              color: colors.surface,
            ),
            constraints: BoxConstraints(
              maxHeight: MediaQuery.of(context).size.height * 0.45,
              minHeight: 180,
            ),
          ),
          items: (String filter, LoadProps? loadProps) async => _rooms,
          selectedItem: selectedRoom,
          onChanged: enabled ? (Room? value) => _uploadController.setRoomId(value?.id) : null,
          itemAsString: (Room r) => r.name,
          compareFn: (Room a, Room b) => a.id == b.id,
          filterFn: (Room item, String filter) {
            if (filter.isEmpty || filter.trim().isEmpty) return true;
            final lower = filter.toLowerCase().trim();
            return item.name.toLowerCase().contains(lower) ||
                (item.localizacao?.toLowerCase().contains(lower) ?? false);
          },
          decoratorProps: DropDownDecoratorProps(
            decoration: InputDecoration(
              contentPadding: EdgeInsets.symmetric(horizontal: spacing.md, vertical: spacing.sm),
              border: OutlineInputBorder(
                borderRadius: TFRadius.borderRadiusMd,
                borderSide: BorderSide(color: colors.borderDefault),
              ),
              enabledBorder: OutlineInputBorder(
                borderRadius: TFRadius.borderRadiusMd,
                borderSide: BorderSide(color: colors.borderDefault),
              ),
              focusedBorder: OutlineInputBorder(
                borderRadius: TFRadius.borderRadiusMd,
                borderSide: BorderSide(color: colors.primary, width: 2),
              ),
              filled: true,
              fillColor: colors.surface,
            ),
          ),
          dropdownBuilder: (context, selectedItem) {
            return Text(
              selectedItem?.name ?? (enabled ? 'Nenhuma sala selecionada' : 'Selecione um local primeiro'),
              softWrap: isClaro ? true : null,
              style: typography.bodyMedium.copyWith(
                color: selectedItem != null ? colors.textPrimary : colors.textMuted,
              ),
              overflow: isClaro ? null : TextOverflow.ellipsis,
            );
          },
        ),
      ],
    );
  }

  Widget _buildClaroStatusPill(
    StatusAlbum statusAlbum,
    TFSemanticColors colors,
    TFTypography typography,
    TFSpacing spacing,
  ) {
    final hasCustomColors =
        statusAlbum.corFundo != null && statusAlbum.corFundo!.isNotEmpty;
    final (Color bg, Color fg, Color border) = hasCustomColors
        ? (
            statusAlbum.backgroundColor,
            statusAlbum.textColor,
            statusAlbum.textColor.withValues(alpha: 0.25),
          )
        : switch (StatusBadge.mapSeverity(statusAlbum.nome)) {
            TFStatusSeverity.success => (
                colors.successBackground,
                colors.success,
                colors.success.withValues(alpha: 0.35),
              ),
            TFStatusSeverity.danger => (
                colors.dangerBackground,
                colors.danger,
                colors.danger.withValues(alpha: 0.35),
              ),
            TFStatusSeverity.warning => (
                colors.warningBackground,
                colors.warning,
                colors.warning.withValues(alpha: 0.35),
              ),
            TFStatusSeverity.info => (
                colors.infoBackground,
                colors.info,
                colors.info.withValues(alpha: 0.35),
              ),
            TFStatusSeverity.neutral => (
                colors.surfaceSecondary,
                colors.textSecondary,
                colors.borderDefault,
              ),
          };

    return Align(
      alignment: Alignment.centerLeft,
      child: Container(
        padding: EdgeInsets.symmetric(
          horizontal: spacing.sm,
          vertical: spacing.xs,
        ),
        decoration: BoxDecoration(
          color: bg,
          borderRadius: TFRadius.borderRadiusSm,
          border: Border.all(color: border),
        ),
        child: Text(
          statusAlbum.nome,
          softWrap: true,
          style: typography.labelMedium.copyWith(
            color: fg,
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
    );
  }

  Widget _buildStatusField(
    BuildContext context,
    TFSemanticColors colors,
    TFTypography typography,
    TFSpacing spacing,
  ) {
    final isClaro = _isClaroTheme(context);
    final statusAlbums = _uploadController.statusAlbums;
    final selectedStatusAlbumId = _uploadController.statusAlbumId;
    final effectiveStatusId = statusAlbums.any((s) => s.id == selectedStatusAlbumId)
        ? selectedStatusAlbumId
        : (statusAlbums.isNotEmpty ? statusAlbums.first.id : null);
    final selectedStatus = selectedStatusAlbumId != null && statusAlbums.isNotEmpty
        ? statusAlbums.firstWhere(
            (s) => s.id == selectedStatusAlbumId,
            orElse: () => statusAlbums.first,
          )
        : null;

    if (isClaro) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            'Status',
            style: typography.labelMedium.copyWith(
              color: colors.textPrimary,
              fontWeight: FontWeight.w600,
            ),
          ),
          SizedBox(height: spacing.xs),
          Container(
            padding: EdgeInsets.symmetric(
              horizontal: spacing.md,
              vertical: spacing.xs,
            ),
            decoration: BoxDecoration(
              color: colors.surface,
              borderRadius: TFRadius.borderRadiusMd,
              border: Border.all(color: colors.borderDefault),
            ),
            child: statusAlbums.isEmpty
                ? Padding(
                    padding: EdgeInsets.symmetric(vertical: spacing.xs),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.center,
                      children: [
                        Container(
                          width: 10,
                          height: 10,
                          decoration: BoxDecoration(
                            color: colors.warningBackground,
                            shape: BoxShape.circle,
                            border: Border.all(color: colors.warning, width: 1.5),
                          ),
                        ),
                        SizedBox(width: spacing.sm),
                        Expanded(
                          child: Text(
                            _uploadController.status.displayName,
                            softWrap: true,
                            style: typography.bodyMedium.copyWith(
                              color: colors.textPrimary,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                        ),
                      ],
                    ),
                  )
                : DropdownButtonHideUnderline(
                    child: DropdownButton<String>(
                      isExpanded: true,
                      itemHeight: null,
                      value: effectiveStatusId,
                      selectedItemBuilder: (context) {
                        return statusAlbums.map((s) {
                          return Padding(
                            padding: EdgeInsets.symmetric(vertical: spacing.xs),
                            child: _buildClaroStatusPill(
                              s,
                              colors,
                              typography,
                              spacing,
                            ),
                          );
                        }).toList();
                      },
                      items: statusAlbums
                          .map(
                            (s) => DropdownMenuItem<String>(
                              value: s.id,
                              child: Padding(
                                padding: EdgeInsets.symmetric(vertical: spacing.xs),
                                child: Row(
                                  crossAxisAlignment: CrossAxisAlignment.center,
                                  children: [
                                    Container(
                                      width: 12,
                                      height: 12,
                                      decoration: BoxDecoration(
                                        color: s.backgroundColor,
                                        shape: BoxShape.circle,
                                        border: Border.all(
                                          color: s.textColor,
                                          width: 1,
                                        ),
                                      ),
                                    ),
                                    SizedBox(width: spacing.sm),
                                    Expanded(
                                      child: Text(
                                        s.nome,
                                        softWrap: true,
                                        style: typography.bodyMedium.copyWith(
                                          color: colors.textPrimary,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          )
                          .toList(),
                      onChanged: (value) {
                        if (value != null) {
                          _uploadController.setStatusAlbumId(value);
                          setState(() {});
                        }
                      },
                      dropdownColor: colors.surface,
                      icon: Icon(
                        TFIcons.chevronDown,
                        size: 18,
                        color: colors.textSecondary,
                      ),
                    ),
                  ),
          ),
        ],
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Status',
          style: typography.labelMedium.copyWith(color: colors.textPrimary),
        ),
        SizedBox(height: spacing.xs),
        Container(
          padding: EdgeInsets.symmetric(horizontal: spacing.md, vertical: spacing.xs),
          decoration: BoxDecoration(
            color: colors.surface,
            borderRadius: TFRadius.borderRadiusMd,
            border: Border.all(color: colors.borderDefault),
          ),
          child: Row(
            children: [
              if (selectedStatus != null)
                StatusBadge(
                  status: _uploadController.status,
                  statusAlbum: selectedStatus,
                )
              else
                Text(
                  _uploadController.status.displayName,
                  style: typography.bodyMedium.copyWith(color: colors.textPrimary),
                ),
              SizedBox(width: spacing.sm),
              Expanded(
                child: DropdownButtonHideUnderline(
                  child: DropdownButton<String>(
                    value: effectiveStatusId,
                    items: [
                      ...statusAlbums.map((s) => DropdownMenuItem<String>(
                            value: s.id,
                            child: Row(
                              children: [
                                Container(
                                  width: 12,
                                  height: 12,
                                  decoration: BoxDecoration(
                                    color: s.backgroundColor,
                                    shape: BoxShape.circle,
                                    border: Border.all(color: s.textColor, width: 1),
                                  ),
                                ),
                                SizedBox(width: spacing.xs),
                                Text(
                                  s.nome,
                                  style: typography.bodyMedium.copyWith(color: colors.textPrimary),
                                ),
                              ],
                            ),
                          )),
                    ],
                    onChanged: (value) {
                      if (value != null) {
                        _uploadController.setStatusAlbumId(value);
                        setState(() {});
                      }
                    },
                    dropdownColor: colors.surface,
                    icon: Icon(TFIcons.chevronDown, size: 16, color: colors.textSecondary),
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildTagsContainer(
    TFSemanticColors colors,
    TFTypography typography,
    TFSpacing spacing,
  ) {
    final isClaro = _isClaroTheme(context);

    if (isClaro) {
      return Container(
        padding: EdgeInsets.all(spacing.sm),
        decoration: BoxDecoration(
          color: colors.surface,
          borderRadius: TFRadius.borderRadiusMd,
          border: Border.all(color: colors.borderDefault),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (_uploadController.tags.isNotEmpty) ...[
              Wrap(
                spacing: spacing.xs,
                runSpacing: spacing.xs,
                children: _uploadController.tags.map((tag) {
                  return Container(
                    padding: EdgeInsets.symmetric(
                      horizontal: spacing.sm,
                      vertical: spacing.xs,
                    ),
                    decoration: BoxDecoration(
                      color: TFPrimitiveColors.navy50,
                      borderRadius: TFRadius.borderRadiusSm,
                      border: Border.all(
                        color: TFPrimitiveColors.navy800.withValues(alpha: 0.2),
                      ),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Flexible(
                          child: Text(
                            tag,
                            softWrap: true,
                            style: typography.bodySmall.copyWith(
                              color: TFPrimitiveColors.navy900,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                        ),
                        SizedBox(width: spacing.xs),
                        Tooltip(
                          message: 'Remover tag $tag',
                          child: InkWell(
                            onTap: () => _uploadController.removeTag(tag),
                            borderRadius: TFRadius.borderRadiusFull,
                            child: Icon(
                              TFIcons.close,
                              size: 14,
                              color: TFPrimitiveColors.navy800,
                            ),
                          ),
                        ),
                      ],
                    ),
                  );
                }).toList(),
              ),
              SizedBox(height: spacing.sm),
            ],
            Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _tagController,
                    style: typography.bodyMedium.copyWith(color: colors.textPrimary),
                    decoration: InputDecoration(
                      hintText: 'Adicionar tag...',
                      hintStyle: typography.bodySmall.copyWith(color: colors.textMuted),
                      border: InputBorder.none,
                      contentPadding: EdgeInsets.symmetric(
                        horizontal: spacing.xs,
                        vertical: spacing.xs,
                      ),
                      isDense: true,
                    ),
                    onSubmitted: (_) => _addTag(),
                  ),
                ),
                SizedBox(width: spacing.xs),
                TFIconButton(
                  icon: TFIcons.add,
                  tooltip: 'Adicionar tag',
                  variant: TFIconButtonVariant.subtle,
                  iconSize: 16,
                  onPressed: _addTag,
                ),
              ],
            ),
          ],
        ),
      );
    }

    return Container(
      padding: EdgeInsets.all(spacing.sm),
      decoration: BoxDecoration(
        color: colors.surface,
        borderRadius: TFRadius.borderRadiusMd,
        border: Border.all(color: colors.borderDefault),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(
            spacing: spacing.xs,
            runSpacing: spacing.xs,
            children: [
              ..._uploadController.tags.map((tag) {
                return Container(
                  padding: EdgeInsets.symmetric(horizontal: spacing.sm, vertical: spacing.xxs),
                  decoration: BoxDecoration(
                    color: colors.surfaceSecondary,
                    borderRadius: TFRadius.borderRadiusSm,
                    border: Border.all(color: colors.borderSubtle),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        tag,
                        style: typography.bodySmall.copyWith(
                          color: colors.textPrimary,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                      SizedBox(width: spacing.xxs),
                      InkWell(
                        onTap: () => _uploadController.removeTag(tag),
                        child: Icon(
                          TFIcons.close,
                          size: 14,
                          color: colors.textSecondary,
                        ),
                      ),
                    ],
                  ),
                );
              }),
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  SizedBox(
                    width: 140,
                    child: TextField(
                      controller: _tagController,
                      style: typography.bodyMedium.copyWith(color: colors.textPrimary),
                      decoration: InputDecoration(
                        hintText: 'Adicionar tag...',
                        hintStyle: typography.bodySmall.copyWith(color: colors.textMuted),
                        border: InputBorder.none,
                        contentPadding: EdgeInsets.symmetric(horizontal: spacing.xs),
                        isDense: true,
                      ),
                      onSubmitted: (_) => _addTag(),
                    ),
                  ),
                  TFIconButton(
                    icon: TFIcons.add,
                    tooltip: 'Adicionar tag',
                    variant: TFIconButtonVariant.subtle,
                    iconSize: 16,
                    onPressed: _addTag,
                  ),
                ],
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildActionButtons(TFSpacing spacing) {
    final isClaro = _isClaroTheme(context);

    if (isClaro) {
      return LayoutBuilder(
        builder: (context, constraints) {
          final cancelWidth = _estimateMediumButtonWidth(
            context,
            label: 'Cancelar',
            hasLeadingIcon: false,
          );
          final saveWidth = _estimateMediumButtonWidth(
            context,
            label: 'Salvar Imagens',
            hasLeadingIcon: true,
          );
          final available = constraints.maxWidth - spacing.md;
          final fitsInRow = constraints.maxWidth.isFinite &&
              available > 0 &&
              cancelWidth <= (available / 3.0) &&
              saveWidth <= (available * 2.0 / 3.0);

          if (fitsInRow) {
            return Row(
              children: [
                Expanded(
                  child: TFButton(
                    label: 'Cancelar',
                    variant: TFButtonVariant.secondary,
                    fullWidth: true,
                    allowMultiline: true,
                    onPressed: () => Navigator.of(context).pop(),
                  ),
                ),
                SizedBox(width: spacing.md),
                Expanded(
                  flex: 2,
                  child: TFButton(
                    label: 'Salvar Imagens',
                    leadingIcon: TFIcons.save,
                    variant: TFButtonVariant.primary,
                    fullWidth: true,
                    allowMultiline: true,
                    onPressed: _handleUpload,
                  ),
                ),
              ],
            );
          }

          return Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              TFButton(
                label: 'Cancelar',
                variant: TFButtonVariant.secondary,
                fullWidth: true,
                allowMultiline: true,
                onPressed: () => Navigator.of(context).pop(),
              ),
              SizedBox(height: spacing.sm),
              TFButton(
                label: 'Salvar Imagens',
                leadingIcon: TFIcons.save,
                variant: TFButtonVariant.primary,
                fullWidth: true,
                allowMultiline: true,
                onPressed: _handleUpload,
              ),
            ],
          );
        },
      );
    }

    return Row(
      children: [
        Expanded(
          child: TFButton(
            label: 'Cancelar',
            variant: TFButtonVariant.secondary,
            onPressed: () => Navigator.of(context).pop(),
          ),
        ),
        SizedBox(width: spacing.md),
        Expanded(
          flex: 2,
          child: TFButton(
            label: 'Salvar Imagens',
            leadingIcon: TFIcons.save,
            variant: TFButtonVariant.primary,
            onPressed: _handleUpload,
          ),
        ),
      ],
    );
  }

  Widget _buildInfoCard(
    TFSemanticColors colors,
    TFTypography typography,
    TFSpacing spacing,
  ) {
    final isClaro = _isClaroTheme(context);

    return Container(
      padding: EdgeInsets.all(spacing.md),
      decoration: BoxDecoration(
        color: isClaro
            ? TFPrimitiveColors.navy50
            : colors.info.withValues(alpha: 0.08),
        borderRadius: TFRadius.borderRadiusMd,
        border: Border.all(
          color: isClaro
              ? TFPrimitiveColors.navy800.withValues(alpha: 0.2)
              : colors.info.withValues(alpha: 0.2),
        ),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(
            TFIcons.info,
            color: isClaro ? TFPrimitiveColors.navy800 : colors.info,
            size: 20,
          ),
          SizedBox(width: spacing.sm),
          Expanded(
            child: Text(
              'Certifique-se de que a iluminação está adequada antes de realizar o upload. As imagens serão indexadas na hierarquia de ativos selecionada.',
              softWrap: true,
              style: typography.bodySmall.copyWith(
                color: colors.textPrimary,
                height: 1.4,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _handleAddRoom() async {
    if (_uploadController.selectedLocalId == null) return;
    final controller = TextEditingController();
    final newName = await showDialog<String>(
      context: context,
      builder: (context) {
        return AlertDialog(
          title: const Text('Adicionar nova sala'),
          content: TextField(
            controller: controller,
            decoration: const InputDecoration(
              hintText: 'Nome da sala',
            ),
            autofocus: true,
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Cancelar'),
            ),
            ElevatedButton(
              onPressed: () => Navigator.pop(context, controller.text.trim()),
              child: const Text('Adicionar'),
            ),
          ],
        );
      },
    );
    if (newName != null && newName.trim().isNotEmpty) {
      if (_locais.isEmpty) return;
      final trimmed = newName.trim();
      final selectedLocal = _locais.firstWhere(
        (l) => l.id == _uploadController.selectedLocalId,
        orElse: () => _locais.first,
      );
      final localInst = selectedLocal.localInstalacaoSap ?? selectedLocal.local;
      try {
        final Room created;
        if (widget.addRoomOverride != null) {
          created = await widget.addRoomOverride!(selectedLocal, trimmed);
        } else {
          await _mediaRepository.insertSalaEquipamentosSap(
            localInstalacao: localInst,
            sala: trimmed,
            localizacao: localInst,
          );
          created = Room.fromEquipamentosSap(trimmed, localInst);
        }
        if (!mounted) return;
        setState(() {
          _rooms = [
            ..._rooms.where((r) => r.id != created.id),
            created,
          ]..sort((a, b) => a.name.compareTo(b.name));
        });
        _uploadController.setRoomId(created.id);
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Sala adicionada em equipamentos_sap.'),
            backgroundColor: Colors.green,
          ),
        );
      } catch (e) {
        debugPrint('Erro ao criar sala: $e');
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('Erro ao salvar sala: $e'),
              backgroundColor: Colors.red,
            ),
          );
        }
      }
    }
  }
}
