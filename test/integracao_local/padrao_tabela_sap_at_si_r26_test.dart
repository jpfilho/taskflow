import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:task2026/design_system/taskflow_design_system.dart';
import 'package:task2026/models/at.dart';
import 'package:task2026/models/nota_sap.dart';
import 'package:task2026/models/ordem.dart';
import 'package:task2026/models/si.dart';
import 'package:task2026/models/status.dart';
import 'package:task2026/services/at_service.dart';
import 'package:task2026/services/si_service.dart';
import 'package:task2026/services/status_service.dart';
import 'package:task2026/widgets/at_view.dart';
import 'package:task2026/widgets/notas_sap_view.dart';
import 'package:task2026/widgets/ordem_view.dart';
import 'package:task2026/widgets/si_view.dart';

class _FakeATService implements ATService {
  final List<AT> ats;

  _FakeATService(this.ats);

  @override
  Future<Map<String, List<String>>> getValoresFiltros() async => {
        'status': const ['LIBE'],
        'local': const ['SE ALFA'],
        'statusUsuario': const ['CRSI'],
      };

  @override
  Future<List<AT>> getAllATs({
    List<String>? filtroStatus,
    List<String>? filtroLocal,
    List<String>? filtroStatusUsuario,
    DateTime? dataInicio,
    DateTime? dataFim,
    int? limit,
    int? offset,
  }) async =>
      ats;

  @override
  Future<({List<AT> itens, int total})> getPaginaATs({
    List<String>? filtroStatus,
    List<String>? filtroLocal,
    List<String>? filtroStatusUsuario,
    DateTime? dataInicio,
    DateTime? dataFim,
    required int limit,
    required int offset,
  }) async =>
      (itens: ats, total: ats.length);

  @override
  Future<int> contarATs({
    List<String>? filtroStatus,
    List<String>? filtroLocal,
    List<String>? filtroStatusUsuario,
    DateTime? dataInicio,
    DateTime? dataFim,
  }) async =>
      ats.length;

