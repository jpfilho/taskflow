import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:task2026/design_system/taskflow_design_system.dart';
import 'package:task2026/widgets/frota_form_dialog.dart';
import 'package:task2026/widgets/frota_list_view.dart';
import 'package:task2026/widgets/multi_select_filter_dialog.dart';

const String _longVehicleNamePrimary =
    'Caminhão Guindauto Munck Articulado 15T Operação Pesada Subestação Norte';
const String _longVehicleNameSecondary =
    'Caminhão Prancha Transporte Pesado Transformador Extra Alta Tensão';
const String _pageTwoVehicleName =
    'Trator Esteira Roçadeira Faixa Servidão 01';
const String _inactiveVehicleName = 'Veículo Desmobilizado Inativo 99';

final List<Map<String, dynamic>> _fixtureRegionais = <Map<String, dynamic>>[
  <String, dynamic>{
    'id': 'reg-1',
    'regional': 'Regional Norte',
    'divisao': 'RN',
    'empresa': 'TaskFlow Energia',
  },
  <String, dynamic>{
    'id': 'reg-2',
    'regional': 'Regional Sul',
    'divisao': 'RS',
    'empresa': 'TaskFlow Energia',
  },
];

final List<Map<String, dynamic>> _fixtureDivisoes = <Map<String, dynamic>>[
  <String, dynamic>{
    'id': 'div-1',
    'divisao': 'Divisão Transmissão',
    'regional_id': 'reg-1',
    'divisoes_segmentos': <dynamic>[],
  },
  <String, dynamic>{
    'id': 'div-2',
    'divisao': 'Divisão Subestações',
    'regional_id': 'reg-2',
    'divisoes_segmentos': <dynamic>[],
  },
];

final List<Map<String, dynamic>> _fixtureDivisoesRegionais =
    <Map<String, dynamic>>[
  <String, dynamic>{'divisao_id': 'div-1', 'regional_id': 'reg-1'},
  <String, dynamic>{'divisao_id': 'div-2', 'regional_id': 'reg-2'},
];

final List<Map<String, dynamic>> _fixtureSegmentos = <Map<String, dynamic>>[
  <String, dynamic>{
    'id': 'seg-1',
    'segmento': 'Linha Viva',
    'descricao': 'Operação em linha energizada',
    'cor': '#2563EB',
    'cor_texto': '#FFFFFF',
  },
  <String, dynamic>{
    'id': 'seg-2',
    'segmento': 'Manutenção Pesada',
    'descricao': 'Apoio a grandes equipamentos',
    'cor': '#16A34A',
    'cor_texto': '#FFFFFF',
  },
];

