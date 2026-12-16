import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_map_cancellable_tile_provider/flutter_map_cancellable_tile_provider.dart';
import 'package:latlong2/latlong.dart';
import 'package:http/http.dart' as http;
import 'package:supabase_flutter/supabase_flutter.dart';
import '../config/supabase_config.dart';
import '../design_system/taskflow_design_system.dart';

typedef RegionaisLoader = Future<List<Map<String, dynamic>>> Function();
typedef DivisoesLoader =
    Future<List<Map<String, dynamic>>> Function(String regionalId);
typedef ArquivosLoader =
    Future<List<Map<String, dynamic>>> Function(
      String regionalId,
      String divisaoId,
    );
typedef FeaturesLoader =
    Future<List<Map<String, dynamic>>> Function(String kmzId);
typedef EventosLoader =
    Future<List<Map<String, dynamic>>> Function(String path);
typedef DetalheQueimadaLoader =
    Future<Map<String, dynamic>> Function(String id);

bool _isTemaClaroExclusivo(BuildContext context) {
  final theme = Theme.of(context);
  if (theme.brightness != Brightness.light) return false;
  final ext = theme.extension<TaskFlowThemeExtension>();
  final colors = ext?.colors ?? TFSemanticColors.light();
  final isAxia =
      colors.primary == TFPrimitiveColors.axiaBlue ||
      colors.background == TFPrimitiveColors.axiaOffWhite ||
      colors.textPrimary == TFPrimitiveColors.axiaNavy ||
      theme.colorScheme.primary == TFPrimitiveColors.axiaBlue ||
      theme.colorScheme.secondary == TFPrimitiveColors.axiaNavy ||
      theme.appBarTheme.backgroundColor == TFPrimitiveColors.axiaNavy ||
      theme.scaffoldBackgroundColor == TFPrimitiveColors.axiaOffWhite;
  return !isAxia;
}

class LinhasTransmissaoView extends StatefulWidget {
  final RegionaisLoader? regionaisLoader;
  final DivisoesLoader? divisoesLoader;
  final ArquivosLoader? arquivosLoader;
  final FeaturesLoader? featuresLoader;
  final EventosLoader? eventosLoader;
  final DetalheQueimadaLoader? detalheQueimadaLoader;
  final TileProvider? tileProvider;

  const LinhasTransmissaoView({
    super.key,
    this.regionaisLoader,
    this.divisoesLoader,
    this.arquivosLoader,
    this.featuresLoader,
    this.eventosLoader,
    this.detalheQueimadaLoader,
    this.tileProvider,
  });

  @override
  State<LinhasTransmissaoView> createState() => _LinhasTransmissaoViewState();
}

class _LinhasTransmissaoViewState extends State<LinhasTransmissaoView> {
  bool _loading = false;
  bool _loadingEventos = false;
  bool _abrindoDetalhe = false;
  int _geoSeq = 0;
  int _eventosSeq = 0;
  bool _hasCompletedFirstBuild = false;
  final MapController _mapController = MapController();
  List<Map<String, dynamic>> _regionais = [];
  List<Map<String, dynamic>> _divisoes = [];
  String? _regionalId;
  String? _divisaoId;
  List<Map<String, dynamic>> _arquivos = [];
  List<Map<String, dynamic>> _features = [];
  String _baseMap = 'satellite';
  bool _showQueimadas = false;
  bool _showRaios = false;
  List<Map<String, dynamic>> _queimadaPoints = [];
  List<Map<String, dynamic>> _raioPoints = [];

  LatLng get _center {
    if (_features.isNotEmpty &&
        _features.first['coords'] is List &&
        (_features.first['coords'] as List).isNotEmpty) {
      final c = (_features.first['coords'] as List).first as LatLng;
      return c;
    }
    return const LatLng(-15.793889, -47.882778);
  }

  @override
  void initState() {
    super.initState();
    _carregarRegionais();
  }

  @override
  void dispose() {
    _mapController.dispose();
    super.dispose();
  }

  void _showFeedbackSnackBar(SnackBar snackBar) {
    if (!mounted) return;
    void display() {
      if (!mounted) return;
      ScaffoldMessenger.maybeOf(context)?.showSnackBar(snackBar);
    }

    if (_hasCompletedFirstBuild) {
      display();
    } else {
      WidgetsBinding.instance.addPostFrameCallback((_) => display());
    }
  }

  Future<void> _carregarRegionais() async {
    if (!mounted) return;
    final seq = ++_geoSeq;
    setState(() => _loading = true);
    try {
      final List<Map<String, dynamic>> rawResp = widget.regionaisLoader != null
          ? await widget.regionaisLoader!()
          : await Supabase.instance.client
              .from('regionais')
              .select()
              .order('id');
      final list = rawResp
          .map<Map<String, dynamic>>(
            (e) => {
              'id': e['id']?.toString(),
              'nome': _bestLabel(e),
            },
          )
          .where((e) => (e['id'] as String?)?.isNotEmpty ?? false)
          .toList();
      final String? firstId =
          list.isNotEmpty ? list.first['id']?.toString() : null;
      if (!mounted || seq != _geoSeq) return;
      setState(() {
        _regionais = list;
        _regionalId = firstId;
      });
      if (firstId != null) {
        await _carregarDivisoes(firstId);
      } else {
        setState(() => _loading = false);
      }
    } catch (e) {
      debugPrint('[LinhasTransmissaoView] Erro ao carregar regionais: $e');
      if (!mounted || seq != _geoSeq) return;
      setState(() => _loading = false);
      _showFeedbackSnackBar(
        SnackBar(
          content: const Text('Não foi possível carregar as regionais.'),
          backgroundColor: context.tfColors.danger,
        ),
      );
    }
  }

