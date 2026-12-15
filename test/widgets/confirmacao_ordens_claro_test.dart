import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:task2026/design_system/taskflow_design_system.dart';
import 'package:task2026/models/confirmacao.dart';
import 'package:task2026/models/confirmacao_sap.dart';
import 'package:task2026/services/confirmacao_sap_service.dart';
import 'package:task2026/services/confirmacao_service.dart';
import 'package:task2026/widgets/confirmacao_form_dialog.dart';
import 'package:task2026/widgets/confirmacao_ordens_view.dart';
import 'package:task2026/widgets/confirmacao_sap_view.dart';

void _expectInsideViewport(Rect rect, Size viewport, String label) {
  expect(rect.width, greaterThan(0), reason: '$label deve ter largura > 0');
  expect(rect.height, greaterThan(0), reason: '$label deve ter altura > 0');
  expect(
    rect.left,
    greaterThanOrEqualTo(0.0),
    reason: '$label não deve vazar à esquerda',
  );
  expect(
    rect.top,
    greaterThanOrEqualTo(0.0),
    reason: '$label não deve vazar acima do topo',
  );
  expect(
    rect.right,
    lessThanOrEqualTo(viewport.width + 0.01),
    reason: '$label não deve vazar à direita de ${viewport.width}px',
  );
  expect(
    rect.bottom,
    lessThanOrEqualTo(viewport.height + 0.01),
    reason: '$label não deve vazar abaixo de ${viewport.height}px',
  );
}