final List<Map<String, dynamic>> _defaultFrotasFixture =
    <Map<String, dynamic>>[
  <String, dynamic>{
    'id': 'frota-01',
    'nome': _longVehicleNamePrimary,
    'marca': 'Volkswagen Constellation 24.280',
    'tipo_veiculo': 'MUNCK',
    'placa': 'MKT-9A42',
    'propriedade': 'PROPRIO',
    'regional_id': 'reg-1',
    'divisao_id': 'div-1',
    'segmento_id': 'seg-1',
    'em_manutencao': true,
    'observacoes': 'Equipamento para içamento em linha energizada',
    'ativo': true,
  },
  <String, dynamic>{
    'id': 'frota-02',
    'nome': _longVehicleNameSecondary,
    'marca': 'Mercedes-Benz Actros 2651',
    'tipo_veiculo': 'CAMINHAO',
    'placa': 'PRN-4B18',
    'propriedade': 'LOCADO',
    'regional_id': 'reg-2',
    'divisao_id': 'div-2',
    'segmento_id': 'seg-2',
    'em_manutencao': false,
    'observacoes': 'Prancha de transporte pesado',
    'ativo': true,
  },
  <String, dynamic>{
    'id': 'frota-03',
    'nome': 'Carro Leve Inspeção Subestação 01',
    'marca': 'Fiat Strada Freedom',
    'tipo_veiculo': 'CARRO_LEVE',
    'placa': 'INS-1C03',
    'propriedade': 'PROPRIO',
    'regional_id': 'reg-1',
    'divisao_id': 'div-1',
    'segmento_id': 'seg-1',
    'em_manutencao': false,
    'ativo': true,
  },
  <String, dynamic>{
    'id': 'frota-04',
    'nome': 'Carro Leve Inspeção Subestação 02',
    'marca': 'Chevrolet Onix Plus',
    'tipo_veiculo': 'CARRO_LEVE',
    'placa': 'INS-2D04',
    'propriedade': 'LOCADO',
    'regional_id': 'reg-2',
    'divisao_id': 'div-2',
    'segmento_id': 'seg-2',
    'em_manutencao': false,
    'ativo': true,
  },
  <String, dynamic>{
    'id': 'frota-05',
    'nome': 'Moto Patrulha Faixa Linha 01',
    'marca': 'Honda NXR 160 Bros',
    'tipo_veiculo': 'MOTO',
    'placa': 'MOT-5E05',
    'propriedade': 'PROPRIO',
    'regional_id': 'reg-1',
    'divisao_id': 'div-1',
    'segmento_id': 'seg-1',
    'em_manutencao': false,
    'ativo': true,
  },
  <String, dynamic>{
    'id': 'frota-06',
    'nome': 'Ônibus Transporte Equipe Campo 01',
    'marca': 'Marcopolo Volare V8L',
    'tipo_veiculo': 'ONIBUS',
    'placa': 'ONI-6F06',
    'propriedade': 'TERCEIRO',
    'regional_id': 'reg-2',
    'divisao_id': 'div-2',
    'segmento_id': 'seg-2',
    'em_manutencao': false,
    'ativo': true,
  },
  <String, dynamic>{
    'id': 'frota-07',
    'nome': 'Pickup 4x4 Emergência Operacional 01',
    'marca': 'Toyota Hilux SRX',
    'tipo_veiculo': 'PICKUP',
    'placa': 'PKP-7G07',
    'propriedade': 'PROPRIO',
    'regional_id': 'reg-1',
    'divisao_id': 'div-1',
    'segmento_id': 'seg-1',
    'em_manutencao': false,
    'ativo': true,
  },
  <String, dynamic>{
    'id': 'frota-08',
    'nome': 'Pickup 4x4 Emergência Operacional 02',
    'marca': 'Ford Ranger XLS',
    'tipo_veiculo': 'PICKUP',
    'placa': 'PKP-8H08',
    'propriedade': 'LOCADO',
    'regional_id': 'reg-2',
    'divisao_id': 'div-2',
    'segmento_id': 'seg-2',
    'em_manutencao': false,
    'ativo': true,
  },
  <String, dynamic>{
    'id': 'frota-09',
    'nome': 'Pickup 4x4 Emergência Operacional 03',
    'marca': 'Mitsubishi L200 Triton',
    'tipo_veiculo': 'PICKUP',
    'placa': 'PKP-9I09',
    'propriedade': 'TERCEIRO',
    'regional_id': 'reg-1',
    'divisao_id': 'div-1',
    'segmento_id': 'seg-2',
    'em_manutencao': false,
    'ativo': true,
  },
  <String, dynamic>{
    'id': 'frota-10',
    'nome': 'Pickup 4x4 Emergência Operacional 04',
    'marca': 'Toyota Hilux STD',
    'tipo_veiculo': 'PICKUP',
    'placa': 'PKP-0J10',
    'propriedade': 'PROPRIO',
    'regional_id': 'reg-2',
    'divisao_id': 'div-2',
    'segmento_id': 'seg-1',
    'em_manutencao': false,
    'ativo': true,
  },
  <String, dynamic>{
    'id': 'frota-11',
    'nome': _pageTwoVehicleName,
    'marca': 'Caterpillar D6K',
    'tipo_veiculo': 'TRATOR',
    'placa': 'TRT-1K11',
    'propriedade': 'TERCEIRO',
    'regional_id': 'reg-1',
    'divisao_id': 'div-1',
    'segmento_id': 'seg-2',
    'em_manutencao': false,
    'ativo': true,
  },
  <String, dynamic>{
    'id': 'frota-12',
    'nome': 'Van Oficina Móvel Diagnóstico Subestação 02',
    'marca': 'Mercedes-Benz Sprinter 417',
    'tipo_veiculo': 'VAN',
    'placa': 'VAN-2L12',
    'propriedade': 'LOCADO',
    'regional_id': 'reg-2',
    'divisao_id': 'div-2',
    'segmento_id': 'seg-1',
    'em_manutencao': false,
    'ativo': true,
  },
  <String, dynamic>{
    'id': 'frota-13-inativo',
    'nome': _inactiveVehicleName,
    'marca': 'Iveco Tector',
    'tipo_veiculo': 'OUTRO',
    'placa': 'INA-9Z99',
    'propriedade': 'PROPRIO',
    'regional_id': 'reg-1',
    'divisao_id': 'div-1',
    'segmento_id': 'seg-1',
    'em_manutencao': false,
    'ativo': false,
  },
];

List<Map<String, dynamic>> _activeFrotasFixture = _defaultFrotasFixture;
final List<String> _recordedWriteRequests = <String>[];
int _completedFrotaReads = 0;
int _completedSegmentosReads = 0;
int _completedDivisoesRegionaisReads = 0;

http.Response _jsonResponse(
  Object payload, {
  required http.Request request,
  int statusCode = 200,
}) {
  return http.Response.bytes(
    utf8.encode(jsonEncode(payload)),
    statusCode,
    request: request,
    headers: const <String, String>{
      'content-type': 'application/json; charset=utf-8',
    },
  );
}

