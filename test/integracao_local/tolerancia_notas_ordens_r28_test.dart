import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:task2026/design_system/taskflow_design_system.dart';
import 'package:task2026/models/nota_sap.dart';
import 'package:task2026/models/ordem.dart';
import 'package:task2026/models/task.dart';
import 'package:task2026/widgets/notas_sap_view.dart';
import 'package:task2026/widgets/ordem_view.dart';
import 'package:task2026/widgets/sap_tolerancia_icon.dart';

import 'captura_r3.dart';

Widget _wrapApp({
  required Widget child,
  ThemeData? theme,
  double textScale = 1.0,
}) {
  final base = theme ?? TaskFlowTheme.light();
  return MaterialApp(
    debugShowCheckedModeBanner: false,
    theme: base.copyWith(textTheme: base.textTheme.apply(fontFamily: 'Roboto')),
    builder: (context, innerChild) => MediaQuery(
      data: MediaQuery.of(context).copyWith(
        textScaler: TextScaler.linear(textScale),
      ),
      child: innerChild!,
    ),
    home: Scaffold(body: child),
  );
}

Task _taskDummy(DateTime fim) => Task(
      id: 't-rule',
      status: 'PROG',
      regional: 'REGIONAL',
      divisao: 'DIV',
      segmento: 'SUBESTAÇÕES',
      locais: const ['SE ALFA'],
      tipo: 'MP',
      tarefa: 'Inspeção SE',
      equipes: const [],
      executores: const [],
      coordenador: 'COORD',
      dataInicio: DateTime(fim.year, fim.month, fim.day - 1),
      dataFim: fim,
    );

NotaSAP _nota({
  required String id,
  required String numero,
  required DateTime vencimento,
  String statusSistema = 'MSPR',
}) =>
    NotaSAP(
      id: id,
      nota: numero,
      tipo: 'NM',
      descricao: 'MT Revisão disjuntor $numero',
      local: 'SE ALFA',
      localInstalacao: 'H-S-ALFA-DJ01',
      statusSistema: statusSistema,
      dataVencimento: vencimento,
      diasRestantes: vencimento.difference(DateTime(2026, 12, 10)).inDays,
    );

