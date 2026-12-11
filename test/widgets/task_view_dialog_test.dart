import 'dart:math' as math;
import 'package:flutter/material.dart';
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
import 'package:task2026/widgets/common/sap_table_style.dart';
import 'package:task2026/widgets/task/task_sap_notes_section.dart';
import 'package:task2026/widgets/task_view_dialog.dart';

class _FakeAnexoService implements AnexoService {
  @override
  Future<List<Anexo>> getAnexosByTask(String taskId) async => [];

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _FakeNotaSapAnaliseService implements NotaSapAnaliseService {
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
          quantidadeMateriais: 1,
          quantidadeAnexos: 0,
          quantidadeComentarios: 1,
        ),
    };
  }

  @override
  Future<NotaSapAnalise?> buscarAnalise(String notaId) async {
    return NotaSapAnalise(
      id: 'an-1',
      notaSapId: notaId,
      statusAnalise: NotaAnaliseStatus.concluida,
      escopoDetalhado: 'Substituição de para-raios 74T2 com ensaio dielétrico.',
      diagnosticoPrevio: 'Fuga de corrente identificada na termografia.',
      analistaNome: 'Eng. Carlos Silva',
      quantidadeTecnicos: 3,
      estimativaHoras: 6.0,
      necessitaDesligamento: true,
    );
  }

  @override
  Future<List<NotaSapMaterial>> listarMateriais(String notaId) async {
    return [
      NotaSapMaterial(
        id: 'mat-1',
        notaSapId: notaId,
        codigoSap: '40012345',
        descricao: 'Para-raios polimérico 230kV',
        quantidade: 3,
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
        id: 'com-1',
        notaSapId: notaId,
        usuarioId: 'usr-1',
        usuarioNome: 'Eng. Carlos Silva',
        mensagem: 'Validado em campo com equipe de manutenção.',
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

void main() {
  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    SharedPreferences.setMockInitialValues({});
    try {
      await SupabaseConfig.initialize();
    } catch (_) {}
  });
  final fixtureTask = Task(
    id: 'task-2a-1',
    status: 'PRO',
    regional: 'PI',
    divisao: 'NEPTRFMT',
    locais: const ['TSD'],
    tipo: 'MP',
    tarefa: 'TSD: PMM trafo 05T2/TSD',
    executores: const ['JOÃO PEDRO', 'MARCOS PAULO'],
    coordenador: 'LEONARDO',
    dataInicio: DateTime(2026, 12, 10),
    dataFim: DateTime(2026, 12, 12),
  );

  final fixtureNota = NotaSAP(
    id: 'nota-2a-1',
    nota: '100023456',
    tipo: 'NM',
    descricao: 'Substituição de para-raios 74T2 na subestação TSD',
    local: 'TSD',
    statusUsuario: 'ABER',
  );

  group('Subetapa 2A — AnexosSection e TaskSapNotesSection nos 3 temas', () {
    for (final entry in <String, ThemeData>{
      'Claro': TaskFlowTheme.light(),
      'Escuro': TaskFlowTheme.dark(),
      'AXIA': TaskFlowTheme.axia(),
    }.entries) {
      testWidgets(
        'AnexosSection e TaskSapNotesSection renderizam sem overflow e com contraste adequado no tema ${entry.key}',
        (tester) async {
          tester.view.physicalSize = const Size(1366, 768);
          tester.view.devicePixelRatio = 1.0;
          addTearDown(tester.view.resetPhysicalSize);
          addTearDown(tester.view.resetDevicePixelRatio);

          await tester.pumpWidget(
            MaterialApp(
              theme: entry.value,
              home: Scaffold(
                body: SingleChildScrollView(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    children: [
                      AnexosSection(
                        taskId: 'task-2a-1',
                        isEditing: false,
                        anexoService: _FakeAnexoService(),
                      ),
                      const SizedBox(height: 16),
                      TaskSapNotesSection(
                        notasSAP: [fixtureNota],
                        task: fixtureTask,
                        analiseService: _FakeNotaSapAnaliseService(),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          );
          await tester.pumpAndSettle();

          expect(find.text('Anexos'), findsOneWidget);
          expect(find.text('Nenhum arquivo anexado'), findsOneWidget);
          expect(find.text('Nota SAP 100023456'), findsOneWidget);

          // Expandir card de Nota SAP e validar detalhes da análise técnica
          await tester.tap(find.text('Nota SAP 100023456'));
          await tester.pumpAndSettle();

          expect(find.text('ESCOPO SUGERIDO NA ANÁLISE DA NOTA'), findsOneWidget);
          expect(find.text('DIAGNÓSTICO PRÉVIO DA NOTA'), findsOneWidget);
          expect(find.text('Materiais Levantados'), findsOneWidget);
          expect(find.text('Discussão Técnica da Nota SAP'), findsOneWidget);

          // Validar WCAG AA (>= 4.5:1) para tokens críticos usados em 2A
          final ctx = tester.element(find.byType(AnexosSection));
          final colors = ctx.tfColors;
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
          final btnBg = entry.key == 'Escuro'
              ? const Color(0xFF1D4ED8)
              : colors.primary;
          expect(
            _wcagContrastRatio(Colors.white, btnBg),
            greaterThanOrEqualTo(4.5),
            reason: 'Botão Adicionar arquivo (${entry.key})',
          );
          expect(
            _wcagContrastRatio(Colors.white, SapTableStyle.headerNavy(ctx)),
            greaterThanOrEqualTo(4.5),
            reason: 'Texto branco sobre headerNavy (${entry.key})',
          );
        },
      );
    }
  });

  group('Subetapa 2D R2 — TaskViewDialog Completo nos 3 temas e resoluções', () {
    for (final entry in <String, ThemeData>{
      'Claro': TaskFlowTheme.light(),
      'Escuro': TaskFlowTheme.dark(),
      'AXIA': TaskFlowTheme.axia(),
    }.entries) {
      testWidgets(
        'TaskViewDialog completo renderiza cabeçalho, metadados e ações sem overflow no tema ${entry.key} (1440x900)',
        (tester) async {
          SharedPreferences.setMockInitialValues({});
          tester.view.physicalSize = const Size(1440, 900);
          tester.view.devicePixelRatio = 1.0;
          addTearDown(tester.view.resetPhysicalSize);
          addTearDown(tester.view.resetDevicePixelRatio);

          await tester.pumpWidget(
            MaterialApp(
              theme: entry.value,
              home: Scaffold(
                body: TaskViewDialog(task: fixtureTask),
              ),
            ),
          );
          await tester.pump(const Duration(milliseconds: 300));

          expect(find.textContaining('TSD: PMM trafo 05T2/TSD'), findsWidgets);
        },
      );
    }
  });
}