  Future<void> _carregarDivisoes(String regionalId) async {
    if (!mounted) return;
    final seq = ++_geoSeq;
    setState(() => _loading = true);
    try {
      final List<Map<String, dynamic>> rawResp = widget.divisoesLoader != null
          ? await widget.divisoesLoader!(regionalId)
          : await Supabase.instance.client
              .from('divisoes')
              .select()
              .eq('regional_id', regionalId)
              .order('id');
      final list = rawResp
          .map<Map<String, dynamic>>(
            (e) => {
              'id': e['id']?.toString(),
              'nome': _bestLabel(e),
            },
          )
          .where((e) => (e['id'] as String?)?.isNotEmpty ?? false)
          .toList();
      final String? firstId =
          list.isNotEmpty ? list.first['id']?.toString() : null;
      if (!mounted || seq != _geoSeq) return;
      setState(() {
        _divisoes = list;
        _divisaoId = firstId;
      });
      if (firstId != null) {
        await _carregarArquivos();
      } else {
        setState(() {
          _arquivos = [];
          _features = [];
          _loading = false;
        });
      }
    } catch (e) {
      debugPrint('[LinhasTransmissaoView] Erro ao carregar divisões: $e');
      if (!mounted || seq != _geoSeq) return;
      setState(() => _loading = false);
      _showFeedbackSnackBar(
        SnackBar(
          content: const Text('Não foi possível carregar as divisões.'),
          backgroundColor: context.tfColors.danger,
        ),
      );
    }
  }

  Future<void> _carregarArquivos() async {
    if (_regionalId == null || _divisaoId == null || !mounted) return;
    final seq = ++_geoSeq;
    setState(() => _loading = true);
    try {
      final List<Map<String, dynamic>> rawResp = widget.arquivosLoader != null
          ? await widget.arquivosLoader!(_regionalId!, _divisaoId!)
          : await Supabase.instance.client
              .from('kmz_arquivos')
              .select('id, nome')
              .eq('regional_id', _regionalId as Object)
              .eq('divisao_id', _divisaoId as Object)
              .order('id', ascending: false);
      final list = List<Map<String, dynamic>>.from(rawResp);
      final firstId = list.isNotEmpty ? list.first['id']?.toString() : null;
      if (!mounted || seq != _geoSeq) return;
      setState(() {
        _arquivos = list;
      });
      if (firstId != null) {
        await _carregarFeatures(firstId);
      } else {
        setState(() {
          _features = [];
          _loading = false;
        });
      }
    } catch (e) {
      debugPrint('[LinhasTransmissaoView] Erro ao carregar arquivos: $e');
      if (!mounted || seq != _geoSeq) return;
      setState(() => _loading = false);
      _showFeedbackSnackBar(
        SnackBar(
          content: const Text('Não foi possível carregar os arquivos.'),
          backgroundColor: context.tfColors.danger,
        ),
      );
    }
  }

  Future<void> _carregarFeatures(String kmzId) async {
    if (!mounted) return;
    final seq = ++_geoSeq;
    setState(() => _loading = true);
    try {
      final List<Map<String, dynamic>> rawResp = widget.featuresLoader != null
          ? await widget.featuresLoader!(kmzId)
          : await Supabase.instance.client
              .from('kmz_features')
              .select('nome, descricao, is_line, coords')
              .eq('kmz_id', kmzId);
      final list = rawResp
          .map<Map<String, dynamic>>((row) {
            final coordsRaw = row['coords'] as List? ?? [];
            final coords = coordsRaw
                .map(
                  (c) => LatLng(
                    (c['lat'] as num).toDouble(),
                    (c['lng'] as num).toDouble(),
                  ),
                )
                .toList();
            return {
              'nome': row['nome'] ?? '',
              'descricao': row['descricao'] ?? '',
              'is_line': row['is_line'] == true,
              'coords': coords,
            };
          })
          .where((m) => (m['coords'] as List).isNotEmpty)
          .toList();
      if (!mounted || seq != _geoSeq) return;
      setState(() {
        _features = list;
        _loading = false;
      });
      _fitToFeatures();
    } catch (e) {
      debugPrint('[LinhasTransmissaoView] Erro ao carregar features: $e');
      if (!mounted || seq != _geoSeq) return;
      setState(() => _loading = false);
      _showFeedbackSnackBar(
        SnackBar(
          content: const Text('Não foi possível carregar o traçado da linha.'),
          backgroundColor: context.tfColors.danger,
        ),
      );
    }
  }

  List<Map<String, dynamic>> _normalizeEventos(List<dynamic> list) {
    return list
        .map<Map<String, dynamic>?>((e) {
          if (e is! Map) return null;
          final map = Map<String, dynamic>.from(e);
          final lat =
              (map['lat'] as num?)?.toDouble() ??
              (map['latitude'] as num?)?.toDouble();
          final lon =
              (map['lon'] as num?)?.toDouble() ??
              (map['longitude'] as num?)?.toDouble();
          if (lat == null || lon == null) return null;
          return {
            'id': map['id'],
            'lat': lat,
            'lon': lon,
            'raw': map,
          };
        })
        .whereType<Map<String, dynamic>>()
        .toList();
  }

  Future<List<Map<String, dynamic>>> _fetchEventos(String path) async {
    if (widget.eventosLoader != null) {
      final list = await widget.eventosLoader!(path);
      return _normalizeEventos(list);
    }
    final uri = Uri.parse('${SupabaseConfig.apiBaseUrl}$path');
    final resp = await http.get(uri).timeout(const Duration(seconds: 15));
    if (resp.statusCode < 200 || resp.statusCode >= 300) {
      throw Exception('HTTP ${resp.statusCode}');
    }
    final decoded = jsonDecode(resp.body);
    final list = (decoded['data'] as List?) ?? [];
    return _normalizeEventos(list);
  }