Ordem _ordem({
  required String id,
  required String numero,
  required DateTime tolerancia,
  String statusSistema = 'LIB',
}) =>
    Ordem(
      id: id,
      ordem: numero,
      tipo: 'PREV',
      textoBreve: 'PREV_SE_ALFA_$numero',
      local: 'SE ALFA',
      localInstalacao: 'H-S-ALFA-TR01',
      statusSistema: statusSistema,
      tolerancia: tolerancia,
      inicioBase: DateTime(2026, 12, 10),
      fimBase: tolerancia,
    );

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() async {
    SharedPreferences.setMockInitialValues({});
    try {
      await Supabase.initialize(
        url: 'http://127.0.0.1:9',
        anonKey: 'r28-tolerancia-fixture',
        authOptions: const FlutterAuthClientOptions(
          autoRefreshToken: false,
          detectSessionInUri: false,
          localStorage: EmptyLocalStorage(),
        ),
      );
    } catch (_) {}
  });

  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  group('SapToleranciaRegras', () {
    test('avalia datas civilmente e ignora itens encerrados', () {
      final nAberta = _nota(
        id: 'n1',
        numero: '1001',
        vencimento: DateTime(2026, 12, 15, 10, 0),
        statusSistema: 'MSPR',
      );
      final nEncerrada = _nota(
        id: 'n2',
        numero: '1002',
        vencimento: DateTime(2026, 12, 15),
        statusSistema: 'MSEN',
      );

      // Mesmo dia com horário posterior NÃO é após tolerância (comparação por dia)
      expect(
        SapToleranciaRegras.notaForaTolerancia(
          _taskDummy(DateTime(2026, 12, 15, 22, 0)),
          nAberta,
        ),
        isFalse,
      );
      // Dia seguinte é fora da tolerância
      expect(
        SapToleranciaRegras.notaForaTolerancia(
          _taskDummy(DateTime(2026, 12, 16, 8, 0)),
          nAberta,
        ),
        isTrue,
      );
      // Nota encerrada nunca sinaliza
      expect(
        SapToleranciaRegras.notaForaTolerancia(
          _taskDummy(DateTime(2026, 12, 20)),
          nEncerrada,
        ),
        isFalse,
      );

      final oAberta = _ordem(
        id: 'o1',
        numero: '4001',
        tolerancia: DateTime(2026, 12, 15),
        statusSistema: 'LIB',
      );
      final oEncerrada = _ordem(
        id: 'o2',
        numero: '4002',
        tolerancia: DateTime(2026, 12, 15),
        statusSistema: 'ENCE',
      );

      expect(
        SapToleranciaRegras.ordemComFimForaTolerancia(
          oAberta,
          DateTime(2026, 12, 18),
        ),
        isTrue,
      );
      expect(
        SapToleranciaRegras.ordemComFimForaTolerancia(
          oEncerrada,
          DateTime(2026, 12, 18),
        ),
        isFalse,
      );

      // Múltiplas vinculações retornam a maior data_fim que ultrapassa a tolerância
      final maior = SapToleranciaRegras.maiorFimAposTolerancia(
        [
          {
            'tarefa': {'id': 't1', 'data_fim': '2026-12-14T18:00:00'},
          },
          {
            'tarefa': {'id': 't2', 'data_fim': '2026-12-19T18:00:00'},
          },
          {
            'tarefa': {'id': 't3', 'data_fim': DateTime(2026, 12, 17)},
          },
        ],
        DateTime(2026, 12, 15),
        statusSistema: 'LIB',
      );
      expect(maior, DateTime(2026, 12, 19, 18));
    });
  });

  group('NotasSAPView — indicador de tolerância', () {
    final notas = [
      _nota(
        id: 'nota-atrasada',
        numero: '20001',
        vencimento: DateTime(2026, 12, 14),
        statusSistema: 'MSPR',
      ),
      _nota(
        id: 'nota-no-prazo',
        numero: '20002',
        vencimento: DateTime(2026, 12, 20),
        statusSistema: 'MSPR',
      ),
      _nota(
        id: 'nota-encerrada',
        numero: '20003',
        vencimento: DateTime(2026, 12, 14),
        statusSistema: 'MSEN',
      ),
    ];

    final programadas = {
      'nota-atrasada': [
        {
          'vinculado_em': DateTime(2026, 12, 10, 9, 0),
          'tarefa': {
            'id': 't-nota-1',
            'tarefa': 'Substituir chave seccionadora 230kV',
            'status': 'PROG',
            'data_inicio': '2026-12-15T08:00:00',
            'data_fim': '2026-12-18T17:00:00',
            'local': 'SE ALFA',
          },
        },
      ],
      'nota-no-prazo': [
        {
          'vinculado_em': DateTime(2026, 12, 10, 9, 0),
          'tarefa': {
            'id': 't-nota-2',
            'tarefa': 'Inspeção termográfica periódica',
            'status': 'PROG',
            'data_inicio': '2026-12-15T08:00:00',
            'data_fim': '2026-12-18T17:00:00',
            'local': 'SE ALFA',
          },
        },
      ],
      'nota-encerrada': [
        {
          'vinculado_em': DateTime(2026, 12, 10, 9, 0),
          'tarefa': {
            'id': 't-nota-3',
            'tarefa': 'Nota já encerrada no SAP',
            'status': 'CONC',
            'data_inicio': '2026-12-15T08:00:00',
            'data_fim': '2026-12-18T17:00:00',
            'local': 'SE ALFA',
          },
        },
      ],
    };

    testWidgets(
      'tabela sinaliza apenas nota aberta com tarefa após vencimento (Claro 1440x900)',
      (tester) async {
        tester.view.physicalSize = const Size(1440, 900);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });

        await prepararCapturaR3(tester, mesmoSemCaptura: true);
        await tester.pumpWidget(
          _wrapApp(
            child: NotasSAPView(
              modoVisualizacao: 'tabela',
              notasIniciais: notas,
              notasProgramadasIniciais: programadas,
              clock: () => DateTime(2026, 12, 10),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(
          find.byKey(const ValueKey('nota_tabela_tolerancia_alerta_nota-atrasada')),
          findsOneWidget,
        );
        expect(
          find.byKey(const ValueKey('nota_tabela_tolerancia_alerta_nota-no-prazo')),
          findsNothing,
        );

        // Alterar filtro de Abertas/Concluídas/Todas para Todas e garantir que a nota encerrada também não sinaliza
        await tester.tap(find.text('Todas').first);
        await tester.pumpAndSettle();
        expect(find.text('20003'), findsOneWidget);
        expect(
          find.byKey(const ValueKey('nota_tabela_tolerancia_alerta_nota-encerrada')),
          findsNothing,
        );
        expect(tester.takeException(), isNull);

        await capturarR3(
          tester,
          'notas-tolerancia-tabela',
          pasta: 'r28',
        );
      },
    );

    testWidgets(
      'cards no modo Escuro 390x844 (escala 1.6x) exibem círculo e badge Após tolerância sem overflow',
      (tester) async {
        tester.view.physicalSize = const Size(390, 844);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });

        await prepararCapturaR3(tester, mesmoSemCaptura: true);
        await tester.pumpWidget(
          _wrapApp(
            theme: TaskFlowTheme.dark(),
            textScale: 1.6,
            child: NotasSAPView(
              modoVisualizacao: 'cards',
              notasIniciais: notas,
              notasProgramadasIniciais: programadas,
              clock: () => DateTime(2026, 12, 10),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(
          find.byKey(const ValueKey('nota_card_tolerancia_alerta_nota-atrasada')),
          findsOneWidget,
        );
        expect(
          find.byKey(const ValueKey('nota_card_tolerancia_alerta_nota-no-prazo')),
          findsNothing,
        );
        expect(
          find.byType(ForaToleranciaBadge),
          findsOneWidget,
        );
        expect(tester.takeException(), isNull);

        await capturarR3(
          tester,
          'notas-tolerancia-cards-escuro',
          pasta: 'r28',
        );
      },
    );
  });

  group('OrdemView — indicador de tolerância', () {
    final ordens = [
      _ordem(
        id: 'ord-atrasada',
        numero: '410001',
        tolerancia: DateTime(2026, 12, 14),
        statusSistema: 'LIB',
      ),
      _ordem(
        id: 'ord-no-prazo',
        numero: '410002',
        tolerancia: DateTime(2026, 12, 22),
        statusSistema: 'LIB',
      ),
      _ordem(
        id: 'ord-encerrada',
        numero: '410003',
        tolerancia: DateTime(2026, 12, 14),
        statusSistema: 'ENCE',
      ),
    ];

    final programadas = {
      'ord-atrasada': [
        {
          'vinculado_em': DateTime(2026, 12, 10, 9, 0),
          'tarefa': {
            'id': 't-ord-1',
            'tarefa': 'Manutenção preventiva transformador 04T3',
            'status': 'PROG',
            'data_inicio': '2026-12-15T08:00:00',
            'data_fim': '2026-12-19T17:00:00',
          },
        },
      ],
      'ord-no-prazo': [
        {
          'vinculado_em': DateTime(2026, 12, 10, 9, 0),
          'tarefa': {
            'id': 't-ord-2',
            'tarefa': 'Ensaio de relé de proteção',
            'status': 'PROG',
            'data_inicio': '2026-12-15T08:00:00',
            'data_fim': '2026-12-19T17:00:00',
          },
        },
      ],
      'ord-encerrada': [
        {
          'vinculado_em': DateTime(2026, 12, 10, 9, 0),
          'tarefa': {
            'id': 't-ord-3',
            'tarefa': 'Ordem encerrada SAP',
            'status': 'CONC',
            'data_inicio': '2026-12-15T08:00:00',
            'data_fim': '2026-12-19T17:00:00',
          },
        },
      ],
    };

    testWidgets(
      'tabela sinaliza apenas ordem aberta com tarefa após tolerância (Claro 1440x900)',
      (tester) async {
        tester.view.physicalSize = const Size(1440, 900);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });

        await prepararCapturaR3(tester, mesmoSemCaptura: true);
        await tester.pumpWidget(
          _wrapApp(
            child: OrdemView(
              modoVisualizacao: 'tabela',
              ordensIniciais: ordens,
              ordensProgramadasIniciais: programadas,
              clock: () => DateTime(2026, 12, 10),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(
          find.byKey(const ValueKey('ordem_tabela_tolerancia_alerta_ord-atrasada')),
          findsOneWidget,
        );
        expect(
          find.byKey(const ValueKey('ordem_tabela_tolerancia_alerta_ord-no-prazo')),
          findsNothing,
        );

        await tester.tap(find.text('Todas').first);
        await tester.pumpAndSettle();
        expect(find.text('410003'), findsOneWidget);
        expect(
          find.byKey(const ValueKey('ordem_tabela_tolerancia_alerta_ord-encerrada')),
          findsNothing,
        );
        expect(tester.takeException(), isNull);

        await capturarR3(
          tester,
          'ordens-tolerancia-tabela',
          pasta: 'r28',
        );
      },
    );

    testWidgets(
      'cards no modo Escuro 390x844 (escala 1.6x) exibem círculo e badge Após tolerância sem overflow',
      (tester) async {
        tester.view.physicalSize = const Size(390, 844);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });

        await prepararCapturaR3(tester, mesmoSemCaptura: true);
        await tester.pumpWidget(
          _wrapApp(
            theme: TaskFlowTheme.dark(),
            textScale: 1.6,
            child: OrdemView(
              modoVisualizacao: 'cards',
              ordensIniciais: ordens,
              ordensProgramadasIniciais: programadas,
              clock: () => DateTime(2026, 12, 10),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(
          find.byKey(const ValueKey('ordem_card_tolerancia_alerta_ord-atrasada')),
          findsOneWidget,
        );
        expect(
          find.byKey(const ValueKey('ordem_card_tolerancia_alerta_ord-no-prazo')),
          findsNothing,
        );
        expect(
          find.byType(ForaToleranciaBadge),
          findsOneWidget,
        );
        expect(tester.takeException(), isNull);

        await capturarR3(
          tester,
          'ordens-tolerancia-cards-escuro',
          pasta: 'r28',
        );
      },
    );
  });
}