  @override
  Future<List<Map<String, dynamic>>> getATsProgramadas() async => const [];

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _FakeSIService implements SIService {
  final List<SI> sis;

  _FakeSIService(this.sis);

  @override
  Future<Map<String, List<String>>> getValoresFiltros() async => {
        'status': const ['CAPC'],
        'local': const ['SE ALFA'],
        'statusUsuario': const ['APRV'],
      };

  @override
  Future<List<SI>> getAllSIs({
    List<String>? filtroStatus,
    List<String>? filtroLocal,
    List<String>? filtroStatusUsuario,
    DateTime? dataInicio,
    DateTime? dataFim,
    int? limit,
    int? offset,
    String? orderBy,
    bool ascending = false,
  }) async =>
      sis;

  @override
  Future<int> contarSIs({
    List<String>? filtroStatus,
    List<String>? filtroLocal,
    List<String>? filtroStatusUsuario,
    DateTime? dataInicio,
    DateTime? dataFim,
  }) async =>
      sis.length;

  @override
  Future<List<Map<String, dynamic>>> getSIsProgramadas() async => const [];

  @override
  Future<List<SI>> getAllSIsSemPaginacao() async => sis;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _FakeStatusService implements StatusService {
  final StreamController<String> _controller =
      StreamController<String>.broadcast();

  @override
  Stream<String> get statusChangeStream => _controller.stream;

  @override
  Future<List<Status>> getAllStatus() async => const [];

  @override
  void dispose() {
    _controller.close();
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

Widget _wrapScreen(Widget child) {
  final base = TaskFlowTheme.light();
  return MaterialApp(
    debugShowCheckedModeBanner: false,
    theme: base.copyWith(textTheme: base.textTheme.apply(fontFamily: 'Roboto')),
    home: Scaffold(body: child),
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() async {
    SharedPreferences.setMockInitialValues({});
    try {
      await Supabase.initialize(
        url: 'http://127.0.0.1:9',
        anonKey: 'padrao-tabela-r26-fixture',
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

  testWidgets(
    'NotasSAPView abre em Tabela no desktop e no mobile e permite alternar para Cards',
    (tester) async {
      final notas = [
        NotaSAP(
          id: 'nota-r26-1',
          nota: '90001234',
          tipo: 'NM',
          descricao: 'Inspeção de transformador',
          local: 'SE ALFA',
          statusSistema: 'MSPN',
          diasRestantes: 15,
        ),
      ];

      // Desktop 1440x900
      tester.view.physicalSize = const Size(1440, 900);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      await tester.pumpWidget(
        _wrapScreen(
          NotasSAPView(
            notasIniciais: notas,
            modoVisualizacao: null,
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byType(DataTable), findsOneWidget);
      expect(find.byKey(const ValueKey('notas_sap_cards_list')), findsNothing);

      // Mobile 390x844
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1.0;

      await tester.pumpWidget(
        _wrapScreen(
          NotasSAPView(
            key: const ValueKey('notas_mobile_r26'),
            notasIniciais: notas,
            modoVisualizacao: null,
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byType(DataTable), findsOneWidget);
      expect(find.byKey(const ValueKey('notas_sap_cards_list')), findsNothing);

      // Alterna manualmente para Cards no mobile pelo dropdown
      final dropdown = find.byType(DropdownButton<String>).hitTestable().first;
      await tester.tap(dropdown);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Cards').last);
      await tester.pumpAndSettle();

      expect(find.byKey(const ValueKey('notas_sap_cards_list')), findsOneWidget);
      expect(find.byType(DataTable), findsNothing);
    },
  );

  testWidgets(
    'OrdemView abre em Tabela por padrão no desktop e no mobile',
    (tester) async {
      final ordens = [
        Ordem(
          id: 'ordem-r26-1',
          ordem: '40001234',
          tipo: 'PREV',
          textoBreve: 'Manutenção preventiva trafo',
          local: 'SE ALFA',
          statusSistema: 'ABER',
        ),
      ];

      tester.view.physicalSize = const Size(1440, 900);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      await tester.pumpWidget(
        _wrapScreen(
          OrdemView(
            ordensIniciais: ordens,
            modoVisualizacao: null,
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byType(DataTable), findsOneWidget);

      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1.0;

      await tester.pumpWidget(
        _wrapScreen(
          OrdemView(
            key: const ValueKey('ordens_mobile_r26'),
            ordensIniciais: ordens,
            modoVisualizacao: null,
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byType(DataTable), findsOneWidget);
    },
  );

  testWidgets(
    'ATView abre em Tabela por padrão no desktop e no mobile',
    (tester) async {
      final statusService = _FakeStatusService();
      addTearDown(statusService.dispose);
      final atService = _FakeATService([
        AT(
          id: 'at-r26-1',
          autorzTrab: 'AT-2026-001',
          local: 'SE ALFA',
          textoBreve: 'Intervenção preventiva linha',
          statusSistema: 'LIBE',
          statusUsuario: 'CRSI',
        ),
      ]);

      tester.view.physicalSize = const Size(1440, 900);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      await tester.pumpWidget(
        _wrapScreen(
          ATView(
            atService: atService,
            statusService: statusService,
            initialViewMode: null,
            useFilterCache: false,
            initialCanEditTasks: false,
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byType(DataTable), findsOneWidget);

      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1.0;

      await tester.pumpWidget(
        _wrapScreen(
          ATView(
            key: const ValueKey('at_mobile_r26'),
            atService: atService,
            statusService: statusService,
            initialViewMode: null,
            useFilterCache: false,
            initialCanEditTasks: false,
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byType(DataTable), findsOneWidget);
    },
  );

  testWidgets(
    'SIView abre em Tabela por padrão no desktop e no mobile',
    (tester) async {
      final statusService = _FakeStatusService();
      addTearDown(statusService.dispose);
      final siService = _FakeSIService([
        SI(
          id: 'si-r26-1',
          solicitacao: 'SI-2026-001',
          local: 'SE ALFA',
          textoBreve: 'Desligamento programado 230kV',
          statusSistema: 'CAPC',
          statusUsuario: 'APRV',
        ),
      ]);

      tester.view.physicalSize = const Size(1440, 900);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      await tester.pumpWidget(
        _wrapScreen(
          SIView(
            siService: siService,
            statusService: statusService,
            initialModoVisualizacao: null,
            enableFilterCache: false,
            canEditTasksOverride: false,
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byKey(SIView.dataTableKey), findsOneWidget);

      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1.0;

      await tester.pumpWidget(
        _wrapScreen(
          SIView(
            key: const ValueKey('si_mobile_r26'),
            siService: siService,
            statusService: statusService,
            initialModoVisualizacao: null,
            enableFilterCache: false,
            canEditTasksOverride: false,
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byKey(SIView.dataTableKey), findsOneWidget);
      expect(find.byKey(SIView.cardsListKey), findsNothing);
    },
  );
}
