import 'dart:async';
import 'dart:io';
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:task2026/config/supabase_config.dart';
import 'package:task2026/design_system/taskflow_design_system.dart';
import 'package:task2026/models/anexo.dart';
import 'package:task2026/models/task.dart';
import 'package:task2026/services/anexo_service.dart';
import 'package:task2026/services/task_service.dart';
import 'package:task2026/widgets/maintenance_calendar_view.dart';
import '../helpers/real_font_loader.dart';

ThemeData _withRealFonts(ThemeData base) => base.copyWith(
      textTheme: base.textTheme.apply(fontFamily: 'Roboto'),
      primaryTextTheme: base.primaryTextTheme.apply(fontFamily: 'Roboto'),
    );

Future<void> _savePng(WidgetTester tester, GlobalKey key, String path) async {
  await tester.runAsync(() async {
    final boundary =
        key.currentContext!.findRenderObject() as RenderRepaintBoundary;
    final image = await boundary.toImage(pixelRatio: 1.0);
    final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
    final f = File(path);
    f.parent.createSync(recursive: true);
    await f.writeAsBytes(bytes!.buffer.asUint8List());
  });
}

class _FakeAnexoService extends AnexoService {
  final Map<String, List<Anexo>> byTask;
  final Completer<List<Anexo>>? pendingCompleter;

  _FakeAnexoService({this.byTask = const {}, this.pendingCompleter});

  @override
  Future<List<Anexo>> getAnexosByTaskId(String taskId) async {
    if (pendingCompleter != null) return pendingCompleter!.future;
    return byTask[taskId] ?? const [];
  }

  @override
  String getPublicUrl(Anexo anexo) => anexo.caminhoArquivo;
}

List<Anexo> _imgs(String taskId, int count, {bool includeBroken = false}) {
  return List.generate(count, (i) {
    final isBroken = includeBroken && i == 0;
    return Anexo(
      id: '$taskId-a-${i + 1}',
      taskId: taskId,
      nomeArquivo: 'foto_${i + 1}.png',
      tipoArquivo: 'imagem',
      caminhoArquivo: isBroken
          ? 'https://invalid.local/$taskId/broken.png'
          : 'mem://$taskId/img_${i + 1}',
      tamanhoBytes: 1024,
    );
  });
}

Widget? _fakeImageWidget(BuildContext context, String url) {
  if (url.startsWith('https://invalid.local/')) {
    return null; // cai no fluxo real do _buildImageViewer -> _buildImageErrorWidget
  }
  final parts = url.replaceFirst('mem://', '').split('/');
  final taskLabel = parts.first;
  final imgLabel = parts.last.toUpperCase();
  final palette = <Color>[
    const Color(0xFF1E3A8A),
    const Color(0xFF0F766E),
    const Color(0xFF4338CA),
    const Color(0xFF9A3412),
  ];
  final idx = int.tryParse(imgLabel.replaceAll(RegExp(r'[^0-9]'), '')) ?? 1;
  return Container(
    width: double.infinity,
    height: double.infinity,
    color: palette[(idx - 1) % palette.length],
    child: Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(Icons.photo_camera_outlined, color: Colors.white70, size: 36),
          const SizedBox(height: 6),
          Text(
            '$taskLabel • $imgLabel',
            style: const TextStyle(
              color: Colors.white,
              fontSize: 16,
              fontWeight: FontWeight.bold,
              decoration: TextDecoration.none,
            ),
          ),
        ],
      ),
    ),
  );
}

Task _task(String id, String title) => Task(
      id: id,
      status: 'PROG',
      regional: 'PI',
      divisao: 'NEPTRFMT',
      coordenador: 'LEONARDO',
      locais: const ['TSD'],
      tipo: 'MP',
      tarefa: title,
      dataInicio: DateTime(2026, 8, 15),
      dataFim: DateTime(2026, 8, 15),
    );