void main() {
  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    SharedPreferences.setMockInitialValues(<String, Object>{});

    final mockClient = MockClient((http.Request request) async {
      if (request.method.toUpperCase() != 'GET') {
        _recordedWriteRequests.add('${request.method} ${request.url.path}');
        return _jsonResponse(
          <String, String>{'error': 'Write blocked in fixture test'},
          request: request,
          statusCode: 405,
        );
      }

      final path = request.url.path;
      if (path.endsWith('/frota')) {
        _completedFrotaReads++;
        return _jsonResponse(_activeFrotasFixture, request: request);
      }
      if (path.endsWith('/regionais')) {
        return _jsonResponse(_fixtureRegionais, request: request);
      }
      if (path.endsWith('/divisoes')) {
        return _jsonResponse(_fixtureDivisoes, request: request);
      }
      if (path.endsWith('/divisoes_regionais')) {
        _completedDivisoesRegionaisReads++;
        return _jsonResponse(_fixtureDivisoesRegionais, request: request);
      }
      if (path.endsWith('/segmentos')) {
        _completedSegmentosReads++;
        return _jsonResponse(_fixtureSegmentos, request: request);
      }
      return _jsonResponse(const <dynamic>[], request: request);
    });

    await Supabase.initialize(
      url: 'https://fixture.supabase.local',
      anonKey: 'fixture-anon-key',
      httpClient: mockClient,
      authOptions: const FlutterAuthClientOptions(
        autoRefreshToken: false,
      ),
    );
  });

  setUp(() {
    _activeFrotasFixture = _defaultFrotasFixture;
    _recordedWriteRequests.clear();
  });

  Future<void> waitUntilStable(
    WidgetTester tester, {
    bool Function()? ready,
    int maxAttempts = 80,
    Duration step = const Duration(milliseconds: 25),
    int settleSteps = 4,
  }) async {
    await tester.pump();
    var stableCount = 0;
    for (var attempt = 0; attempt < maxAttempts; attempt++) {
      await tester.runAsync(() => Future<void>.delayed(step));
      await tester.pump();
      final hasSpinner =
          find.byType(CircularProgressIndicator).evaluate().isNotEmpty ||
          find.byType(TFLoading).evaluate().isNotEmpty ||
          find.text('Carregando...').evaluate().isNotEmpty;
      final isReady = !hasSpinner && (ready == null || ready());
      if (isReady) {
        stableCount++;
        if (stableCount >= settleSteps) {
          break;
        }
      } else {
        stableCount = 0;
      }
    }
    await tester.pump(const Duration(milliseconds: 200));
  }

  Future<void> waitForFormDialogReady(
    WidgetTester tester, {
    required int targetSegmentosReads,
    required int targetDivisoesRegionaisReads,
  }) async {
    await waitUntilStable(
      tester,
      ready: () =>
          find.byType(FrotaFormDialog).evaluate().isNotEmpty &&
          _completedSegmentosReads >= targetSegmentosReads &&
          _completedDivisoesRegionaisReads >= targetDivisoesRegionaisReads,
      settleSteps: 3,
    );
  }

  Future<void> pumpFrotaListView(
    WidgetTester tester, {
    required ThemeData theme,
    required Size viewportSize,
    required double textScale,
  }) async {
    tester.view.physicalSize = viewportSize;
    tester.view.devicePixelRatio = 1.0;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });

    final targetFrotaReads = _completedFrotaReads + 1;
    final targetSegmentosReads = _completedSegmentosReads + 1;
    final targetDivisoesRegionaisReads = _completedDivisoesRegionaisReads + 1;

    await tester.pumpWidget(
      MaterialApp(
        theme: theme,
        builder: (context, child) {
          final data = MediaQuery.of(context);
          return MediaQuery(
            data: data.copyWith(
              textScaler: TextScaler.linear(textScale),
            ),
            child: child!,
          );
        },
        home: FrotaListView(key: UniqueKey()),
      ),
    );
    await tester.pump();
    await waitUntilStable(
      tester,
      ready: () =>
          _completedFrotaReads >= targetFrotaReads &&
          _completedSegmentosReads >= targetSegmentosReads &&
          _completedDivisoesRegionaisReads >= targetDivisoesRegionaisReads,
    );
  }

  Finder findVerticalScrollablesInView() {
    return find.descendant(
      of: find.byType(FrotaListView),
      matching: find.byWidgetPredicate(
        (widget) => widget is Scrollable && widget.axis == Axis.vertical,
      ),
    );
  }

  Future<void> ensureCenteredVisible(
    WidgetTester tester,
    Finder finder, {
    double alignment = 0.6,
  }) async {
    await Scrollable.ensureVisible(
      tester.element(finder.first),
      alignment: alignment,
    );
    await tester.pumpAndSettle();
  }

  void expectInsideViewportAndClickable(
    WidgetTester tester,
    Finder finder, {
    required Size viewportSize,
  }) {
    expect(finder, findsOneWidget);
    expect(finder.hitTestable(), findsOneWidget);

    final rect = tester.getRect(finder);
    expect(rect.width, greaterThan(0));
    expect(rect.height, greaterThan(0));
    expect(rect.left, greaterThanOrEqualTo(-0.5));
    expect(rect.right, lessThanOrEqualTo(viewportSize.width + 0.5));
    expect(rect.top, greaterThanOrEqualTo(-0.5));
    expect(rect.bottom, lessThanOrEqualTo(viewportSize.height + 0.5));
  }

  group('UI-FROTA-002.01 — Lista de Veículos no Tema Claro', () {
    final compactScenarios = <({
      String name,
      Size viewportSize,
      double textScale,
    })>[
      (
        name: '320x640 a 200%',
        viewportSize: const Size(320, 640),
        textScale: 2.0,
      ),
      (
        name: '390x844 a 160%',
        viewportSize: const Size(390, 844),
        textScale: 1.6,
      ),
    ];

    for (final scenario in compactScenarios) {
      testWidgets(
        'Tema Claro compacto (${scenario.name}) prioriza busca, filtros, veículo/placa, nomes longos e comandos sem corte',
        (tester) async {
          await pumpFrotaListView(
            tester,
            theme: TaskFlowTheme.light(),
            viewportSize: scenario.viewportSize,
            textScale: scenario.textScale,
          );

          expect(tester.takeException(), isNull);
          expect(
            find.byKey(const ValueKey('frota_claro_scroll_view')),
            findsOneWidget,
          );
          expect(
            find.byKey(const ValueKey('frota_claro_toolbar')),
            findsOneWidget,
          );
          expect(findVerticalScrollablesInView(), findsOneWidget);

          final verticalScrollable = findVerticalScrollablesInView();

          // Cabeçalho, busca, quantidade ativa (12 ativos, excluindo inativo) e filtros visíveis sem corte
          expect(find.text('Frota'), findsOneWidget);
          expect(find.text('Nova Frota'), findsOneWidget);
          expect(find.text('12 veículos'), findsOneWidget);
          expect(find.text(_inactiveVehicleName), findsNothing);

          final searchInput = find.descendant(
            of: find.byType(TFTextField),
            matching: find.byType(TextFormField),
          );
          await ensureCenteredVisible(tester, searchInput, alignment: 0.5);
          expectInsideViewportAndClickable(
            tester,
            searchInput,
            viewportSize: scenario.viewportSize,
          );

          for (final filterLabel in const <String>[
            'Tipo de Veículo',
            'Marca / Modelo',
            'Propriedade',
            'Regional',
            'Divisão',
            'Segmento',
          ]) {
            final chipFinder = find.text(filterLabel);
            await tester.scrollUntilVisible(
              chipFinder,
              100,
              scrollable: verticalScrollable,
            );
            await ensureCenteredVisible(tester, chipFinder, alignment: 0.5);
            expectInsideViewportAndClickable(
              tester,
              chipFinder,
              viewportSize: scenario.viewportSize,
            );
          }

          // Primeiro veículo: placa em destaque, status e nome longo totalmente legível (sem ellipsis/maxLines)
          final longNameFinder = find.text(_longVehicleNamePrimary);
          await tester.scrollUntilVisible(
            longNameFinder,
            120,
            scrollable: verticalScrollable,
          );
          await ensureCenteredVisible(tester, longNameFinder, alignment: 0.5);

          final longNameWidget = tester.widget<Text>(longNameFinder);
          expect(longNameWidget.softWrap, isNot(false));
          expect(longNameWidget.maxLines, isNull);
          expect(longNameWidget.overflow, isNull);

          final longNameRect = tester.getRect(longNameFinder);
          expect(longNameRect.left, greaterThanOrEqualTo(0));
          expect(
            longNameRect.right,
            lessThanOrEqualTo(scenario.viewportSize.width + 0.5),
          );
          expect(
            longNameRect.width,
            greaterThan(scenario.viewportSize.width * 0.6),
          );

          final firstCard = find.ancestor(
            of: longNameFinder,
            matching: find.byType(TFCard),
          );
          expect(
            find.descendant(of: firstCard, matching: find.text('MKT-9A42')),
            findsOneWidget,
          );
          expect(
            find.descendant(of: firstCard, matching: find.text('Manutenção')),
            findsOneWidget,
          );
          expect(
            find.descendant(of: firstCard, matching: find.text('Ativo')),
            findsOneWidget,
          );

          // Comandos de linha existentes (Duplicar, Editar, Excluir) acessíveis, clicáveis e sem sobreposição
          final duplicarFinder = find.descendant(
            of: firstCard,
            matching: find.text('Duplicar'),
          );
          final editarFinder = find.descendant(
            of: firstCard,
            matching: find.text('Editar'),
          );
          final excluirFinder = find.descendant(
            of: firstCard,
            matching: find.text('Excluir'),
          );

          await tester.scrollUntilVisible(
            duplicarFinder,
            120,
            maxScrolls: 40,
            scrollable: verticalScrollable,
          );
          await ensureCenteredVisible(tester, duplicarFinder, alignment: 0.6);
          expectInsideViewportAndClickable(
            tester,
            duplicarFinder,
            viewportSize: scenario.viewportSize,
          );

          await tester.scrollUntilVisible(
            editarFinder,
            120,
            maxScrolls: 40,
            scrollable: verticalScrollable,
          );
          await ensureCenteredVisible(tester, editarFinder, alignment: 0.6);
          expectInsideViewportAndClickable(
            tester,
            editarFinder,
            viewportSize: scenario.viewportSize,
          );

          await tester.scrollUntilVisible(
            excluirFinder,
            120,
            maxScrolls: 40,
            scrollable: verticalScrollable,
          );
          await ensureCenteredVisible(tester, excluirFinder, alignment: 0.6);
          expectInsideViewportAndClickable(
            tester,
            excluirFinder,
            viewportSize: scenario.viewportSize,
          );

          final dupRect = tester.getRect(duplicarFinder);
          final editRect = tester.getRect(editarFinder);
          final delRect = tester.getRect(excluirFinder);
          expect(dupRect.overlaps(editRect), isFalse);
          expect(editRect.overlaps(delRect), isFalse);
          expect(dupRect.overlaps(delRect), isFalse);

          // Confirmação de exclusão sem gravação (abre diálogo, verifica dados e cancela)
          await tester.tap(excluirFinder);
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull);

          final confirmDialog = find.byType(Dialog);
          expect(confirmDialog, findsOneWidget);
          expect(
            find.descendant(
              of: confirmDialog,
              matching: find.text('Confirmar Exclusão'),
            ),
            findsOneWidget,
          );
          expect(
            find.descendant(
              of: confirmDialog,
              matching: find.textContaining('Placa: MKT-9A42'),
            ),
            findsOneWidget,
          );

          final cancelDeleteFinder = find.descendant(
            of: confirmDialog,
            matching: find.text('Cancelar'),
          );
          expectInsideViewportAndClickable(
            tester,
            cancelDeleteFinder,
            viewportSize: scenario.viewportSize,
          );
          await tester.tap(cancelDeleteFinder);
          await tester.pumpAndSettle();
          expect(find.byType(Dialog), findsNothing);

          // Paginação sem corte: avançar para página 2 e retornar para página 1
          final nextPageFinder = find.byTooltip('Próxima página');
          await tester.scrollUntilVisible(
            nextPageFinder,
            500,
            maxScrolls: 80,
            scrollable: verticalScrollable,
          );
          await ensureCenteredVisible(tester, nextPageFinder, alignment: 0.6);
          expect(find.text('Página 1 de 2 (12 veículos)'), findsOneWidget);
          expectInsideViewportAndClickable(
            tester,
            nextPageFinder,
            viewportSize: scenario.viewportSize,
          );

          await tester.tap(nextPageFinder);
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull);
          expect(find.text('Página 2 de 2 (12 veículos)'), findsOneWidget);
          await tester.scrollUntilVisible(
            find.text(_pageTwoVehicleName),
            -300,
            maxScrolls: 40,
            scrollable: verticalScrollable,
          );
          expect(find.text(_pageTwoVehicleName), findsOneWidget);

          // Busca por placa + limpeza sem corte
          await tester.scrollUntilVisible(
            searchInput,
            -300,
            maxScrolls: 40,
            scrollable: verticalScrollable,
          );
          await ensureCenteredVisible(tester, searchInput, alignment: 0.5);
          await tester.enterText(searchInput, 'PRN-4B18');
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull);
          expect(find.text('1 de 12 veículos'), findsOneWidget);
          await tester.scrollUntilVisible(
            find.text(_longVehicleNameSecondary),
            200,
            maxScrolls: 40,
            scrollable: verticalScrollable,
          );
          expect(find.text(_longVehicleNameSecondary), findsOneWidget);
          expect(find.text(_longVehicleNamePrimary), findsNothing);

          final clearFiltersFinder = find.text('Limpar Filtros');
          await tester.scrollUntilVisible(
            clearFiltersFinder,
            -200,
            maxScrolls: 40,
            scrollable: verticalScrollable,
          );
          await ensureCenteredVisible(
            tester,
            clearFiltersFinder,
            alignment: 0.5,
          );
          expectInsideViewportAndClickable(
            tester,
            clearFiltersFinder,
            viewportSize: scenario.viewportSize,
          );
          await tester.tap(clearFiltersFinder);
          await tester.pumpAndSettle();
          expect(find.text('12 veículos'), findsOneWidget);

          // Filtro multiescolha (Tipo de Veículo -> Munck) sem corte
          final tipoFilterFinder = find.text('Tipo de Veículo');
          await tester.scrollUntilVisible(
            tipoFilterFinder,
            120,
            maxScrolls: 40,
            scrollable: verticalScrollable,
          );
          await ensureCenteredVisible(tester, tipoFilterFinder, alignment: 0.5);
          await tester.tap(tipoFilterFinder);
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull);
          expect(find.byType(MultiSelectFilterDialog), findsOneWidget);

          final dialogScrollable = find.descendant(
            of: find.byType(MultiSelectFilterDialog),
            matching: find.byWidgetPredicate(
              (widget) => widget is Scrollable && widget.axis == Axis.vertical,
            ),
          );
          final munckOption = find.descendant(
            of: find.byType(MultiSelectFilterDialog),
            matching: find.text('Munck'),
          );
          await tester.scrollUntilVisible(
            munckOption,
            60,
            scrollable: dialogScrollable,
          );
          await ensureCenteredVisible(tester, munckOption, alignment: 0.5);
          await tester.tap(munckOption);
          await tester.pumpAndSettle();

          final applyFilterFinder = find.descendant(
            of: find.byType(MultiSelectFilterDialog),
            matching: find.text('Aplicar'),
          );
          await tester.tap(applyFilterFinder);
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull);

          expect(find.text('1 de 12 veículos'), findsOneWidget);
          expect(find.text('Tipo de Veículo: Munck'), findsOneWidget);

          // Nenhuma gravação realizada durante o fluxo
          expect(_recordedWriteRequests, isEmpty);
        },
      );
    }

    testWidgets(
      'Tema Claro Desktop (1440x900) exibe tabela legível, ordenação, filtros, paginação e todos os comandos sem gravação',
      (tester) async {
        const viewport = Size(1440, 900);
        await pumpFrotaListView(
          tester,
          theme: TaskFlowTheme.light(),
          viewportSize: viewport,
          textScale: 1.0,
        );

        expect(tester.takeException(), isNull);
        expect(find.byKey(const ValueKey('frota_claro_table')), findsOneWidget);
        expect(
          find.byKey(const ValueKey('frota_claro_toolbar')),
          findsOneWidget,
        );
        expect(find.text('12 veículos'), findsOneWidget);
        expect(find.text('Página 1 de 2 (12 veículos)'), findsOneWidget);
        expect(find.text(_inactiveVehicleName), findsNothing);

        // Ordenação preservada e nomes longos sem ellipsis
        final firstFinder = find.text(_longVehicleNamePrimary);
        final secondFinder = find.text(_longVehicleNameSecondary);
        expect(firstFinder, findsOneWidget);
        expect(secondFinder, findsOneWidget);
        expect(
          tester.getTopLeft(firstFinder).dy,
          lessThan(tester.getTopLeft(secondFinder).dy),
        );
        expect(tester.widget<Text>(firstFinder).overflow, isNull);
        expect(tester.widget<Text>(firstFinder).maxLines, isNull);

        // Placa, status e comandos de linha acessíveis e sem sobreposição
        expect(find.text('MKT-9A42'), findsOneWidget);
        expect(find.text('Manutenção'), findsOneWidget);

        final firstDuplicate = find.byTooltip('Duplicar').first;
        final firstEdit = find.byTooltip('Editar').first;
        final firstDelete = find.byTooltip('Excluir').first;

        final dupRect = tester.getRect(firstDuplicate);
        final editRect = tester.getRect(firstEdit);
        final delRect = tester.getRect(firstDelete);
        expect(dupRect.right, lessThanOrEqualTo(viewport.width + 0.5));
        expect(editRect.right, lessThanOrEqualTo(viewport.width + 0.5));
        expect(delRect.right, lessThanOrEqualTo(viewport.width + 0.5));
        expect(dupRect.overlaps(editRect), isFalse);
        expect(editRect.overlaps(delRect), isFalse);

        // 1) Cadastro (Nova Frota) -> abre diálogo e cancela sem gravação
        final createSegTarget = _completedSegmentosReads + 1;
        final createDivRegTarget = _completedDivisoesRegionaisReads + 1;
        await tester.tap(find.text('Nova Frota'));
        await waitForFormDialogReady(
          tester,
          targetSegmentosReads: createSegTarget,
          targetDivisoesRegionaisReads: createDivRegTarget,
        );
        expect(find.byType(FrotaFormDialog), findsOneWidget);
        expect(
          find.descendant(
            of: find.byType(FrotaFormDialog),
            matching: find.text('Criar Frota'),
          ),
          findsOneWidget,
        );
        await tester.tap(
          find.descendant(
            of: find.byType(FrotaFormDialog),
            matching: find.text('Cancelar'),
          ),
        );
        await tester.pumpAndSettle();
        expect(find.byType(FrotaFormDialog), findsNothing);

        // 2) Edição -> abre diálogo preenchido com veículo selecionado e cancela sem gravação
        final editSegTarget = _completedSegmentosReads + 1;
        final editDivRegTarget = _completedDivisoesRegionaisReads + 1;
        await tester.tap(firstEdit);
        await waitForFormDialogReady(
          tester,
          targetSegmentosReads: editSegTarget,
          targetDivisoesRegionaisReads: editDivRegTarget,
        );
        expect(find.byType(FrotaFormDialog), findsOneWidget);
        expect(
          find.descendant(
            of: find.byType(FrotaFormDialog),
            matching: find.text('Editar Frota'),
          ),
          findsOneWidget,
        );
        expect(
          find.descendant(
            of: find.byType(FrotaFormDialog),
            matching: find.text(_longVehicleNamePrimary),
          ),
          findsOneWidget,
        );
        expect(
          find.descendant(
            of: find.byType(FrotaFormDialog),
            matching: find.text('MKT-9A42'),
          ),
          findsOneWidget,
        );
        await tester.tap(
          find.descendant(
            of: find.byType(FrotaFormDialog),
            matching: find.text('Cancelar'),
          ),
        );
        await tester.pumpAndSettle();
        expect(find.byType(FrotaFormDialog), findsNothing);

        // 3) Duplicação -> abre diálogo preenchido com "(Cópia)" e "-CP" e cancela sem gravação
        final dupSegTarget = _completedSegmentosReads + 1;
        final dupDivRegTarget = _completedDivisoesRegionaisReads + 1;
        await tester.tap(firstDuplicate);
        await waitForFormDialogReady(
          tester,
          targetSegmentosReads: dupSegTarget,
          targetDivisoesRegionaisReads: dupDivRegTarget,
        );
        expect(find.byType(FrotaFormDialog), findsOneWidget);
        expect(
          find.descendant(
            of: find.byType(FrotaFormDialog),
            matching: find.text('$_longVehicleNamePrimary (Cópia)'),
          ),
          findsOneWidget,
        );
        expect(
          find.descendant(
            of: find.byType(FrotaFormDialog),
            matching: find.text('MKT-9A42-CP'),
          ),
          findsOneWidget,
        );
        await tester.tap(
          find.descendant(
            of: find.byType(FrotaFormDialog),
            matching: find.text('Cancelar'),
          ),
        );
        await tester.pumpAndSettle();
        expect(find.byType(FrotaFormDialog), findsNothing);

        // 4) Exclusão -> abre confirmação com nome/placa/tipo e cancela sem gravação
        await tester.tap(firstDelete);
        await tester.pumpAndSettle();
        expect(find.byType(TFModalDialog), findsOneWidget);
        expect(
          find.descendant(
            of: find.byType(TFModalDialog),
            matching: find.text('Confirmar Exclusão'),
          ),
          findsOneWidget,
        );
        expect(
          find.descendant(
            of: find.byType(TFModalDialog),
            matching: find.textContaining('Placa: MKT-9A42'),
          ),
          findsOneWidget,
        );
        expect(
          find.descendant(
            of: find.byType(TFModalDialog),
            matching: find.textContaining('Tipo: Munck'),
          ),
          findsOneWidget,
        );
        await tester.tap(
          find.descendant(
            of: find.byType(TFModalDialog),
            matching: find.text('Cancelar'),
          ),
        );
        await tester.pumpAndSettle();
        expect(find.byType(TFModalDialog), findsNothing);

        // 5) Busca, filtro multiescolha e limpeza
        final searchInput = find.descendant(
          of: find.byType(TFTextField),
          matching: find.byType(TextFormField),
        );
        await tester.enterText(searchInput, 'PRN-4B18');
        await tester.pumpAndSettle();
        expect(find.text('1 de 12 veículos'), findsOneWidget);
        expect(find.text(_longVehicleNameSecondary), findsOneWidget);
        expect(find.text(_longVehicleNamePrimary), findsNothing);

        await tester.tap(find.byTooltip('Limpar busca'));
        await tester.pumpAndSettle();
        expect(find.text('12 veículos'), findsOneWidget);

        await tester.tap(find.text('Regional'));
        await tester.pumpAndSettle();
        expect(find.byType(MultiSelectFilterDialog), findsOneWidget);
        await tester.tap(
          find.descendant(
            of: find.byType(MultiSelectFilterDialog),
            matching: find.text('Regional Sul'),
          ),
        );
        await tester.pumpAndSettle();
        await tester.tap(
          find.descendant(
            of: find.byType(MultiSelectFilterDialog),
            matching: find.text('Aplicar'),
          ),
        );
        await tester.pumpAndSettle();
        expect(find.text('6 de 12 veículos'), findsOneWidget);
        expect(find.text('Regional: Regional Sul'), findsOneWidget);

        await tester.tap(find.text('Limpar Filtros'));
        await tester.pumpAndSettle();
        expect(find.text('12 veículos'), findsOneWidget);

        // 6) Paginação
        await tester.tap(find.byTooltip('Próxima página'));
        await tester.pumpAndSettle();
        expect(find.text('Página 2 de 2 (12 veículos)'), findsOneWidget);
        expect(find.text(_pageTwoVehicleName), findsOneWidget);

        await tester.tap(find.byTooltip('Página anterior'));
        await tester.pumpAndSettle();
        expect(find.text('Página 1 de 2 (12 veículos)'), findsOneWidget);

        expect(tester.takeException(), isNull);
        expect(_recordedWriteRequests, isEmpty);
      },
    );

    testWidgets(
      'Tema Claro trata estado vazio de catálogo e estado vazio de busca sem overflow em 320x640 a 200%',
      (tester) async {
        const viewport = Size(320, 640);

        // Estado vazio de catálogo
        _activeFrotasFixture = const <Map<String, dynamic>>[];
        await pumpFrotaListView(
          tester,
          theme: TaskFlowTheme.light(),
          viewportSize: viewport,
          textScale: 2.0,
        );

        expect(tester.takeException(), isNull);
        final verticalScrollable = findVerticalScrollablesInView();
        expect(verticalScrollable, findsOneWidget);

        final emptyCatalogAction = find.text('Cadastrar Primeiro Veículo');
        await tester.scrollUntilVisible(
          emptyCatalogAction,
          200,
          maxScrolls: 40,
          scrollable: verticalScrollable,
        );
        await tester.ensureVisible(emptyCatalogAction);
        await tester.pumpAndSettle();
        expect(
          find.text('Nenhum veículo cadastrado na frota'),
          findsOneWidget,
        );
        expectInsideViewportAndClickable(
          tester,
          emptyCatalogAction,
          viewportSize: viewport,
        );

        // Estado vazio de busca com catálogo populado
        _activeFrotasFixture = _defaultFrotasFixture;
        await pumpFrotaListView(
          tester,
          theme: TaskFlowTheme.light(),
          viewportSize: viewport,
          textScale: 2.0,
        );

        final populatedScrollable = findVerticalScrollablesInView();
        final searchInput = find.descendant(
          of: find.byType(TFTextField),
          matching: find.byType(TextFormField),
        );
        await tester.ensureVisible(searchInput);
        await tester.pumpAndSettle();
        await tester.enterText(searchInput, 'VEICULO-INEXISTENTE-999');
        await tester.pumpAndSettle();

        final clearSearchAction = find.text('Limpar Busca');
        await tester.scrollUntilVisible(
          clearSearchAction,
          200,
          maxScrolls: 40,
          scrollable: populatedScrollable,
        );
        await tester.ensureVisible(clearSearchAction);
        await tester.pumpAndSettle();
        expect(find.text('Nenhum veículo encontrado'), findsOneWidget);
        expectInsideViewportAndClickable(
          tester,
          clearSearchAction,
          viewportSize: viewport,
        );

        await tester.tap(clearSearchAction);
        await tester.pumpAndSettle();
        await tester.scrollUntilVisible(
          find.text('12 veículos'),
          -200,
          maxScrolls: 40,
          scrollable: populatedScrollable,
        );
        expect(find.text('12 veículos'), findsOneWidget);
        expect(tester.takeException(), isNull);
        expect(_recordedWriteRequests, isEmpty);
      },
    );

    for (final entry in <String, ThemeData>{
      'Escuro': TaskFlowTheme.dark(),
      'AXIA': TaskFlowTheme.axia(),
    }.entries) {
      testWidgets(
        'Tema ${entry.key} preserva visual anterior em desktop e mobile',
        (tester) async {
          _activeFrotasFixture = _defaultFrotasFixture
              .where((item) => item['em_manutencao'] != true)
              .toList();

          // Desktop: preserva TFPageHeader, TFMultiSelectFilterField (6 filtros) e tabela original de 8 colunas
          await pumpFrotaListView(
            tester,
            theme: entry.value,
            viewportSize: const Size(1440, 900),
            textScale: 1.0,
          );

          expect(tester.takeException(), isNull);
          expect(find.byKey(const ValueKey('frota_claro_table')), findsNothing);
          expect(
            find.byKey(const ValueKey('frota_claro_toolbar')),
            findsNothing,
          );
          expect(find.byType(TFPageHeader), findsOneWidget);
          expect(find.byType(TFMultiSelectFilterField), findsNWidgets(6));
          expect(find.text('Nome / Identificação'), findsOneWidget);
          expect(find.text('Marca/Modelo'), findsOneWidget);
          expect(find.text(_longVehicleNameSecondary), findsOneWidget);
          expect(find.text('PRN-4B18'), findsOneWidget);

          // Mobile: preserva cards originais sem CustomScrollView exclusivo do tema Claro
          await pumpFrotaListView(
            tester,
            theme: entry.value,
            viewportSize: const Size(600, 844),
            textScale: 1.0,
          );

          expect(tester.takeException(), isNull);
          expect(
            find.byKey(const ValueKey('frota_claro_scroll_view')),
            findsNothing,
          );
          expect(find.byType(TFPageHeader), findsOneWidget);
          expect(find.byType(TFMultiSelectFilterField), findsNWidgets(6));
          expect(
            find.text('Placa: PRN-4B18 • Tipo: Caminhão'),
            findsOneWidget,
          );
          expect(_recordedWriteRequests, isEmpty);
        },
      );
    }
  });
}