void main() {
  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    SharedPreferences.setMockInitialValues({});
    await initializeDateFormatting('pt_BR');
  });

  group('ConfirmacaoOrdensView — Tema Claro (UI-HORAS-003.01)', () {
    const viewports = <({String name, Size size, double scale})>[
      (name: '320x640 @ 200%', size: Size(320, 640), scale: 2.0),
      (name: '390x844 @ 160%', size: Size(390, 844), scale: 1.6),
      (name: '768x900 @ 160%', size: Size(768, 900), scale: 1.6),
      (name: '1440x900 @ 100%', size: Size(1440, 900), scale: 1.0),
    ];

    for (final viewport in viewports) {
      testWidgets(
        'Confirmações IW41 ${viewport.name}: libera paginação com 51 registros, área dos controles, busca, limpeza e cancelamento da exclusão',
        (tester) async {
          tester.view.devicePixelRatio = 1.0;
          tester.view.physicalSize = viewport.size;
          addTearDown(tester.view.reset);

          final overflows = <String>{};
          final defaultHandler = FlutterError.onError;
          FlutterError.onError = (details) {
            final line = details.exceptionAsString().split('\n').first;
            if (line.startsWith('A RenderFlex overflowed')) {
              overflows.add(line);
            } else {
              defaultHandler?.call(details);
            }
          };

          final service = _Iw41FixtureService();
          final sapService = _Iw41FixtureSapService();

          try {
            await tester.pumpWidget(
              MaterialApp(
                theme: TaskFlowTheme.light(),
                themeMode: ThemeMode.light,
                debugShowCheckedModeBanner: false,
                locale: const Locale('pt', 'BR'),
                supportedLocales: const [Locale('pt', 'BR')],
                localizationsDelegates: const [
                  GlobalMaterialLocalizations.delegate,
                  GlobalWidgetsLocalizations.delegate,
                  GlobalCupertinoLocalizations.delegate,
                ],
                builder: (context, child) => MediaQuery(
                  data: MediaQuery.of(context).copyWith(
                    textScaler: TextScaler.linear(viewport.scale),
                  ),
                  child: child!,
                ),
                home: Scaffold(
                  body: ConfirmacaoOrdensView(
                    service: service,
                    sapService: sapService,
                  ),
                ),
              ),
            );
            await tester.pumpAndSettle();

            expect(find.text('Confirmação de Ordens (IW41)'), findsOneWidget);
            expect(find.text('Confirmações'), findsOneWidget);
            expect(find.text('SAP (Tabela)'), findsOneWidget);
            expect(find.textContaining('4700000001'), findsAtLeastNWidgets(1));
            expect(find.byType(FloatingActionButton), findsNothing);

            final header = tester.widget<Container>(
              find.byKey(const ValueKey('confirmacao_ordens_claro_header')),
            );
            expect(header.color, TFPrimitiveColors.navy800);

            // Verifica área e acessibilidade dos dois controles: Próxima página e Nova Confirmação
            final nextButton = find.byTooltip('Próxima página');
            expect(nextButton, findsOneWidget);
            final novaButton = find.byKey(
              const ValueKey('confirmacao_ordens_nova_button'),
            );
            expect(novaButton, findsOneWidget);
            final paginationBar = find.byKey(
              const ValueKey('confirmacao_ordens_pagination_bar'),
            );
            expect(paginationBar, findsOneWidget);

            final nextRect = tester.getRect(nextButton);
            final novaRect = tester.getRect(novaButton);
            final paginationRect = tester.getRect(paginationBar);

            _expectInsideViewport(
              nextRect,
              viewport.size,
              'Próxima página (${viewport.name})',
            );
            _expectInsideViewport(
              novaRect,
              viewport.size,
              'Nova Confirmação (${viewport.name})',
            );
            _expectInsideViewport(
              paginationRect,
              viewport.size,
              'Barra de paginação (${viewport.name})',
            );

            final obscured = nextRect.intersect(novaRect);
            final fabCover = obscured.isEmpty
                ? 0.0
                : (obscured.width * obscured.height) /
                      (nextRect.width * nextRect.height);
            expect(
              fabCover,
              0.0,
              reason:
                  'Nova Confirmação deve liberar totalmente o botão Próxima página',
            );
            expect(
              paginationRect.intersect(novaRect).isEmpty,
              isTrue,
              reason:
                  'Nova Confirmação não pode interceptar a barra de paginação',
            );
            expect(novaRect.bottom, lessThan(paginationRect.top));

            final nextHitTestable = nextButton.hitTestable();
            expect(
              nextHitTestable,
              findsOneWidget,
              reason: 'O centro de Próxima página deve receber o toque',
            );
            final novaHitTestable = novaButton.hitTestable();
            expect(
              novaHitTestable,
              findsOneWidget,
              reason: 'O centro de Nova Confirmação continua acessível',
            );

            // Toque no centro de Próxima página alcança a página 2 (51º registro)
            await tester.tap(nextHitTestable.first);
            await tester.pumpAndSettle();
            expect(service.lastPage, 1);
            expect(find.text('Página 2 de 2'), findsOneWidget);
            expect(find.textContaining('4700000051'), findsAtLeastNWidgets(1));
            expect(find.textContaining('4700000001'), findsNothing);

            // Busca com debounce (500ms) e reset de página
            final search = find
                .byKey(const ValueKey('confirmacao_ordens_search_field'))
                .hitTestable();
            expect(search, findsOneWidget);
            final callsBeforeSearch = service.listWithCountCalls;
            await tester.enterText(search, '4700000003');
            await tester.pump(const Duration(milliseconds: 300));
            expect(
              service.listWithCountCalls,
              callsBeforeSearch,
              reason: 'A busca deve respeitar o atraso de digitação de 500ms',
            );
            await tester.pump(const Duration(milliseconds: 350));
            await tester.pumpAndSettle();
            expect(service.listWithCountCalls, callsBeforeSearch + 1);
            expect(service.lastSearch, '4700000003');
            expect(service.lastPage, 0);
            expect(find.textContaining('4700000003'), findsAtLeastNWidgets(1));
            expect(find.textContaining('4700000001'), findsNothing);

            // Limpeza da busca restaura a listagem completa
            final clear = find.byIcon(Icons.clear).hitTestable();
            expect(clear, findsOneWidget);
            await tester.tap(clear.first);
            await tester.pumpAndSettle();
            expect(service.lastSearch, isNull);
            expect(service.lastPage, 0);
            expect(find.textContaining('4700000001'), findsAtLeastNWidgets(1));

            // Exclusão aberta pelo menu mobile ou botão desktop e cancelada
            final menu = find.byType(PopupMenuButton<String>).hitTestable();
            if (menu.evaluate().isNotEmpty) {
              await tester.tap(menu.first);
              await tester.pumpAndSettle();
              final deleteAction = find.text('Excluir').hitTestable();
              expect(deleteAction, findsAtLeastNWidgets(1));
              await tester.tap(deleteAction.first);
              await tester.pumpAndSettle();
            } else {
              final deleteAction = find.byTooltip('Excluir').hitTestable();
              expect(deleteAction, findsAtLeastNWidgets(1));
              await tester.tap(deleteAction.first);
              await tester.pumpAndSettle();
            }

            expect(find.text('Confirmar Exclusão'), findsOneWidget);
            final deleteDialog = find.byKey(
              const ValueKey('confirmacao_ordens_delete_dialog'),
            );
            expect(deleteDialog, findsOneWidget);
            final cancelDelete = find
                .descendant(
                  of: deleteDialog,
                  matching: find.text('Cancelar'),
                )
                .hitTestable();
            expect(cancelDelete, findsOneWidget);
            await tester.tap(cancelDelete);
            await tester.pumpAndSettle();
            expect(find.text('Confirmar Exclusão'), findsNothing);
            expect(service.deleteCalls, 0);
            expect(find.textContaining('4700000001'), findsAtLeastNWidgets(1));

            // Toque no centro de Nova Confirmação abre o formulário sem overflow
            await tester.tap(novaButton.hitTestable().first);
            await tester.pumpAndSettle();
            expect(find.byType(ConfirmacaoFormDialog), findsOneWidget);
            final cancelForm = find
                .descendant(
                  of: find.byType(ConfirmacaoFormDialog),
                  matching: find.text('Cancelar'),
                )
                .hitTestable();
            expect(cancelForm, findsOneWidget);
            await tester.tap(cancelForm);
            await tester.pumpAndSettle();
            expect(find.byType(ConfirmacaoFormDialog), findsNothing);

            expect(
              overflows,
              isEmpty,
              reason: 'Sem overflow em ${viewport.name}: $overflows',
            );
            expect(tester.takeException(), isNull);
          } finally {
            FlutterError.onError = defaultHandler;
          }
        },
      );
    }

    testWidgets(
      'preserva navegação entre abas (Confirmações e SAP) no Tema Claro sem overflow',
      (tester) async {
        tester.view.devicePixelRatio = 1.0;
        tester.view.physicalSize = const Size(768, 900);
        addTearDown(tester.view.reset);

        await tester.pumpWidget(
          MaterialApp(
            theme: TaskFlowTheme.light(),
            themeMode: ThemeMode.light,
            debugShowCheckedModeBanner: false,
            locale: const Locale('pt', 'BR'),
            supportedLocales: const [Locale('pt', 'BR')],
            localizationsDelegates: const [
              GlobalMaterialLocalizations.delegate,
              GlobalWidgetsLocalizations.delegate,
              GlobalCupertinoLocalizations.delegate,
            ],
            builder: (context, child) => MediaQuery(
              data: MediaQuery.of(context).copyWith(
                textScaler: const TextScaler.linear(1.6),
              ),
              child: child!,
            ),
            home: Scaffold(
              body: ConfirmacaoOrdensView(
                service: _Iw41FixtureService(),
                sapService: _Iw41FixtureSapService(),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        await tester.tap(find.text('SAP (Tabela)').hitTestable());
        await tester.pumpAndSettle();
        expect(find.byType(ConfirmacaoSapView), findsOneWidget);

        await tester.tap(find.text('Confirmações').hitTestable());
        await tester.pumpAndSettle();
        expect(find.textContaining('4700000001'), findsAtLeastNWidgets(1));
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'preserva desenho legado (FAB e paginação compacta) nos temas Escuro e AXIA',
      (tester) async {
        tester.view.devicePixelRatio = 1.0;
        tester.view.physicalSize = const Size(1440, 900);
        addTearDown(tester.view.reset);

        for (final entry in <String, ThemeData>{
          'Escuro': TaskFlowTheme.dark(),
          'AXIA': TaskFlowTheme.axia(),
        }.entries) {
          await tester.pumpWidget(
            MaterialApp(
              theme: entry.value,
              themeMode: ThemeMode.light,
              debugShowCheckedModeBanner: false,
              locale: const Locale('pt', 'BR'),
              supportedLocales: const [Locale('pt', 'BR')],
              localizationsDelegates: const [
                GlobalMaterialLocalizations.delegate,
                GlobalWidgetsLocalizations.delegate,
                GlobalCupertinoLocalizations.delegate,
              ],
              home: Scaffold(
                body: ConfirmacaoOrdensView(
                  key: ValueKey('paridade-${entry.key}'),
                  service: _Iw41FixtureService(),
                  sapService: _Iw41FixtureSapService(),
                ),
              ),
            ),
          );
          await tester.pumpAndSettle();

          expect(
            find.byType(FloatingActionButton),
            findsOneWidget,
            reason: '${entry.key} deve preservar o FloatingActionButton legado',
          );
          expect(
            find.byKey(const ValueKey('confirmacao_ordens_claro_header')),
            findsNothing,
          );
          expect(
            find.byKey(const ValueKey('confirmacao_ordens_nova_button')),
            findsNothing,
          );
          expect(
            find.byKey(const ValueKey('confirmacao_ordens_pagination_bar')),
            findsNothing,
          );

          await tester.tap(find.byTooltip('Próxima página').hitTestable());
          await tester.pumpAndSettle();
          expect(find.textContaining('4700000051'), findsAtLeastNWidgets(1));
          expect(tester.takeException(), isNull);
        }
      },
    );
  });
}

class _Iw41FixtureService implements ConfirmacaoService {
  int listWithCountCalls = 0;
  int deleteCalls = 0;
  String? lastSearch;
  int lastPage = 0;

  final List<Confirmacao> _records = <Confirmacao>[
    for (var i = 1; i <= 51; i++)
      Confirmacao(
        id: 'confirmacao-ficticia-$i',
        ordem: '${4700000000 + i}',
        operacao2: '0010',
        subOper: '0020',
        centroDeTrabalho: 'Centro de trabalho fictício da unidade regional',
        nomes: 'Pessoa fictícia da equipe de manutenção $i',
        nPessoal: 'MATRICULA-FICTICIA-$i',
        trabReal: 6.75,
        unid: 'H',
        datInicioExec: DateTime(2026, 12, 10),
        datFimExec: DateTime(2026, 12, 10),
        horaInicio: '08:00:00',
        horaFim: '14:45:00',
        dataLancamento: DateTime(2026, 12, 11),
        textoConfirmacao: 'Conferência fictícia do estado do equipamento',
        confirmacaoFinal: i.isOdd ? 'SIM' : 'NAO',
        sTrabRestante: i.isOdd ? 'NAO' : 'SIM',
        tipoAtividade: 'HCOOM',
        status: const ['SAP_OK', 'SAP_W', 'SAP_E'][(i - 1) % 3],
      ),
  ];

  List<Confirmacao> _filter(String? search) {
    if (search == null || search.isEmpty) return _records;
    return _records
        .where(
          (element) =>
              (element.ordem ?? '').contains(search) ||
              (element.nPessoal ?? '').contains(search) ||
              (element.nomes ?? '').contains(search),
        )
        .toList();
  }

  @override
  Future<List<Confirmacao>> list({
    String? search,
    Map<String, dynamic>? filters,
    int page = 0,
    int pageSize = 50,
  }) async {
    final filtered = _filter(search);
    return filtered.skip(page * pageSize).take(pageSize).toList();
  }

  @override
  Future<int> count({
    String? search,
    Map<String, dynamic>? filters,
  }) async {
    return _filter(search).length;
  }

  @override
  Future<Map<String, dynamic>> listWithCount({
    String? search,
    Map<String, dynamic>? filters,
    int page = 0,
    int pageSize = 50,
  }) async {
    listWithCountCalls++;
    lastSearch = search;
    lastPage = page;
    final filtered = _filter(search);
    return <String, dynamic>{
      'items': filtered.skip(page * pageSize).take(pageSize).toList(),
      'total': filtered.length,
    };
  }

  @override
  Future<Confirmacao> create(Map<String, dynamic> payload) async {
    throw UnimplementedError('Gravação real bloqueada no teste offline');
  }

  @override
  Future<Confirmacao> update(String id, Map<String, dynamic> payload) async {
    throw UnimplementedError('Gravação real bloqueada no teste offline');
  }

  @override
  Future<void> delete(String id) async {
    deleteCalls++;
    _records.removeWhere((item) => item.id == id);
  }

  @override
  Future<List<String>> getDistinctValues(String column) async => const [];
}

class _Iw41FixtureSapService implements ConfirmacaoSapService {
  @override
  Future<List<String>> getDistinctValues(String column) async => const [];

  @override
  Future<int> count({String? search, Map<String, dynamic>? filters}) async => 0;

  @override
  Future<({List<ConfirmacaoSap> itens, int total})> getPagina({
    String? search,
    Map<String, dynamic>? filters,
    int page = 0,
    int pageSize = 50,
  }) async {
    final itens = await list(
      search: search,
      filters: filters,
      page: page,
      pageSize: pageSize,
    );
    final total = await count(search: search, filters: filters);
    return (itens: itens, total: total);
  }

  @override
  Future<List<ConfirmacaoSap>> list({
    String? search,
    Map<String, dynamic>? filters,
    int page = 0,
    int pageSize = 50,
  }) async => const [];
}