  Future<void> _carregarEventos() async {
    if (!mounted) return;
    final seq = ++_eventosSeq;
    if (!_showQueimadas && !_showRaios) {
      setState(() {
        _queimadaPoints = [];
        _raioPoints = [];
        _loadingEventos = false;
      });
      return;
    }
    setState(() => _loadingEventos = true);
    try {
      // opcional: bbox do mapa visível, se disponível
      String bboxParam = '';
      try {
        final camera = _mapController.camera;
        final b = camera.visibleBounds;
        bboxParam = '&bbox=${b.west},${b.south},${b.east},${b.north}';
      } catch (_) {}

      final List<Map<String, dynamic>> queimadas = _showQueimadas
          ? await _fetchEventos(
              '/eventos/queimadas?limit=300&sinceMinutes=1440$bboxParam',
            )
          : [];
      final List<Map<String, dynamic>> raios = _showRaios
          ? await _fetchEventos(
              '/eventos/raios?limit=200&sinceMinutes=1440$bboxParam',
            )
          : [];
      if (!mounted || seq != _eventosSeq) return;
      setState(() {
        _queimadaPoints = queimadas;
        _raioPoints = raios;
      });
    } catch (e) {
      debugPrint('[LinhasTransmissaoView] Erro ao carregar eventos: $e');
      if (mounted && seq == _eventosSeq) {
        _showFeedbackSnackBar(
          SnackBar(
            content: const Text('Não foi possível carregar os eventos do mapa.'),
            backgroundColor: context.tfColors.danger,
          ),
        );
      }
    } finally {
      if (mounted && seq == _eventosSeq) {
        setState(() => _loadingEventos = false);
      }
    }
  }

  String _bestLabel(Map<String, dynamic> row) {
    const prefer = [
      'nome',
      'regional',
      'divisao',
      'sigla',
      'descricao',
      'label',
      'title',
    ];
    for (final key in prefer) {
      if (row.containsKey(key)) {
        final v = row[key];
        if (v != null && v.toString().trim().isNotEmpty) {
          return v.toString().trim();
        }
      }
    }
    for (final entry in row.entries) {
      final key = entry.key.toLowerCase();
      if (key == 'id' || key.contains('created') || key.contains('updated')) {
        continue;
      }
      final v = entry.value;
      if (v != null && v.toString().trim().isNotEmpty) {
        return v.toString().trim();
      }
    }
    return 'Sem nome';
  }

