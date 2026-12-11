import 'dart:io';
import 'dart:math' as math;
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:task2026/config/supabase_config.dart';
import 'package:task2026/design_system/taskflow_design_system.dart';
import 'package:task2026/models/anexo.dart';
import 'package:task2026/models/nota_sap.dart';
import 'package:task2026/models/nota_sap_analise.dart';
import 'package:task2026/models/task.dart';
import 'package:task2026/services/anexo_service.dart';
import 'package:task2026/services/nota_sap_analise_service.dart';
import 'package:task2026/widgets/anexos_section.dart';
import 'package:task2026/widgets/common/activity_table_style.dart';
import 'package:task2026/widgets/common/sap_table_style.dart';
import 'package:task2026/widgets/task/task_sap_notes_section.dart';
import 'package:task2026/widgets/task_form_dialog.dart';
import '../helpers/real_font_loader.dart';

class _MockAnexoService implements AnexoService {
  @override
  Future<List<Anexo>> getAnexosByTask(String taskId) async => [];

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _MockNotaSapAnaliseService implements NotaSapAnaliseService {
  @override
  Future<Map<String, NotaSapResumoAnalise>> buscarResumoAnalises(
    List<String> notaIds, {
    bool forceRefresh = false,
  }) async {
    return {
      for (final id in notaIds)
        id: NotaSapResumoAnalise(
          notaSapId: id,
          status: NotaAnaliseStatus.concluida,
          quantidadeMateriais: 2,
          quantidadeAnexos: 1,
          quantidadeComentarios: 1,
        ),
    };
  }

  @override
  Future<NotaSapAnalise?> buscarAnalise(String notaId) async {
    return NotaSapAnalise(
      id: 'an-2d-1',
      notaSapId: notaId,
      statusAnalise: NotaAnaliseStatus.concluida,
      escopoDetalhado:
          'Substituição de para-raios 74T2 com ensaio dielétrico e inspeção termográfica.',
      diagnosticoPrevio: 'Elevação térmica identificada no terminal fase B.',
      analistaNome: 'Eng. Carlos Silva',
      quantidadeTecnicos: 3,
      estimativaHoras: 6.5,
      necessitaDesligamento: true,
    );
  }

  @override
  Future<List<NotaSapMaterial>> listarMateriais(String notaId) async {
    return [
      NotaSapMaterial(
        id: 'mat-2d-1',
        notaSapId: notaId,
        codigoSap: '40012345',
        descricao: 'Para-raios polimérico ZnO 230kV',
        quantidade: 3,
        unidade: 'UN',
      ),
      NotaSapMaterial(
        id: 'mat-2d-2',
        notaSapId: notaId,
        codigoSap: '40099881',
        descricao: 'Conector bimetálico paralelo',
        quantidade: 6,
        unidade: 'UN',
      ),
    ];
  }

  @override
  Future<List<NotaSapAnexo>> listarAnexos(String notaId) async => [];

  @override
  Future<List<NotaSapComentario>> listarComentarios(String notaId) async {
    return [
      NotaSapComentario(
        id: 'com-2d-1',
        notaSapId: notaId,
        usuarioId: 'usr-1',
        usuarioNome: 'Eng. Carlos Silva',
        mensagem: 'Escopo validado em campo com coordenação da regional.',
        createdAt: DateTime(2026, 12, 10, 14, 30),
      ),
    ];
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

double _wcagContrastRatio(Color a, Color b) {
  final l1 = a.computeLuminance();
  final l2 = b.computeLuminance();
  final brightest = math.max(l1, l2);
  final darkest = math.min(l1, l2);
  return (brightest + 0.05) / (darkest + 0.05);
}

ThemeData _withRealFonts(ThemeData base) {
  return base.copyWith(
    textTheme: base.textTheme.apply(fontFamily: 'Roboto'),
    primaryTextTheme: base.primaryTextTheme.apply(fontFamily: 'Roboto'),
  );
}

Future<void> _saveRepaintBoundaryPng(
  WidgetTester tester,
  GlobalKey key,
  String filePath,
) async {
  await tester.runAsync(() async {
    final boundary =
        key.currentContext!.findRenderObject() as RenderRepaintBoundary;
    final image = await boundary.toImage(pixelRatio: 1.0);
    final byteData = await image.toByteData(format: ui.ImageByteFormat.png);
    final file = File(filePath);
    file.parent.createSync(recursive: true);
    await file.writeAsBytes(byteData!.buffer.asUint8List());
  });
}

void main() {
  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    SharedPreferences.setMockInitialValues({});
    try {
      await SupabaseConfig.initialize();
    } catch (_) {}
  });
  final fixtureTask = Task(
    id: 'task-2d-1',
    status: 'PRO',
    regional: 'PI',
    divisao: 'NEPTRFMT',
    locais: const ['TSD', 'TSA'],
    tipo: 'MP',
    tarefa: 'TSD: PMM trafo 05T2/TSD - Substituição de para-raios',
    executores: const ['JOÃO PEDRO', 'MARCOS PAULO'],
    coordenador: 'LEONARDO',
    dataInicio: DateTime(2026, 12, 10, 8, 0),
    dataFim: DateTime(2026, 12, 12, 17, 0),
    horasPrevistas: 18.5,
    horasExecutadas: 12.0,
    precisaSi: true,
    notaSapIdsParaVincular: const ['nota-2d-1'],
    ganttSegments: [
      GanttSegment(
        dataInicio: DateTime(2026, 12, 10, 8, 0),
        dataFim: DateTime(2026, 12, 10, 12, 0),
        label: 'Deslocamento',
        tipo: 'MP',
        tipoPeriodo: 'DESLOCAMENTO',
      ),
      GanttSegment(
        dataInicio: DateTime(2026, 12, 10, 13, 0),
        dataFim: DateTime(2026, 12, 12, 17, 0),
        label: 'Execução',
        tipo: 'MP',
        tipoPeriodo: 'EXECUCAO',
      ),
    ],
  );

  final fixtureNota = NotaSAP(
    id: 'nota-2d-1',
    nota: '100023456',
    tipo: 'NM',
    descricao: 'Substituição de para-raios 74T2 na subestação TSD',
    local: 'TSD',
    statusUsuario: 'ABER',
  );

  group('Subetapa 2D — Regras de Negócio e Contraste WCAG do TaskFormDialog', () {
    test('Preserva períodos, horas previstas/executadas e vínculos em Task.copyWith', () {
      final copied = fixtureTask.copyWith(
        horasExecutadas: 16.0,
        status: 'ANDA',
      );
      expect(copied.id, fixtureTask.id);
      expect(copied.ganttSegments.length, 2);
      expect(copied.ganttSegments[0].tipoPeriodo, 'DESLOCAMENTO');
      expect(copied.ganttSegments[1].tipoPeriodo, 'EXECUCAO');
      expect(copied.horasPrevistas, 18.5);
      expect(copied.horasExecutadas, 16.0);
      expect(copied.locais, const ['TSD', 'TSA']);
      expect(copied.executores, const ['JOÃO PEDRO', 'MARCOS PAULO']);
      expect(copied.notaSapIdsParaVincular, const ['nota-2d-1']);
      expect(copied.precisaSi, isTrue);
    });

    for (final entry in <String, ThemeData>{
      'Claro': TaskFlowTheme.light(),
      'Escuro': TaskFlowTheme.dark(),
      'AXIA': TaskFlowTheme.axia(),
    }.entries) {
      testWidgets(
        'Tokens TFDS do TaskFormDialog e TaskViewDialog atendem WCAG AA (>= 4.5:1) no tema ${entry.key}',
        (tester) async {
          tester.view.physicalSize = const Size(1440, 900);
          tester.view.devicePixelRatio = 1.0;
          addTearDown(tester.view.resetPhysicalSize);
          addTearDown(tester.view.resetDevicePixelRatio);

          late BuildContext capturedCtx;
          await tester.pumpWidget(
            MaterialApp(
              theme: entry.value,
              home: Builder(
                builder: (ctx) {
                  capturedCtx = ctx;
                  return const Scaffold(body: SizedBox.shrink());
                },
              ),
            ),
          );

          final colors = capturedCtx.tfColors;
          final isDark = Theme.of(capturedCtx).brightness == Brightness.dark;
          final primaryBtnBg = isDark
              ? const Color(0xFF1D4ED8)
              : SapTableStyle.headerNavy(capturedCtx);
          final tabAccent = isDark ? colors.info : colors.primary;

          expect(
            _wcagContrastRatio(colors.textPrimary, colors.surface),
            greaterThanOrEqualTo(4.5),
            reason: 'textPrimary sobre surface (${entry.key})',
          );
          expect(
            _wcagContrastRatio(colors.textSecondary, colors.surfaceSecondary),
            greaterThanOrEqualTo(4.5),
            reason: 'textSecondary sobre surfaceSecondary (${entry.key})',
          );
          expect(
            _wcagContrastRatio(Colors.white, SapTableStyle.headerNavy(capturedCtx)),
            greaterThanOrEqualTo(4.5),
            reason: 'Header navy (${entry.key})',
          );
          expect(
            _wcagContrastRatio(Colors.white, primaryBtnBg),
            greaterThanOrEqualTo(4.5),
            reason: 'Botão primário Salvar/Criar (${entry.key})',
          );
          expect(
            _wcagContrastRatio(tabAccent, colors.surfaceSecondary),
            greaterThanOrEqualTo(4.5),
            reason: 'Aba ativa sobre TabBar (${entry.key})',
          );
        },
      );
    }
  });

  group('Subetapa 2D — Renderizações com Fonte Real (Roboto + MaterialIcons)', () {
    testWidgets('Gerar capturas com fonte real para Claro, Escuro e AXIA', (
      tester,
    ) async {
      await tester.runAsync(() async {
        await loadRealTestFonts();
      });
      tester.view.physicalSize = const Size(1440, 900);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      const outDir = 'docs/design/taskflow-design-2.0/live_audit/frente2/renders';

      for (final entry in <String, ThemeData>{
        'claro': TaskFlowTheme.light(),
        'escuro': TaskFlowTheme.dark(),
        'axia': TaskFlowTheme.axia(),
      }.entries) {
        final key = GlobalKey();
        await tester.pumpWidget(
          MaterialApp(
            debugShowCheckedModeBanner: false,
            theme: _withRealFonts(entry.value),
            home: Builder(
              builder: (context) {
                final colors = context.tfColors;
                final isDark = Theme.of(context).brightness == Brightness.dark;
                final hBorder = ActivityTableStyle.taskRowHorizontalBorder(context);
                return Scaffold(
                  backgroundColor: colors.background,
                  body: Center(
                    child: RepaintBoundary(
                      key: key,
                      child: Container(
                        width: 920,
                        padding: const EdgeInsets.all(20),
                        decoration: BoxDecoration(
                          color: colors.surface,
                          borderRadius: BorderRadius.circular(16),
                          border: Border.all(color: colors.borderDefault),
                        ),
                        child: SingleChildScrollView(
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 20,
                                  vertical: 16,
                                ),
                                decoration: BoxDecoration(
                                  color: SapTableStyle.headerNavy(context),
                                  borderRadius: BorderRadius.circular(12),
                                ),
                                child: Row(
                                  children: [
                                    const Icon(
                                      Icons.task_alt,
                                      color: Colors.white,
                                      size: 22,
                                    ),
                                    const SizedBox(width: 10),
                                    const Expanded(
                                      child: Text(
                                        'Frente 2 — TaskViewDialog / TaskFormDialog / Anexos / Notas SAP',
                                        style: TextStyle(
                                          color: Colors.white,
                                          fontSize: 16,
                                          fontWeight: FontWeight.w600,
                                        ),
                                      ),
                                    ),
                                    Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 10,
                                        vertical: 4,
                                      ),
                                      decoration: BoxDecoration(
                                        color: isDark
                                            ? const Color(0xFF1D4ED8)
                                            : Colors.white.withValues(alpha: 0.18),
                                        borderRadius: BorderRadius.circular(6),
                                      ),
                                      child: Text(
                                        'Tema: ${entry.key.toUpperCase()}',
                                        style: const TextStyle(
                                          color: Colors.white,
                                          fontSize: 12,
                                          fontWeight: FontWeight.w600,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              const SizedBox(height: 14),
                              AnexosSection(
                                taskId: 'task-2d-1',
                                isEditing: false,
                                anexoService: _MockAnexoService(),
                              ),
                              const SizedBox(height: 14),
                              Divider(
                                height: 1,
                                thickness: hBorder.width,
                                color: hBorder.color,
                              ),
                              const SizedBox(height: 14),
                              TaskSapNotesSection(
                                notasSAP: [fixtureNota],
                                task: fixtureTask,
                                analiseService: _MockNotaSapAnaliseService(),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                );
              },
            ),
          ),
        );
        await tester.pumpAndSettle();
        // Expandir nota SAP para evidenciar bloco de análise, materiais e discussão
        await tester.tap(find.text('Nota SAP 100023456'));
        await tester.pumpAndSettle();

        await _saveRepaintBoundaryPng(
          tester,
          key,
          '$outDir/2d_frente2_componentes_${entry.key}.png',
        );
        expect(
          File('$outDir/2d_frente2_componentes_${entry.key}.png').existsSync(),
          isTrue,
        );
      }
    });
  });

  group('Subetapa 2D R2 — TaskFormDialog Completo (Criação, Edição, Abas, Cancelamento e Temas)', () {
    for (final entry in <String, ThemeData>{
      'Claro': TaskFlowTheme.light(),
      'Escuro': TaskFlowTheme.dark(),
      'AXIA': TaskFlowTheme.axia(),
    }.entries) {
      testWidgets(
        'Abre TaskFormDialog em modo Criação, navega entre abas e cancela sem overflow no tema ${entry.key} (1366x768)',
        (tester) async {
          SharedPreferences.setMockInitialValues({});
          tester.view.physicalSize = const Size(1366, 768);
          tester.view.devicePixelRatio = 1.0;
          addTearDown(tester.view.resetPhysicalSize);
          addTearDown(tester.view.resetDevicePixelRatio);

          await tester.pumpWidget(
            MaterialApp(
              theme: entry.value,
              home: Scaffold(
                body: Builder(
                  builder: (ctx) => Center(
                    child: ElevatedButton(
                      onPressed: () {
                        showDialog(
                          context: ctx,
                          builder: (_) => TaskFormDialog(
                            startDate: DateTime(2026, 12, 10),
                            endDate: DateTime(2026, 12, 12),
                          ),
                        );
                      },
                      child: const Text('Abrir Criação'),
                    ),
                  ),
                ),
              ),
            ),
          );

          await tester.tap(find.text('Abrir Criação'));
          await tester.pump();
          await tester.pump(const Duration(milliseconds: 300));

          expect(find.text('Criar Tarefa'), findsOneWidget);
          expect(find.text('Básicas'), findsOneWidget);
          expect(find.text('Respons.'), findsOneWidget);
          expect(find.text('Frota'), findsOneWidget);
          expect(find.text('Datas'), findsOneWidget);
          expect(find.text('Obs.'), findsOneWidget);
          expect(find.text('Anexos'), findsOneWidget);
          expect(find.text('Cancelar'), findsOneWidget);
          expect(find.text('Criar'), findsOneWidget);

          // Navegar por todas as abas no modo Criação
          for (final tab in ['Respons.', 'Frota', 'Datas', 'Obs.', 'Anexos']) {
            await tester.tap(find.text(tab));
            await tester.pump();
            await tester.pump(const Duration(milliseconds: 400));
          }
          expect(find.text('Salve a tarefa primeiro'), findsOneWidget);

          // Cancelar e confirmar fechamento
          await tester.tap(find.text('Cancelar'));
          await tester.pump();
          await tester.pump(const Duration(milliseconds: 400));
          expect(find.text('Criar Tarefa'), findsNothing);
        },
      );

      testWidgets(
        'Abre TaskFormDialog em modo Edição, preserva observações entre abas e valida tema ${entry.key} (1920x1080)',
        (tester) async {
          SharedPreferences.setMockInitialValues({});
          tester.view.physicalSize = const Size(1920, 1080);
          tester.view.devicePixelRatio = 1.0;
          addTearDown(tester.view.resetPhysicalSize);
          addTearDown(tester.view.resetDevicePixelRatio);

          await tester.pumpWidget(
            MaterialApp(
              theme: entry.value,
              home: Scaffold(
                body: TaskFormDialog(
                  task: fixtureTask,
                  startDate: fixtureTask.dataInicio,
                  endDate: fixtureTask.dataFim,
                ),
              ),
            ),
          );
          await tester.pump(const Duration(milliseconds: 300));

          expect(find.text('Editar Tarefa'), findsOneWidget);
          expect(find.text('Salvar'), findsOneWidget);

          await tester.tap(find.text('Obs.'));
          await tester.pump();
          await tester.pump(const Duration(milliseconds: 400));
          final obsField = find.byType(TextFormField).first;
          await tester.enterText(obsField, 'Observação preservada entre abas');
          await tester.pump();

          await tester.tap(find.text('Datas'));
          await tester.pump();
          await tester.pump(const Duration(milliseconds: 400));
          expect(find.text('Períodos de Execução'), findsOneWidget);

          await tester.tap(find.text('Obs.'));
          await tester.pump();
          await tester.pump(const Duration(milliseconds: 400));
          expect(find.text('Observação preservada entre abas'), findsOneWidget);
        },
      );
    }
  });
}

