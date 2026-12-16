import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:task2026/design_system/foundations/tf_colors.dart';
import 'package:task2026/design_system/theme/taskflow_theme.dart';
import 'package:task2026/models/at.dart';
import 'package:task2026/models/ordem.dart';
import 'package:task2026/models/si.dart';
import 'package:task2026/models/task.dart';
import 'package:task2026/services/theme_service.dart';
import 'package:task2026/widgets/activity_gantt_view.dart';
import 'package:task2026/widgets/sap_tolerancia_icon.dart';
import 'package:task2026/widgets/task_table.dart';

Task _buildTask({
  required String id,
  required String title,
  String si = '',
  String frota = '-N/A-',
}) {
  return Task(
    id: id,
    status: 'PROG',
    regional: 'REGIONAL NORDESTE',
    divisao: 'NEPTRFMT',
    segmento: 'SUBESTAÇÕES',
    locais: const ['SE ALFA 230KV'],
    tipo: 'Manutenção Preventiva',
    tarefa: title,
    ordem: 'ORD-R46',
    si: si,
    frota: frota,
    equipes: const ['EQUIPE SE-01'],
    executores: const ['JOÃO SILVA'],
    coordenador: 'ENG. LEONARDO',
    dataInicio: DateTime(2026, 5, 10),
    dataFim: DateTime(2026, 5, 18),
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() async {
    SharedPreferences.setMockInitialValues({});
    try {
      await Supabase.initialize(
        url: 'http://127.0.0.1:9',
        anonKey: 'submodais-sap-r46-fixture',
        authOptions: const FlutterAuthClientOptions(
          autoRefreshToken: false,
          detectSessionInUri: false,
          localStorage: EmptyLocalStorage(),
        ),
      );
    } catch (_) {}
  });

  group('R46 — Submodais SAP/Frota em ActivityGanttView e TaskTable', () {
    testWidgets(
      'ForaToleranciaBadge não sofre overflow horizontal em viewport 320px @ 2.0x',
      (tester) async {
        tester.view.physicalSize = const Size(320, 480);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.reset);

        await tester.pumpWidget(
          MaterialApp(
            theme: TaskFlowTheme.dark(),
            builder: (ctx, child) => MediaQuery(
              data: MediaQuery.of(ctx).copyWith(
                textScaler: const TextScaler.linear(2.0),
              ),
              child: child!,
            ),
            home: Scaffold(
              body: Padding(
                padding: const EdgeInsets.all(16),
                child: Row(
                  children: [
                    Flexible(
                      child: ForaToleranciaBadge(
                        tolerancia: DateTime(2026, 5, 10),
                        fimTarefa: DateTime(2026, 5, 22),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(tester.takeException(), isNull);
        expect(find.byType(ForaToleranciaBadge), findsOneWidget);
      },
    );

    testWidgets(
      'ActivityGanttView exibe Tentar novamente ao falhar ATs e Nenhuma SI vinculada quando lista vazia',
      (tester) async {
        SharedPreferences.setMockInitialValues({
          'app_theme': AppTheme.light.index,
        });
        await ThemeService.loadTheme();
        tester.view.physicalSize = const Size(2400, 900);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.reset);

        var falharAT = true;
        var chamadasAT = 0;

        await tester.pumpWidget(
          MaterialApp(
            theme: TaskFlowTheme.light(),
            home: Scaffold(
              body: ActivityGanttView(
                tasks: [
                  _buildTask(
                    id: 'task-r46-gantt',
                    title: 'Inspeção R46 Gantt',
                    si: 'SI-TEXTO-R46',
                  ),
                ],
                startDate: DateTime(2026, 5, 1),
                endDate: DateTime(2026, 5, 31),
                atsByTaskLoader: (_) async {
                  chamadasAT++;
                  if (falharAT) {
                    throw Exception('Erro de rede simulado AT');
                  }
                  return [
                    AT(
                      id: 'at-r46-1',
                      autorzTrab: 'AT-R46-900',
                      statusSistema: 'LIB',
                    ),
                  ];
                },
                sisByTaskLoader: (_) async => const <SI>[],
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        // Toque no ícone de AT (Icons.assignment) -> erro amigável com Tentar novamente
        await tester.tap(find.byIcon(Icons.assignment).first);
        await tester.pumpAndSettle();

        expect(
          find.text(
            'Não foi possível carregar as ATs vinculadas. Tente novamente.',
          ),
          findsOneWidget,
        );
        expect(find.text('Tentar novamente'), findsOneWidget);

        // Retry após recuperação abre diálogo de ATs
        falharAT = false;
        await tester.tap(find.text('Tentar novamente'));
        await tester.pumpAndSettle();

        expect(chamadasAT, 2);
        expect(find.text('ATs Vinculadas'), findsOneWidget);
        expect(find.text('AT: AT-R46-900'), findsOneWidget);

        await tester.tap(find.byTooltip('Fechar').first);
        await tester.pumpAndSettle();

        // Toque no ícone de SI (Icons.description) com lista vazia exibe Nenhuma SI vinculada (sem fallback texto SI)
        final siIcon = find.byIcon(Icons.description).last;
        await tester.ensureVisible(siIcon);
        await tester.pumpAndSettle();
        await tester.tap(siIcon);
        await tester.pumpAndSettle();

        expect(find.text('SI informada na tarefa'), findsNothing);
        expect(find.text('SI-TEXTO-R46'), findsNothing);
        expect(find.text('Nenhuma SI vinculada'), findsOneWidget);
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'TaskTable no Dark Mode renderiza modais Ordens e SIs com TFDS legível e retry em SIs',
      (tester) async {
        SharedPreferences.setMockInitialValues({
          'app_theme': AppTheme.dark.index,
        });
        await ThemeService.loadTheme();
        tester.view.physicalSize = const Size(2400, 900);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.reset);

        final vController = ScrollController();
        final hController = ScrollController();
        addTearDown(vController.dispose);
        addTearDown(hController.dispose);

        var falharSI = true;

        await tester.pumpWidget(
          MaterialApp(
            theme: TaskFlowTheme.dark(),
            home: Scaffold(
              body: TaskTable(
                tasks: [
                  _buildTask(
                    id: 'task-r46-table',
                    title: 'Atividade R46 Tabela',
                    si: 'SI-TEXTO-RESERVA',
                  ),
                ],
                scrollController: vController,
                horizontalController: hController,
                ordensCountLoader: (_) async => {'task-r46-table': 1},
                sisCountLoader: (_) async => {'task-r46-table': 1},
                ordensByTaskLoader: (_) async => [
                  Ordem(
                    id: 'ord-r46-1',
                    ordem: '4300998877',
                    tipo: 'PREV',
                    statusSistema: 'LIB',
                    statusUsuario: 'PRAP',
                    sala: 'SALA-SUB-01-EXTENSA',
                    local: 'H-L-SUBESTACAO-TERESINA-NORTE',
                    textoBreve: 'Manutenção preventiva no barramento',
                    tolerancia: DateTime(2026, 5, 12),
                  ),
                ],
                sisByTaskLoader: (_) async {
                  if (falharSI) {
                    throw Exception('Erro interno SI secret_token');
                  }
                  return [
                    SI(
                      id: 'si-r46-1',
                      solicitacao: 'SI-2026-7777',
                      tipo: 'T5',
                      statusSistema: 'LIB',
                    ),
                  ];
                },
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        // Abre Ordens Vinculadas (Dark Mode) -> sem erro Material/ExpansionTile, expande card
        await tester.tap(find.byIcon(Icons.list_alt).first);
        await tester.pumpAndSettle();

        expect(find.text('Ordens Vinculadas'), findsOneWidget);
        expect(find.text('Ordem: 4300998877'), findsOneWidget);
        final ordemTitle = tester.widget<Text>(find.text('Ordem: 4300998877'));
        expect(ordemTitle.style?.color, TFSemanticColors.dark().textPrimary);

        await tester.tap(find.text('Ordem: 4300998877'));
        await tester.pumpAndSettle();
        expect(find.text('Texto Breve'), findsOneWidget);
        expect(tester.takeException(), isNull);

        await tester.tap(find.byTooltip('Fechar'));
        await tester.pumpAndSettle();

        // Abre SI -> falha sem expor secret_token e oferece Tentar novamente
        hController.jumpTo(hController.position.maxScrollExtent);
        await tester.pumpAndSettle();
        await tester.tap(find.byIcon(Icons.description).hitTestable().last);
        await tester.pumpAndSettle();

        expect(
          find.text(
            'Não foi possível carregar as SIs vinculadas. Tente novamente.',
          ),
          findsOneWidget,
        );
        expect(find.textContaining('secret_token'), findsNothing);
        expect(find.text('Tentar novamente'), findsOneWidget);

        falharSI = false;
        await tester.tap(find.text('Tentar novamente'));
        await tester.pumpAndSettle();

        expect(find.text('SIs Vinculadas'), findsOneWidget);
        expect(find.text('SI: SI-2026-7777'), findsOneWidget);
        expect(tester.takeException(), isNull);
      },
    );
  });
}