  void _fitToFeatures() {
    if (_features.isEmpty) return;
    final points = <LatLng>[];
    for (final f in _features) {
      points.addAll(f['coords'] as List<LatLng>);
    }
    if (points.isEmpty) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final bounds = LatLngBounds.fromPoints(points);
      try {
        _mapController.fitBounds(
          bounds,
          options: const FitBoundsOptions(
            padding: EdgeInsets.all(32),
            maxZoom: 16,
          ),
        );
      } catch (_) {}
    });
  }

  Future<void> _abrirDetalheQueimada(
    String? id,
    Map<String, dynamic>? raw,
  ) async {
    if (_abrindoDetalhe) return;
    if (id == null) {
      _showFeedbackSnackBar(
        const SnackBar(content: Text('ID do evento não informado')),
      );
      return;
    }
    _abrindoDetalhe = true;
    try {
      final Map<String, dynamic> body;
      if (widget.detalheQueimadaLoader != null) {
        body = await widget.detalheQueimadaLoader!(id);
      } else {
        final uri = Uri.parse(
          '${SupabaseConfig.apiBaseUrl}/eventos/queimadas/$id/detalhe',
        );
        final resp = await http.get(uri).timeout(const Duration(seconds: 15));
        if (resp.statusCode >= 200 && resp.statusCode < 300) {
          body = jsonDecode(resp.body) as Map<String, dynamic>;
        } else {
          throw Exception('HTTP ${resp.statusCode}');
        }
      }
      if (body['ok'] == true) {
        final eventoRaw = body['evento'];
        final proxRaw = body['mais_proximo'];
        final evento = eventoRaw is Map
            ? Map<String, dynamic>.from(eventoRaw)
            : <String, dynamic>{};
        final prox = proxRaw is Map
            ? Map<String, dynamic>.from(proxRaw)
            : <String, dynamic>{};
        if (!mounted) return;
        _mostrarDetalheQueimadaSheet(evento, prox);
      } else {
        throw Exception(body['error'] ?? 'Erro ao consultar detalhe');
      }
    } catch (e) {
      debugPrint('[LinhasTransmissaoView] Erro ao buscar detalhe: $e');
      if (!mounted) return;
      _showFeedbackSnackBar(
        SnackBar(
          content: const Text('Não foi possível consultar o detalhe do evento.'),
          backgroundColor: context.tfColors.danger,
        ),
      );
    } finally {
      _abrindoDetalhe = false;
    }
  }

  void _mostrarDetalheQueimadaSheet(
    Map<String, dynamic> evento,
    Map<String, dynamic> prox,
  ) {
    final isClaro = _isTemaClaroExclusivo(context);
    final distancia = ((prox['distancia_m'] as num?) ?? 0).toStringAsFixed(1);

    if (!isClaro) {
      showModalBottomSheet(
        context: context,
        isScrollControlled: true,
        builder: (ctx) {
          return SafeArea(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(16),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Queimada',
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'Data/hora: ${evento['acq_time'] ?? evento['data_hora'] ?? '-'}',
                  ),
                  Text('Latitude: ${evento['latitude']}'),
                  Text('Longitude: ${evento['longitude']}'),
                  const SizedBox(height: 12),
                  Text(
                    'Mais próximo:',
                    style: Theme.of(context).textTheme.titleSmall,
                  ),
                  Text('Nome: ${prox['nome'] ?? '-'}'),
                  Text('Tipo: ${prox['tipo'] ?? '-'}'),
                  Text('Distância: $distancia m'),
                ],
              ),
            ),
          );
        },
      );
      return;
    }

    final colors = context.tfColors;
    final typography = context.tfTypography;
    final spacing = context.tfSpacing;
    final radius = context.tfRadius;

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: colors.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(radius.lg)),
      ),
      builder: (ctx) {
        final maxSheetHeight = MediaQuery.sizeOf(ctx).height * 0.85;
        return SafeArea(
          top: false,
          child: ConstrainedBox(
            constraints: BoxConstraints(maxHeight: maxSheetHeight),
            child: SingleChildScrollView(
              padding: EdgeInsets.all(spacing.lg),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: [
                      Container(
                        padding: EdgeInsets.all(spacing.sm),
                        decoration: BoxDecoration(
                          color: colors.warningBackground,
                          borderRadius: radius.borderSm,
                          border: Border.all(
                            color: colors.warning.withValues(alpha: 0.4),
                          ),
                        ),
                        child: Icon(
                          Icons.local_fire_department,
                          size: 20,
                          color: colors.warning,
                        ),
                      ),
                      SizedBox(width: spacing.md),
                      Expanded(
                        child: Text(
                          'Queimada',
                          softWrap: true,
                          style: typography.sectionTitle.copyWith(
                            color: colors.textPrimary,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                      TFIconButton(
                        icon: Icons.close,
                        tooltip: 'Fechar',
                        variant: TFIconButtonVariant.subtle,
                        onPressed: () => Navigator.of(ctx).pop(),
                      ),
                    ],
                  ),
                  Divider(height: spacing.lg, color: colors.borderSubtle),
                  Text(
                    'Data/hora: ${evento['acq_time'] ?? evento['data_hora'] ?? '-'}',
                    softWrap: true,
                    style: typography.bodyMedium.copyWith(
                      color: colors.textPrimary,
                    ),
                  ),
                  SizedBox(height: spacing.xs),
                  Text(
                    'Latitude: ${evento['latitude']}',
                    softWrap: true,
                    style: typography.bodyMedium.copyWith(
                      color: colors.textPrimary,
                    ),
                  ),
                  SizedBox(height: spacing.xs),
                  Text(
                    'Longitude: ${evento['longitude']}',
                    softWrap: true,
                    style: typography.bodyMedium.copyWith(
                      color: colors.textPrimary,
                    ),
                  ),
                  SizedBox(height: spacing.md),
                  Container(
                    padding: EdgeInsets.all(spacing.md),
                    decoration: BoxDecoration(
                      color: colors.surfaceSecondary,
                      borderRadius: radius.borderSm,
                      border: Border.all(color: colors.borderSubtle),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          'Mais próximo:',
                          softWrap: true,
                          style: typography.cardTitle.copyWith(
                            color: TFPrimitiveColors.navy800,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        SizedBox(height: spacing.xs),
                        Text(
                          'Nome: ${prox['nome'] ?? '-'}',
                          softWrap: true,
                          style: typography.bodyMedium.copyWith(
                            color: colors.textPrimary,
                          ),
                        ),
                        SizedBox(height: spacing.xxs),
                        Text(
                          'Tipo: ${prox['tipo'] ?? '-'}',
                          softWrap: true,
                          style: typography.bodyMedium.copyWith(
                            color: colors.textPrimary,
                          ),
                        ),
                        SizedBox(height: spacing.xxs),
                        Text(
                          'Distância: $distancia m',
                          softWrap: true,
                          style: typography.bodyMedium.copyWith(
                            color: colors.textPrimary,
                            fontWeight: FontWeight.w600,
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
      },
    );
  }

  InputDecoration _claroInputDecoration(
    BuildContext context, {
    required String labelText,
    required double textScale,
  }) {
    final colors = context.tfColors;
    final typography = context.tfTypography;
    final spacing = context.tfSpacing;
    final radius = context.tfRadius;
    final isLargeText = textScale >= 1.5;

    return InputDecoration(
      labelText: labelText,
      filled: true,
      fillColor: colors.surface,
      contentPadding: EdgeInsets.symmetric(
        horizontal: spacing.md,
        vertical: isLargeText ? spacing.md : spacing.sm + spacing.xxs,
      ),
      labelStyle: typography.bodyMedium.copyWith(color: colors.textSecondary),
      floatingLabelStyle: typography.labelMedium.copyWith(
        color: TFPrimitiveColors.navy800,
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

  Widget _buildClaroDropdownField({
    required BuildContext context,
    required Key fieldKey,
    required String labelText,
    required String? value,
    required List<Map<String, dynamic>> items,
    required ValueChanged<String?> onChanged,
    required double textScale,
  }) {
    final colors = context.tfColors;
    final typography = context.tfTypography;

    return DropdownButtonFormField<String>(
      key: fieldKey,
      initialValue: value,
      isExpanded: true,
      isDense: false,
      itemHeight: null,
      menuMaxHeight: 320,
      dropdownColor: colors.surfaceElevated,
      iconEnabledColor: TFPrimitiveColors.navy800,
      decoration: _claroInputDecoration(
        context,
        labelText: labelText,
        textScale: textScale,
      ),
      selectedItemBuilder: (ctx) => items
          .map(
            (item) => Align(
              alignment: AlignmentDirectional.centerStart,
              child: Text(
                item['nome']?.toString() ?? '',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                softWrap: false,
                style: typography.bodyMedium.copyWith(
                  color: colors.textPrimary,
                ),
              ),
            ),
          )
          .toList(),
      items: items
          .map(
            (item) => DropdownMenuItem<String>(
              value: item['id']?.toString(),
              child: Text(
                item['nome']?.toString() ?? '',
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                softWrap: true,
                style: typography.bodyMedium.copyWith(
                  color: colors.textPrimary,
                ),
              ),
            ),
          )
          .toList(),
      onChanged: onChanged,
    );
  }

  Widget _buildClaroLayerFilterChip({
    required BuildContext context,
    required String label,
    required bool selected,
    required double maxWidth,
    required ValueChanged<bool> onSelected,
  }) {
    final colors = context.tfColors;
    final typography = context.tfTypography;
    final radius = context.tfRadius;

    return ConstrainedBox(
      constraints: BoxConstraints(maxWidth: maxWidth),
      child: FilterChip(
        label: Text(
          label,
          softWrap: true,
          style: typography.labelMedium.copyWith(
            color: selected ? TFPrimitiveColors.navy800 : colors.textPrimary,
            fontWeight: FontWeight.w600,
          ),
        ),
        selected: selected,
        selectedColor: TFPrimitiveColors.navy50,
        backgroundColor: colors.surface,
        checkmarkColor: TFPrimitiveColors.navy800,
        materialTapTargetSize: MaterialTapTargetSize.padded,
        side: BorderSide(
          color: selected ? TFPrimitiveColors.navy800 : colors.borderDefault,
          width: selected ? 1.5 : 1.0,
        ),
        shape: RoundedRectangleBorder(borderRadius: radius.borderSm),
        onSelected: onSelected,
      ),
    );
  }

  Widget _buildClaroControlsCard({
    required BuildContext context,
    required bool isCompact,
    required double textScale,
    required String? safeRegionalId,
    required String? safeDivisaoId,
  }) {
    final colors = context.tfColors;
    final typography = context.tfTypography;
    final spacing = context.tfSpacing;
    final radius = context.tfRadius;

    return TFCard(
      padding: EdgeInsets.all(isCompact ? spacing.md : spacing.lg),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final maxWidth = constraints.maxWidth;
          final stackFilterFields =
              maxWidth < 560 || (maxWidth < 640 && textScale >= 1.5);
          final inlineAtualizar = maxWidth >= 880 && textScale < 1.35;
          final stackBaseMap =
              maxWidth < 560 || (maxWidth < 760 && textScale >= 1.5);
          final wrapLayerControls = maxWidth < 520 || textScale >= 1.5;

          final regionalField = _buildClaroDropdownField(
            context: context,
            fieldKey: ValueKey(
              'lt_regional_${safeRegionalId ?? 'none'}_${_regionais.length}',
            ),
            labelText: 'Regional',
            value: safeRegionalId,
            items: _regionais,
            textScale: textScale,
            onChanged: (val) {
              setState(() {
                _regionalId = val;
                _divisaoId = null;
                _divisoes = [];
              });
              if (val != null) _carregarDivisoes(val);
            },
          );

          final divisaoField = _buildClaroDropdownField(
            context: context,
            fieldKey: ValueKey(
              'lt_divisao_${safeDivisaoId ?? 'none'}_${_divisoes.length}',
            ),
            labelText: 'Divisão',
            value: safeDivisaoId,
            items: _divisoes,
            textScale: textScale,
            onChanged: (val) {
              setState(() {
                _divisaoId = val;
              });
              _carregarArquivos();
            },
          );

          final atualizarButton = TFButton(
            label: 'Atualizar',
            leadingIcon: Icons.refresh,
            variant: TFButtonVariant.primary,
            size: TFButtonSize.medium,
            fullWidth: stackFilterFields,
            allowMultiline: true,
            onPressed: _carregarArquivos,
          );

          final summaryBanner = Container(
            padding: EdgeInsets.symmetric(
              horizontal: spacing.md,
              vertical: spacing.sm,
            ),
            decoration: BoxDecoration(
              color: colors.surfaceSecondary,
              borderRadius: radius.borderSm,
              border: Border.all(color: colors.borderSubtle),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Padding(
                  padding: EdgeInsets.only(top: 2),
                  child: Icon(
                    Icons.layers_outlined,
                    size: 16,
                    color: TFPrimitiveColors.navy800,
                  ),
                ),
                SizedBox(width: spacing.sm),
                Expanded(
                  child: Text(
                    'Arquivos: ${_arquivos.length} • Features carregadas: ${_features.length}',
                    softWrap: true,
                    style: typography.bodySmall.copyWith(
                      color: colors.textPrimary,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ),
              ],
            ),
          );

          final baseMapSelector = Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                'Mapa-base',
                softWrap: true,
                style: typography.labelSmall.copyWith(
                  color: colors.textSecondary,
                  fontWeight: FontWeight.w600,
                ),
              ),
              SizedBox(height: spacing.xs),
              Container(
                constraints: const BoxConstraints(minHeight: 44),
                padding: EdgeInsets.symmetric(
                  horizontal: spacing.md,
                  vertical: spacing.xs,
                ),
                decoration: BoxDecoration(
                  color: colors.surface,
                  borderRadius: radius.borderSm,
                  border: Border.all(color: colors.borderDefault),
                ),
                child: Row(
                  children: [
                    const Icon(
                      Icons.map_outlined,
                      size: 18,
                      color: TFPrimitiveColors.navy800,
                    ),
                    SizedBox(width: spacing.sm),
                    Expanded(
                      child: DropdownButtonHideUnderline(
                        child: DropdownButton<String>(
                          value: _baseMap,
                          isExpanded: true,
                          itemHeight: null,
                          menuMaxHeight: 240,
                          dropdownColor: colors.surfaceElevated,
                          iconEnabledColor: TFPrimitiveColors.navy800,
                          style: typography.bodyMedium.copyWith(
                            color: colors.textPrimary,
                            fontWeight: FontWeight.w500,
                          ),
                          selectedItemBuilder: (ctx) =>
                              const ['Satélite', 'Mapa de ruas']
                                  .map(
                                    (label) => Align(
                                      alignment:
                                          AlignmentDirectional.centerStart,
                                      child: Text(
                                        label,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        softWrap: false,
                                        style: typography.bodyMedium.copyWith(
                                          color: colors.textPrimary,
                                          fontWeight: FontWeight.w500,
                                        ),
                                      ),
                                    ),
                                  )
                                  .toList(),
                          items: [
                            DropdownMenuItem(
                              value: 'satellite',
                              child: Text(
                                'Satélite',
                                softWrap: true,
                                style: typography.bodyMedium.copyWith(
                                  color: colors.textPrimary,
                                ),
                              ),
                            ),
                            DropdownMenuItem(
                              value: 'streets',
                              child: Text(
                                'Mapa de ruas',
                                softWrap: true,
                                style: typography.bodyMedium.copyWith(
                                  color: colors.textPrimary,
                                ),
                              ),
                            ),
                          ],
                          onChanged: (v) {
                            if (v == null) return;
                            setState(() => _baseMap = v);
                          },
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          );

          final queimadasChip = _buildClaroLayerFilterChip(
            context: context,
            label: '🔥 Queimadas',
            selected: _showQueimadas,
            maxWidth: maxWidth,
            onSelected: (val) {
              setState(() => _showQueimadas = val);
              _carregarEventos();
            },
          );

          final raiosChip = _buildClaroLayerFilterChip(
            context: context,
            label: '⚡ Raios',
            selected: _showRaios,
            maxWidth: maxWidth,
            onSelected: (val) {
              setState(() => _showRaios = val);
              _carregarEventos();
            },
          );

          final eventosRefreshControl = _loadingEventos
              ? Padding(
                  padding: EdgeInsets.symmetric(horizontal: spacing.sm),
                  child: const TFLoading(mode: TFLoadingMode.inline, size: 18),
                )
              : TFIconButton(
                  tooltip: 'Atualizar eventos',
                  variant: TFIconButtonVariant.subtle,
                  onPressed: _carregarEventos,
                  icon: Icons.refresh,
                );

          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    padding: EdgeInsets.all(spacing.sm),
                    decoration: BoxDecoration(
                      color: TFPrimitiveColors.navy50,
                      borderRadius: radius.borderSm,
                      border: Border.all(color: TFPrimitiveColors.navy100),
                    ),
                    child: const Icon(
                      Icons.alt_route,
                      size: 20,
                      color: TFPrimitiveColors.navy800,
                    ),
                  ),
                  SizedBox(width: spacing.md),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          'Mapa dos arquivos KMZ/KML',
                          softWrap: true,
                          style: typography.sectionTitle.copyWith(
                            color: colors.textPrimary,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        SizedBox(height: spacing.xxs),
                        Text(
                          'Selecione regional, divisão, mapa-base e camadas de eventos.',
                          softWrap: true,
                          style: typography.bodySmall.copyWith(
                            color: colors.textSecondary,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              Divider(height: spacing.xl, color: colors.borderSubtle),
              if (stackFilterFields) ...[
                regionalField,
                SizedBox(height: spacing.md),
                divisaoField,
                SizedBox(height: spacing.md),
                atualizarButton,
              ] else if (!inlineAtualizar) ...[
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(child: regionalField),
                    SizedBox(width: spacing.md),
                    Expanded(child: divisaoField),
                  ],
                ),
                SizedBox(height: spacing.md),
                Align(
                  alignment: Alignment.centerLeft,
                  child: atualizarButton,
                ),
              ] else
                Row(
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    Expanded(child: regionalField),
                    SizedBox(width: spacing.md),
                    Expanded(child: divisaoField),
                    SizedBox(width: spacing.md),
                    atualizarButton,
                  ],
                ),
              SizedBox(height: spacing.md),
              if (stackBaseMap) ...[
                summaryBanner,
                SizedBox(height: spacing.sm),
                baseMapSelector,
              ] else
                Row(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Expanded(child: summaryBanner),
                    SizedBox(width: spacing.md),
                    SizedBox(width: 240, child: baseMapSelector),
                  ],
                ),
              Divider(height: spacing.xl, color: colors.borderSubtle),
              Text(
                'Camadas de eventos',
                softWrap: true,
                style: typography.labelSmall.copyWith(
                  color: colors.textSecondary,
                  fontWeight: FontWeight.w600,
                ),
              ),
              SizedBox(height: spacing.xs),
              if (wrapLayerControls)
                Wrap(
                  spacing: spacing.sm,
                  runSpacing: spacing.sm,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    queimadasChip,
                    raiosChip,
                    eventosRefreshControl,
                  ],
                )
              else
                Row(
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    Expanded(
                      child: Wrap(
                        spacing: spacing.sm,
                        runSpacing: spacing.sm,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [queimadasChip, raiosChip],
                      ),
                    ),
                    SizedBox(width: spacing.sm),
                    eventosRefreshControl,
                  ],
                ),
            ],
          );
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    _hasCompletedFirstBuild = true;
    final isClaro = _isTemaClaroExclusivo(context);
    final colors = context.tfColors;
    final typography = context.tfTypography;
    final spacing = context.tfSpacing;
    final radius = context.tfRadius;
    final mediaSize = MediaQuery.sizeOf(context);
    final textScale = MediaQuery.textScalerOf(context).scale(1.0);
    final isCompact = mediaSize.width < TFBreakpoints.xs;

    final safeRegionalId =
        _regionais.any((r) => r['id']?.toString() == _regionalId)
            ? _regionalId
            : null;
    final safeDivisaoId =
        _divisoes.any((d) => d['id']?.toString() == _divisaoId)
            ? _divisaoId
            : null;

    final markers = <Marker>[];
    final polylines = <Polyline>[];
    final tileUrl = _baseMap == 'satellite'
        ? 'https://server.arcgisonline.com/ArcGIS/rest/services/World_Imagery/MapServer/tile/{z}/{y}/{x}'
        : 'https://tile.openstreetmap.org/{z}/{x}/{y}.png';
    final tileAttribution = _baseMap == 'satellite'
        ? 'Tiles © Esri — Source: Esri, Garmin, GEBCO, NOAA NGDC, and other contributors'
        : '© OpenStreetMap contributors';

    for (final f in _features) {
      final coords = f['coords'] as List<LatLng>;
      final isLine = f['is_line'] == true;
      if (isLine && coords.length >= 2) {
        polylines.add(
          Polyline(
            points: coords,
            color: isClaro
                ? TFPrimitiveColors.blue600.withValues(alpha: 0.85)
                : Colors.blue.withValues(alpha: 0.7),
            strokeWidth: 4,
          ),
        );
      } else if (coords.isNotEmpty) {
        markers.add(
          Marker(
            point: coords.first,
            width: isClaro ? 36 : 32,
            height: isClaro ? 36 : 32,
            child: isClaro
                ? Container(
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.92),
                      shape: BoxShape.circle,
                      border: Border.all(color: colors.danger, width: 1.5),
                    ),
                    child: Icon(Icons.place, color: colors.danger, size: 22),
                  )
                : const Icon(Icons.place, color: Colors.red, size: 28),
          ),
        );
      }
    }

    if (_showQueimadas) {
      markers.addAll(
        _queimadaPoints.map(
          (p) => Marker(
            point: LatLng(p['lat'] as double, p['lon'] as double),
            width: isClaro ? 44 : 32,
            height: isClaro ? 44 : 32,
            child: isClaro
                ? Tooltip(
                    message: 'Detalhes da queimada',
                    child: GestureDetector(
                      behavior: HitTestBehavior.opaque,
                      onTap: () => _abrirDetalheQueimada(
                        p['id']?.toString(),
                        p['raw'] as Map<String, dynamic>?,
                      ),
                      child: Center(
                        child: Container(
                          width: 34,
                          height: 34,
                          decoration: BoxDecoration(
                            color: colors.warningBackground.withValues(
                              alpha: 0.95,
                            ),
                            shape: BoxShape.circle,
                            border: Border.all(
                              color: colors.warning,
                              width: 1.5,
                            ),
                          ),
                          child: Icon(
                            Icons.local_fire_department,
                            color: colors.warning,
                            size: 20,
                          ),
                        ),
                      ),
                    ),
                  )
                : GestureDetector(
                    onTap: () => _abrirDetalheQueimada(
                      p['id']?.toString(),
                      p['raw'] as Map<String, dynamic>?,
                    ),
                    child: const Icon(
                      Icons.local_fire_department,
                      color: Colors.orange,
                      size: 24,
                    ),
                  ),
          ),
        ),
      );
    }

    if (_showRaios) {
      markers.addAll(
        _raioPoints.map(
          (p) => Marker(
            point: LatLng(p['lat'] as double, p['lon'] as double),
            width: isClaro ? 34 : 28,
            height: isClaro ? 34 : 28,
            child: isClaro
                ? Container(
                    decoration: BoxDecoration(
                      color: TFPrimitiveColors.navy800.withValues(alpha: 0.9),
                      shape: BoxShape.circle,
                      border: Border.all(
                        color: TFPrimitiveColors.amber400,
                        width: 1.5,
                      ),
                    ),
                    child: const Icon(
                      Icons.bolt,
                      color: TFPrimitiveColors.amber400,
                      size: 18,
                    ),
                  )
                : const Icon(Icons.bolt, color: Colors.yellow, size: 22),
          ),
        ),
      );
    }

    final mapWidget = FlutterMap(
      options: MapOptions(
        initialCenter: _center,
        initialZoom: 10,
        interactionOptions: const InteractionOptions(
          flags: ~InteractiveFlag.rotate,
        ),
      ),
      children: [
        TileLayer(
          urlTemplate: tileUrl,
          userAgentPackageName: 'com.taskflow.app',
          tileProvider: widget.tileProvider ?? CancellableNetworkTileProvider(),
          maxZoom: 19,
          minZoom: 2,
          // attributionBuilder está disponível apenas em versões mais novas;
          // exibimos a atribuição abaixo do mapa.
        ),
        if (polylines.isNotEmpty) PolylineLayer(polylines: polylines),
        if (markers.isNotEmpty) MarkerLayer(markers: markers),
      ],
    );

    if (!isClaro) {
      return Scaffold(
        appBar: AppBar(title: const Text('Linhas de Transmissão')),
        body: SingleChildScrollView(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(12),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Mapa dos arquivos KMZ/KML',
                        style: TextStyle(fontWeight: FontWeight.bold),
                      ),
                      const SizedBox(height: 12),
                      LayoutBuilder(
                        builder: (context, constraints) {
                          final regionalField = DropdownButtonFormField<String>(
                            key: ValueKey(
                              'lt_legacy_regional_${safeRegionalId ?? 'none'}_${_regionais.length}',
                            ),
                            initialValue: safeRegionalId,
                            isExpanded: true,
                            decoration: const InputDecoration(
                              labelText: 'Regional',
                              border: OutlineInputBorder(),
                              isDense: true,
                            ),
                            items: _regionais
                                .map(
                                  (r) => DropdownMenuItem(
                                    value: r['id']?.toString(),
                                    child: Text(
                                      r['nome']?.toString() ?? '',
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                  ),
                                )
                                .toList(),
                            onChanged: (val) {
                              setState(() {
                                _regionalId = val;
                                _divisaoId = null;
                                _divisoes = [];
                              });
                              if (val != null) _carregarDivisoes(val);
                            },
                          );
                          final divisaoField = DropdownButtonFormField<String>(
                            key: ValueKey(
                              'lt_legacy_divisao_${safeDivisaoId ?? 'none'}_${_divisoes.length}',
                            ),
                            initialValue: safeDivisaoId,
                            isExpanded: true,
                            decoration: const InputDecoration(
                              labelText: 'Divisão',
                              border: OutlineInputBorder(),
                              isDense: true,
                            ),
                            items: _divisoes
                                .map(
                                  (d) => DropdownMenuItem(
                                    value: d['id']?.toString(),
                                    child: Text(
                                      d['nome']?.toString() ?? '',
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                  ),
                                )
                                .toList(),
                            onChanged: (val) {
                              setState(() {
                                _divisaoId = val;
                              });
                              _carregarArquivos();
                            },
                          );
                          final refreshBtn = ElevatedButton.icon(
                            onPressed: _carregarArquivos,
                            icon: const Icon(Icons.refresh),
                            label: const Text('Atualizar'),
                          );
                          if (constraints.maxWidth < 520) {
                            return Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                regionalField,
                                const SizedBox(height: 8),
                                divisaoField,
                                const SizedBox(height: 8),
                                Align(
                                  alignment: Alignment.centerRight,
                                  child: refreshBtn,
                                ),
                              ],
                            );
                          }
                          return Row(
                            children: [
                              Expanded(child: regionalField),
                              const SizedBox(width: 12),
                              Expanded(child: divisaoField),
                              const SizedBox(width: 12),
                              refreshBtn,
                            ],
                          );
                        },
                      ),
                      const SizedBox(height: 8),
                      Wrap(
                        alignment: WrapAlignment.spaceBetween,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        spacing: 12,
                        runSpacing: 4,
                        children: [
                          Text(
                            'Arquivos: ${_arquivos.length} • Features carregadas: ${_features.length}',
                          ),
                          DropdownButton<String>(
                            value: _baseMap,
                            underline: const SizedBox(),
                            items: const [
                              DropdownMenuItem(
                                value: 'satellite',
                                child: Text('Satélite'),
                              ),
                              DropdownMenuItem(
                                value: 'streets',
                                child: Text('Mapa de ruas'),
                              ),
                            ],
                            onChanged: (v) {
                              if (v == null) return;
                              setState(() => _baseMap = v);
                            },
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      Wrap(
                        alignment: WrapAlignment.spaceBetween,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        spacing: 8,
                        runSpacing: 6,
                        children: [
                          Wrap(
                            spacing: 8,
                            runSpacing: 6,
                            children: [
                              FilterChip(
                                label: const Text('🔥 Queimadas'),
                                selected: _showQueimadas,
                                onSelected: (val) {
                                  setState(() => _showQueimadas = val);
                                  _carregarEventos();
                                },
                              ),
                              FilterChip(
                                label: const Text('⚡ Raios'),
                                selected: _showRaios,
                                onSelected: (val) {
                                  setState(() => _showRaios = val);
                                  _carregarEventos();
                                },
                              ),
                            ],
                          ),
                          if (_loadingEventos)
                            const Padding(
                              padding: EdgeInsets.symmetric(horizontal: 8),
                              child: SizedBox(
                                width: 18,
                                height: 18,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                ),
                              ),
                            )
                          else
                            IconButton(
                              tooltip: 'Atualizar eventos',
                              onPressed: _carregarEventos,
                              icon: const Icon(Icons.refresh),
                            ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 12),
              Card(
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
                clipBehavior: Clip.antiAlias,
                child: SizedBox(
                  height: 420,
                  child: _loading
                      ? const Center(child: CircularProgressIndicator())
                      : mapWidget,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                tileAttribution,
                style: const TextStyle(fontSize: 10, color: Colors.grey),
              ),
            ],
          ),
        ),
      );
    }

    final mapHeight = mediaSize.height < 700 ? 320.0 : 420.0;

    return Scaffold(
      backgroundColor: colors.background,
      appBar: AppBar(
        backgroundColor: TFPrimitiveColors.navy800,
        foregroundColor: Colors.white,
        elevation: 0,
        toolbarHeight: textScale >= 1.6 ? 64.0 : kToolbarHeight,
        title: const Text(
          'Linhas de Transmissão',
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
      ),
      body: SingleChildScrollView(
        padding: EdgeInsets.all(isCompact ? spacing.md : spacing.lg),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _buildClaroControlsCard(
              context: context,
              isCompact: isCompact,
              textScale: textScale,
              safeRegionalId: safeRegionalId,
              safeDivisaoId: safeDivisaoId,
            ),
            SizedBox(height: spacing.md),
            TFCard(
              padding: EdgeInsets.zero,
              child: ClipRRect(
                borderRadius: BorderRadius.circular(radius.md - 1),
                child: SizedBox(
                  height: mapHeight,
                  child: _loading
                      ? const TFLoading(
                          mode: TFLoadingMode.section,
                          message: 'Carregando mapa...',
                        )
                      : mapWidget,
                ),
              ),
            ),
            SizedBox(height: spacing.sm),
            Text(
              tileAttribution,
              softWrap: true,
              style: typography.caption.copyWith(color: colors.textSecondary),
            ),
          ],
        ),
      ),
    );
  }
}