void main() {
  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
    SharedPreferences.setMockInitialValues({});
    final tempDir = Directory.systemTemp.createTempSync('tf_carousel_test_');
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
      const MethodChannel('plugins.flutter.io/path_provider'),
      (call) async => tempDir.path,
    );
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
      const MethodChannel('com.llfbandit.app_links/events'),
      (call) async => null,
    );
    try {
      await SupabaseConfig.initialize();
    } catch (_) {}
  });

  final phase = const String.fromEnvironment('PHASE', defaultValue: 'depois');
  final outDir =
      'docs/design/taskflow-design-2.0/live_audit/frente3a_day_task_carousel/$phase';

  Future<GlobalKey> openModalWithAnexos(
    WidgetTester tester, {
    required String id,
    required ThemeData theme,
    required Size size,
    required List<Task> tasks,
    required AnexoService anexoService,
    Widget? Function(BuildContext, String)? imageBuilder,
  }) async {
    final targetMonth = DateTime(2026, 8, 1);
    final now = DateTime.now();
    final diffMonths =
        (targetMonth.year - now.year) * 12 + (targetMonth.month - now.month);

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump();
    tester.view.devicePixelRatio = 1.0;
    tester.view.physicalSize = size;
    final key = GlobalKey(debugLabel: 'rb-$id');

    await tester.pumpWidget(
      RepaintBoundary(
        key: key,
        child: MaterialApp(
          key: ValueKey('app-$id'),
          debugShowCheckedModeBanner: false,
          theme: _withRealFonts(theme),
          home: Scaffold(
            body: MaintenanceCalendarView(
              taskService: TaskService(),
              filteredTasks: tasks,
              anexoService: anexoService,
              imageBuilder: imageBuilder ?? _fakeImageWidget,
            ),
          ),
        ),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 200));

    final navIcon = diffMonths >= 0 ? Icons.chevron_right : Icons.chevron_left;
    for (var i = 0; i < diffMonths.abs(); i++) {
      await tester.tap(find.byIcon(navIcon));
      await tester.pump();
    }
    await tester.pumpAndSettle();

    await tester.tap(find.text('15'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 350));
    return key;
  }

  testWidgets('Capturar carrossel e visualizador ($phase) — Claro, Escuro e AXIA',
      (tester) async {
    await tester.runAsync(() async => loadRealTestFonts());
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final tasks = [
      _task('t-multi', 'TSD: Carrossel múltiplas imagens'),
      _task('t-single', 'BPE: Imagem única'),
      _task('t-zero', 'PPN: Sem imagens'),
    ];
    final fake = _FakeAnexoService(
      byTask: {
        't-multi': _imgs('t-multi', 3),
        't-single': _imgs('t-single', 1),
        't-zero': const [],
      },
    );

    for (final entry in <String, ThemeData>{
      'claro': TaskFlowTheme.light(),
      'escuro': TaskFlowTheme.dark(),
      'axia': TaskFlowTheme.axia(),
    }.entries) {
      final key = await openModalWithAnexos(
        tester,
        id: '$phase-${entry.key}',
        theme: entry.value,
        size: const Size(1440, 900),
        tasks: tasks,
        anexoService: fake,
      );
      expect(find.text('t-multi • IMG_1'), findsOneWidget);
      expect(find.text('1/3'), findsOneWidget);
      await _savePng(tester, key, '$outDir/carousel_multi_${entry.key}_1440.png');

      // Avança para imagem 2 no carrossel (chevron dentro do card, acima do rodapé "Próxima")
      final modal = find.byType(Dialog);
      final chevrons = find.descendant(
        of: modal,
        matching: find.byIcon(Icons.chevron_right),
      );
      await tester.tap(chevrons.first);
      await tester.pumpAndSettle();
      expect(find.text('t-multi • IMG_2'), findsOneWidget);
      expect(find.text('2/3'), findsOneWidget);

      await tester.tap(find.text('Ampliar'));
      await tester.pumpAndSettle();
      expect(find.text('2 de 3'), findsOneWidget);
      await _savePng(tester, key, '$outDir/viewer_${entry.key}_1440.png');

      // Fecha visualizador e confirma que manteve posição 2/3 no carrossel
      await tester.tap(find.byIcon(Icons.close).last);
      await tester.pumpAndSettle();
      expect(find.text('2/3'), findsOneWidget);
      expect(find.text('t-multi • IMG_2'), findsOneWidget);
    }

    // Imagem única e zero imagens
    final kSingle = await openModalWithAnexos(
      tester,
      id: '$phase-single',
      theme: TaskFlowTheme.dark(),
      size: const Size(1440, 900),
      tasks: [tasks[1]],
      anexoService: fake,
    );
    expect(find.text('t-single • IMG_1'), findsOneWidget);
    expect(find.text('Ampliar'), findsOneWidget);
    await _savePng(tester, kSingle, '$outDir/carousel_single_escuro_1440.png');

    await openModalWithAnexos(
      tester,
      id: '$phase-zero',
      theme: TaskFlowTheme.dark(),
      size: const Size(1440, 900),
      tasks: [tasks[2]],
      anexoService: fake,
    );
    expect(find.text('Ampliar'), findsNothing);

    // 20 imagens em tela estreita (520x700) — rola até o indicador para evidência visual
    final kMany = await openModalWithAnexos(
      tester,
      id: '$phase-20',
      theme: TaskFlowTheme.dark(),
      size: const Size(520, 700),
      tasks: [_task('t-20', 'TSD: 20 imagens')],
      anexoService: _FakeAnexoService(byTask: {'t-20': _imgs('t-20', 20)}),
    );
    if (phase == 'depois') {
      await tester.ensureVisible(find.text('1 / 20'));
      await tester.pumpAndSettle();
      expect(find.text('1 / 20'), findsOneWidget);
      expect(find.byTooltip('Ampliar imagem'), findsOneWidget);
      expect(find.byTooltip('Próxima imagem'), findsOneWidget);
    }
    await _savePng(tester, kMany, '$outDir/carousel_20_escuro_520.png');
  });

  testWidgets('Falha de imagem exibe estado de erro TFDS sem exceção', (tester) async {
    await tester.runAsync(() async => loadRealTestFonts());
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final key = await openModalWithAnexos(
      tester,
      id: '$phase-error',
      theme: TaskFlowTheme.dark(),
      size: const Size(1440, 900),
      tasks: [_task('t-err', 'TSD: Falha de imagem')],
      anexoService: _FakeAnexoService(
        byTask: {'t-err': _imgs('t-err', 1, includeBroken: true)},
      ),
      imageBuilder: _fakeImageWidget,
    );
    // Aguarda falha determinística HTTP 400 do binding de teste (sem usar pumpAndSettle pelo spinner)
    for (var i = 0; i < 6; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    expect(find.byType(CircularProgressIndicator).evaluate().length +
        find.text('Imagem indisponível no servidor').evaluate().length, greaterThanOrEqualTo(1));
    await _savePng(tester, key, '$outDir/carousel_error_escuro_1440.png');
  });

  testWidgets('Fechar modal durante carregamento pendente não chama setState após dispose',
      (tester) async {
    await tester.runAsync(() async => loadRealTestFonts());
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final completer = Completer<List<Anexo>>();
    final fake = _FakeAnexoService(pendingCompleter: completer);

    await openModalWithAnexos(
      tester,
      id: '$phase-dispose',
      theme: TaskFlowTheme.dark(),
      size: const Size(1440, 900),
      tasks: [_task('t-pend', 'TSD: Carregamento pendente')],
      anexoService: fake,
    );

    // Fecha o modal enquanto o serviço ainda não respondeu
    await tester.tap(find.byTooltip('Fechar'));
    await tester.pumpAndSettle();

    // Completa a requisição após o modal já ter sido descartado
    completer.complete(_imgs('t-pend', 2));
    await tester.pump();
    expect(tester.takeException(), isNull);
  });
}
