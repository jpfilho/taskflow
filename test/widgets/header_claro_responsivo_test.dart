import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:task2026/design_system/taskflow_design_system.dart';
import 'package:task2026/models/segmento.dart';
import 'package:task2026/widgets/gantt_chart.dart';
import 'package:task2026/widgets/header_bar.dart';

typedef _ViewportCase = ({
  String id,
  double width,
  double height,
  double textScale,
});

const List<_ViewportCase> _claroViewports = [
  (id: '320x640 @ 200%', width: 320.0, height: 640.0, textScale: 2.0),
  (id: '360x800 @ 160%', width: 360.0, height: 800.0, textScale: 1.6),
  (id: '768x900 @ 160%', width: 768.0, height: 900.0, textScale: 1.6),
  (id: '1440x900 @ 100%', width: 1440.0, height: 900.0, textScale: 1.0),
];

Widget _buildHarness({
  required ThemeData theme,
  required double textScale,
  required Widget header,
}) {
  return MaterialApp(
    theme: theme,
    debugShowCheckedModeBanner: false,
    builder: (context, child) => MediaQuery(
      data: MediaQuery.of(context).copyWith(
        textScaler: TextScaler.linear(textScale),
      ),
      child: child!,
    ),
    home: Scaffold(
      body: Column(
        children: [header],
      ),
    ),
  );
}

void main() {
  group('HeaderBar · teclado no desktop fora de Atividades', () {
    setUpAll(() async {
      if (!kIsWeb) return;
      SharedPreferences.setMockInitialValues({});
      await Supabase.initialize(
        url: 'http://127.0.0.1:9',
        anonKey: 'fixture-cabecalho-teclado',
        authOptions: const FlutterAuthClientOptions(
          autoRefreshToken: false,
          detectSessionInUri: false,
          localStorage: EmptyLocalStorage(),
        ),
      );
    });
    for (final canEdit in [true, false]) {
      testWidgets('Tab após a busca indica Período e ${canEdit ? 'Criar' : 'Chat'}', (
        tester,
      ) async {
        SharedPreferences.setMockInitialValues({});
        tester.view.devicePixelRatio = 1;
        tester.view.physicalSize = const Size(1920, 1080);
        addTearDown(tester.view.reset);
        await tester.pumpWidget(
          _buildHarness(
            theme: TaskFlowTheme.light(),
            textScale: 1,
            header: HeaderBar(
              startDate: DateTime(2026, 6),
              endDate: DateTime(2026, 6, 30),
              onDateRangeChanged: (_, _) {},
              onCreate: () {},
              onEdit: () {},
              onDelete: () {},
              onSearch: (_) {},
              onChat: () {},
              isAtividadesScreen: false,
              canEditTasks: canEdit,
            ),
          ),
        );
        await tester.pumpAndSettle();
        final erroNaMontagem = tester.takeException();
        if (erroNaMontagem != null) {
          debugPrint('Falha ao montar cabeçalho de teste: $erroNaMontagem');
        }
        expect(erroNaMontagem, isNull);

        bool focoEm(Finder finder) {
          final alvo = finder.evaluate().single;
          var dentro = false;
          FocusManager.instance.primaryFocus?.context?.visitAncestorElements(
            (element) {
              dentro = element == alvo;
              return !dentro;
            },
          );
          return dentro;
        }

        final periodo = find.ancestor(
          of: find.text('01/06/26 a 30/06/26'),
          matching: find.byType(InkWell),
        );
        final comando = find.ancestor(
          of: find.byIcon(canEdit ? Icons.add_circle_outline : Icons.chat),
          matching: find.byType(IconButton),
        );
        await tester.tap(find.byType(TextField));
        await tester.pump();
        await tester.sendKeyEvent(LogicalKeyboardKey.tab);
        await tester.pumpAndSettle();
        debugPrint('Primeiro Tab: ${FocusManager.instance.primaryFocus}');
        expect(focoEm(periodo), isTrue);

        final indicadoresPeriodo = find.descendant(
          of: periodo,
          matching: find.byWidgetPredicate(
            (widget) =>
                widget is Container && widget.foregroundDecoration is BoxDecoration,
          ),
        );
        await tester.sendKeyEvent(LogicalKeyboardKey.tab);
        await tester.pumpAndSettle();
        debugPrint('Segundo Tab: ${FocusManager.instance.primaryFocus}');
        expect(focoEm(comando), isTrue);
        final lado = tester.widget<IconButton>(comando).style?.side?.resolve({
          WidgetState.focused,
        });
        expect(lado?.width, 2);

        await tester.sendKeyDownEvent(LogicalKeyboardKey.shiftLeft);
        await tester.sendKeyEvent(LogicalKeyboardKey.tab);
        await tester.sendKeyUpEvent(LogicalKeyboardKey.shiftLeft);
        await tester.pumpAndSettle();
        expect(focoEm(periodo), isTrue);
        final indicador = tester.widget<Container>(indicadoresPeriodo);
        final decoracao = indicador.foregroundDecoration as BoxDecoration;
        final contorno = decoracao.border! as Border;
        expect(contorno.top.width, 2);
        expect(1.05 / (contorno.top.color.computeLuminance() + 0.05), greaterThan(3));
      }, skip: !kIsWeb);
    }
  });

  group('HeaderBar · Tema Claro · Fluxo de Atividades (UI-AUTH-002)', () {
    for (final viewport in _claroViewports) {
      for (final canEditTasks in [true, false]) {
        final permLabel = canEditTasks ? 'com edição' : 'sem edição';
        testWidgets(
          '${viewport.id} · $permLabel · sem overflow e rotas/sinalização acessíveis',
          (tester) async {
            tester.view.devicePixelRatio = 1.0;
            tester.view.physicalSize = Size(viewport.width, viewport.height);
            addTearDown(tester.view.reset);

            final overflows = <String>[];
            final calls = <String>[];
            final previousOnError = FlutterError.onError;
            FlutterError.onError = (details) {
              final message = details.exceptionAsString();
              if (message.startsWith('A RenderFlex overflowed')) {
                overflows.add(message.split('\n').first);
              } else {
                previousOnError?.call(details);
              }
            };

            final isMobile = viewport.width < 600;
            try {
              await tester.pumpWidget(
                _buildHarness(
                  theme: TaskFlowTheme.light(),
                  textScale: viewport.textScale,
                  header: HeaderBarLightAtividadesLayout(
                    isMobile: isMobile,
                    userName: 'Operador Teste',
                    title: 'Programação Mensal: REG.DIV',
                    startDate: DateTime(2026, 12, 14),
                    endDate: DateTime(2027, 1, 15),
                    onDateRangeChanged: (_, _) => calls.add('período'),
                    onCreate: () => calls.add('criar'),
                    onMenuPressed: () => calls.add('menu'),
                    onChat: () => calls.add('chat'),
                    onLogout: () => calls.add('sair'),
                    onConfig: () => calls.add('configurações'),
                    onClearConflictFilter: () => calls.add('filtro'),
                    onToggleGantt: () => calls.add('gantt'),
                    onGanttScaleChanged: (_) => calls.add('escala'),
                    onViewModeChanged: (mode) => calls.add('modo:$mode'),
                    onRefreshAtividades: () async {
                      calls.add('atualizar');
                    },
                    onOpenCommunity: () => calls.add('comunidade'),
                    onInstallMobile: () => calls.add('instalar'),
                    currentViewMode: 'split',
                    showGantt: true,
                    ganttScale: GanttScale.daily,
                    canEditTasks: canEditTasks,
                    isConflictFilterActive: true,
                    unreadChatCount: 19,
                    syncStatusWidget: const SizedBox.shrink(),
                    notificationsButton: IconButton(
                      tooltip: 'Notificações',
                      icon: const Icon(Icons.notifications_outlined),
                      onPressed: () => calls.add('notificações'),
                    ),
                  ),
                ),
              );
              await tester.pumpAndSettle();

              expect(
                overflows,
                isEmpty,
                reason: 'Não deve haver overflow em ${viewport.id} ($permLabel)',
              );

              // Preserva fundo navy do tema Claro.
              final headerMaterial = tester.widget<Material>(
                find
                    .descendant(
                      of: find.byType(HeaderBarLightAtividadesLayout),
                      matching: find.byType(Material),
                    )
                    .first,
              );
              expect(headerMaterial.color, const Color(0xFF1E3A5F));

              // Sinalização de chat não lido visível.
              expect(find.text('19'), findsOneWidget);

              // Chat e Notificações sempre acessíveis na abertura.
              final chatFinder = find.byTooltip('Chat').hitTestable();
              final notifFinder = find.byTooltip('Notificações').hitTestable();
              expect(chatFinder, findsOneWidget);
              expect(notifFinder, findsOneWidget);

              await tester.tap(chatFinder);
              await tester.tap(notifFinder);
              await tester.pumpAndSettle();
              expect(calls, containsAll(['chat', 'notificações']));

              if (isMobile) {
                final menuFinder =
                    find.byTooltip('Menu do Sistema').hitTestable();
                expect(menuFinder, findsOneWidget);
                await tester.tap(menuFinder);
                await tester.pumpAndSettle();
                expect(calls, contains('menu'));

                if (canEditTasks) {
                  final createFinder =
                      find.byTooltip('Criar Tarefa').hitTestable();
                  final configFinder =
                      find.byTooltip('Configurações').hitTestable();
                  expect(createFinder, findsOneWidget);
                  expect(configFinder, findsOneWidget);

                  await tester.tap(createFinder);
                  await tester.tap(configFinder);
                  await tester.pumpAndSettle();
                  expect(calls, containsAll(['criar', 'configurações']));
                } else {
                  expect(find.byTooltip('Criar Tarefa'), findsNothing);
                  expect(find.byTooltip('Configurações'), findsNothing);
                }

                // Gesto horizontal de 275 px na faixa contextual mantém Chat clicável.
                final scroll = find.byType(SingleChildScrollView).first;
                await tester.drag(scroll, const Offset(-275, 0));
                await tester.pumpAndSettle();
                expect(find.byTooltip('Chat').hitTestable(), findsOneWidget);
              } else {
                // Desktop/tablet: Limpar Filtro, Tutoriais/Comunidade e Instalar no Celular acessíveis.
                final clearFilterFinder =
                    find.text('Limpar Filtro').hitTestable();
                expect(clearFilterFinder, findsOneWidget);
                await tester.tap(clearFilterFinder);
                await tester.pumpAndSettle();
                expect(calls, contains('filtro'));

                final communityFinder = find
                    .byKey(const ValueKey('header_viva_engage_tutorials_pill'))
                    .hitTestable();
                expect(communityFinder, findsOneWidget);
                expect(find.text('NOVO'), findsOneWidget);
                if (viewport.width >= 920) {
                  expect(find.text('Tutoriais'), findsOneWidget);
                }
                await tester.tap(communityFinder);
                await tester.pumpAndSettle();
                expect(calls, contains('comunidade'));

                expect(
                  find
                      .byTooltip('Instalar no Celular (QR Codes Android e iOS)')
                      .hitTestable(),
                  findsOneWidget,
                );

                if (canEditTasks) {
                  final createFinder = find.byTooltip('Criar').hitTestable();
                  expect(createFinder, findsOneWidget);
                  await tester.tap(createFinder);
                  await tester.pumpAndSettle();
                  expect(calls, contains('criar'));

                  final configFinder =
                      find.byTooltip('Configurações').hitTestable();
                  expect(configFinder, findsOneWidget);
                  await tester.tap(configFinder);
                  await tester.pumpAndSettle();
                  expect(calls, contains('configurações'));
                } else {
                  final createFinder = find.byTooltip('Criar');
                  expect(createFinder, findsOneWidget);
                  final createButton = tester.widget<IconButton>(
                    find.ancestor(
                      of: find.byIcon(Icons.add_circle_outline),
                      matching: find.byType(IconButton),
                    ),
                  );
                  expect(createButton.onPressed, isNull);
                  await tester.tap(createFinder, warnIfMissed: false);
                  await tester.pumpAndSettle();
                  expect(calls, isNot(contains('criar')));
                  expect(find.byTooltip('Configurações'), findsNothing);
                }

                if (viewport.width == 1440.0 && viewport.textScale == 1.0) {
                  // Densidade desktop de linha única preservada (60 px).
                  expect(
                    tester
                        .getSize(find.byType(HeaderBarLightAtividadesLayout))
                        .height,
                    60.0,
                  );
                  for (final tooltip in const [
                    'Tabela/Gantt',
                    'Planner',
                    'Calendário',
                    'Feed',
                    'Dashboard',
                    'Relatório de Impressão',
                  ]) {
                    expect(find.byTooltip(tooltip).hitTestable(), findsOneWidget);
                  }
                }
              }

              expect(overflows, isEmpty);
            } finally {
              FlutterError.onError = previousOnError;
            }
          },
        );
      }
    }

    testWidgets(
      '768x900 @ 160% · menu rotulado de modos, escala Gantt, atualizar, período e conta',
      (tester) async {
        tester.view.devicePixelRatio = 1.0;
        tester.view.physicalSize = const Size(768, 900);
        addTearDown(tester.view.reset);

        final overflows = <String>[];
        final previousOnError = FlutterError.onError;
        FlutterError.onError = (details) {
          final message = details.exceptionAsString();
          if (message.startsWith('A RenderFlex overflowed')) {
            overflows.add(message.split('\n').first);
          } else {
            previousOnError?.call(details);
          }
        };

        String? selectedMode;
        GanttScale? selectedScale;
        var ganttToggled = false;
        var refreshed = false;
        var loggedOut = false;

        try {
          await tester.pumpWidget(
            _buildHarness(
              theme: TaskFlowTheme.light(),
              textScale: 1.6,
              header: HeaderBarLightAtividadesLayout(
                isMobile: false,
                startDate: DateTime(2026, 12, 14),
                endDate: DateTime(2027, 1, 15),
                onDateRangeChanged: (_, _) {},
                onCreate: () {},
                onChat: () {},
                onLogout: () => loggedOut = true,
                onConfig: () {},
                onToggleGantt: () => ganttToggled = true,
                onGanttScaleChanged: (scale) => selectedScale = scale,
                onViewModeChanged: (mode) => selectedMode = mode,
                onRefreshAtividades: () async {
                  refreshed = true;
                },
                currentViewMode: 'split',
                showGantt: true,
                ganttScale: GanttScale.hourly,
                canEditTasks: true,
                isConflictFilterActive: true,
                onClearConflictFilter: () {},
                unreadChatCount: 120,
                syncStatusWidget: const SizedBox.shrink(),
                notificationsButton: IconButton(
                  tooltip: 'Notificações',
                  icon: const Icon(Icons.notifications_outlined),
                  onPressed: () {},
                ),
              ),
            ),
          );
          await tester.pumpAndSettle();

          expect(overflows, isEmpty);
          expect(find.text('99+'), findsOneWidget);
          // Escala hourly cai para Diário no cabeçalho.
          expect(find.text('Diário'), findsOneWidget);

          // Menu rotulado de visualização com todos os 6 destinos.
          await tester.tap(find.byTooltip('Modo de visualização').hitTestable());
          await tester.pumpAndSettle();
          expect(find.text('Tabela/Gantt'), findsAtLeastNWidgets(1));
          expect(find.text('Planner'), findsOneWidget);
          expect(find.text('Calendário'), findsOneWidget);
          expect(find.text('Feed'), findsOneWidget);
          expect(find.text('Dashboard'), findsOneWidget);
          expect(find.text('Relatório de Impressão'), findsOneWidget);
          await tester.tap(find.text('Planner'));
          await tester.pumpAndSettle();
          expect(selectedMode, 'planner');

          // Atualizar dados e alternar Gantt.
          await tester.tap(find.byTooltip('Atualizar dados').hitTestable());
          await tester.tap(find.byTooltip('Ocultar Gantt').hitTestable());
          await tester.pumpAndSettle();
          expect(refreshed, isTrue);
          expect(ganttToggled, isTrue);

          // Troca de escala do Gantt.
          await tester.tap(find.byType(DropdownButton<GanttScale>));
          await tester.pumpAndSettle();
          await tester.tap(find.text('Semanal').last);
          await tester.pumpAndSettle();
          expect(selectedScale, GanttScale.weekly);

          // Menu da conta (Meu Perfil e Sair sem acionar backend).
          await tester.tap(find.byTooltip('Conta do usuário').hitTestable());
          await tester.pumpAndSettle();
          expect(find.text('Meu Perfil'), findsOneWidget);
          expect(find.text('Sair'), findsOneWidget);
          await tester.tap(find.text('Sair'));
          await tester.pumpAndSettle();
          expect(loggedOut, isTrue);

          // Período formatado visível e clicável na barra compacta.
          expect(find.text('14/12/26 a 15/01/27'), findsOneWidget);
          expect(
            find.byTooltip('Selecionar período').hitTestable(),
            findsOneWidget,
          );
          expect(overflows, isEmpty);
        } finally {
          FlutterError.onError = previousOnError;
        }
      },
    );

    testWidgets(
      '1440x900 @ 100% · busca, indicador de atualização, período e slot de sincronização local',
      (tester) async {
        tester.view.devicePixelRatio = 1.0;
        tester.view.physicalSize = const Size(1440, 900);
        addTearDown(tester.view.reset);

        final overflows = <String>[];
        final previousOnError = FlutterError.onError;
        FlutterError.onError = (details) {
          final message = details.exceptionAsString();
          if (message.startsWith('A RenderFlex overflowed')) {
            overflows.add(message.split('\n').first);
          } else {
            previousOnError?.call(details);
          }
        };

        const customNavy = Color(0xFF16324F);
        String? searched;
        DateTimeRange? selectedRange;

        try {
          await tester.pumpWidget(
            _buildHarness(
              theme: TaskFlowTheme.light(),
              textScale: 1.0,
              header: HeaderBarLightAtividadesLayout(
                backgroundColor: customNavy,
                isMobile: false,
                startDate: DateTime(2026, 12, 14),
                endDate: DateTime(2027, 1, 15),
                onDateRangeChanged: (start, end) {
                  selectedRange = DateTimeRange(start: start, end: end);
                },
                onCreate: () {},
                onSearch: (q) => searched = q,
                onChat: () {},
                onConfig: () {},
                onToggleGantt: () {},
                onGanttScaleChanged: (_) {},
                onViewModeChanged: (_) {},
                onRefreshAtividades: () async {},
                isAtividadesRefreshing: true,
                currentViewMode: 'split',
                showGantt: true,
                ganttScale: GanttScale.daily,
                canEditTasks: true,
                isConflictFilterActive: true,
                onClearConflictFilter: () {},
                unreadChatCount: 0,
                syncStatusWidget: const Chip(
                  label: Text('Offline', style: TextStyle(fontSize: 11)),
                  visualDensity: VisualDensity.compact,
                ),
                notificationsButton: IconButton(
                  tooltip: 'Notificações',
                  icon: const Icon(Icons.notifications_outlined),
                  onPressed: () {},
                ),
              ),
            ),
          );
          // CircularProgressIndicator anima continuamente: usar pump() em vez de pumpAndSettle().
          await tester.pump();
          await tester.pump(const Duration(milliseconds: 50));

          expect(overflows, isEmpty);
          expect(find.byType(CircularProgressIndicator), findsOneWidget);
          expect(find.byTooltip('Atualizar dados'), findsOneWidget);
          expect(find.text('Offline'), findsOneWidget);
          expect(find.text('Limpar Filtro').hitTestable(), findsOneWidget);
          expect(find.byTooltip('Criar').hitTestable(), findsOneWidget);
          expect(find.byTooltip('Chat').hitTestable(), findsOneWidget);
          expect(find.byTooltip('Notificações').hitTestable(), findsOneWidget);
          expect(find.byTooltip('Configurações').hitTestable(), findsOneWidget);

          await tester.enterText(find.byType(TextField), 'subestação');
          await tester.pump();
          expect(searched, 'subestação');

          final headerMaterial = tester.widget<Material>(
            find
                .descendant(
                  of: find.byType(HeaderBarLightAtividadesLayout),
                  matching: find.byType(Material),
                )
                .first,
          );
          expect(headerMaterial.color, customNavy);

          // Seletor de período aciona onDateRangeChanged.
          await tester.tap(find.byTooltip('Selecionar período').hitTestable());
          await tester.pump();
          await tester.pump(const Duration(milliseconds: 250));
          final shortcut = find.text('Este mês');
          if (shortcut.evaluate().isNotEmpty) {
            await tester.tap(shortcut);
            await tester.pump();
            await tester.pump(const Duration(milliseconds: 250));
          }
          expect(selectedRange, isNotNull);
        } finally {
          FlutterError.onError = previousOnError;
        }
      },
    );
  });

  group('HeaderBar · Predicado de roteamento Claro vs demais temas e telas', () {
    testWidgets(
      '320x640 @ 200% · controles contextuais mobile (conflito, atualizar, escala Gantt e conta)',
      (tester) async {
        tester.view.devicePixelRatio = 1.0;
        tester.view.physicalSize = const Size(320, 640);
        addTearDown(tester.view.reset);

        final overflows = <String>[];
        final previousOnError = FlutterError.onError;
        FlutterError.onError = (details) {
          final message = details.exceptionAsString();
          if (message.startsWith('A RenderFlex overflowed')) {
            overflows.add(message.split('\n').first);
          } else {
            previousOnError?.call(details);
          }
        };

        var cleared = false;
        var refreshed = false;
        var profileOpened = false;
        var loggedOut = false;
        GanttScale? selectedScale;

        try {
          await tester.pumpWidget(
            _buildHarness(
              theme: TaskFlowTheme.light(),
              textScale: 2.0,
              header: HeaderBarLightAtividadesLayout(
                isMobile: true,
                userName: 'Operador Teste',
                startDate: DateTime(2026, 12, 14),
                endDate: DateTime(2027, 1, 15),
                onDateRangeChanged: (_, _) {},
                onCreate: () {},
                onMenuPressed: () {},
                onChat: () {},
                onConfig: () {},
                onOpenPerfil: () => profileOpened = true,
                onLogout: () => loggedOut = true,
                onClearConflictFilter: () => cleared = true,
                onRefreshAtividades: () async {
                  refreshed = true;
                },
                showGantt: true,
                ganttScale: GanttScale.hourly,
                onGanttScaleChanged: (scale) => selectedScale = scale,
                isConflictFilterActive: true,
                unreadChatCount: 19,
                notificationsButton: IconButton(
                  tooltip: 'Notificações',
                  icon: const Icon(Icons.notifications_outlined),
                  onPressed: () {},
                ),
              ),
            ),
          );
          await tester.pumpAndSettle();

          expect(overflows, isEmpty);
          expect(find.text('14/12 - 15/01'), findsOneWidget);

          final clearFilter = find.byTooltip('Limpar Filtro');
          await tester.ensureVisible(clearFilter);
          await tester.pumpAndSettle();
          await tester.tap(clearFilter.hitTestable());
          await tester.pumpAndSettle();
          expect(cleared, isTrue);

          final refresh = find.byTooltip('Atualizar dados');
          await tester.ensureVisible(refresh);
          await tester.pumpAndSettle();
          await tester.tap(refresh.hitTestable());
          await tester.pumpAndSettle();
          expect(refreshed, isTrue);

          // Rola a faixa contextual para alcançar escala Gantt mantendo Chat acessível.
          final scaleDropdown = find.byType(DropdownButton<GanttScale>);
          await tester.ensureVisible(scaleDropdown);
          await tester.pumpAndSettle();
          expect(find.byTooltip('Chat').hitTestable(), findsOneWidget);

          await tester.tap(scaleDropdown.hitTestable());
          await tester.pumpAndSettle();
          await tester.tap(find.text('Sem').last);
          await tester.pumpAndSettle();
          expect(selectedScale, GanttScale.weekly);

          await tester.tap(find.byTooltip('Conta do usuário').hitTestable());
          await tester.pumpAndSettle();
          await tester.tap(find.text('Meu Perfil'));
          await tester.pumpAndSettle();
          expect(profileOpened, isTrue);

          await tester.tap(find.byTooltip('Conta do usuário').hitTestable());
          await tester.pumpAndSettle();
          await tester.tap(find.text('Sair'));
          await tester.pumpAndSettle();
          expect(loggedOut, isTrue);
          expect(overflows, isEmpty);
        } finally {
          FlutterError.onError = previousOnError;
        }
      },
    );

    testWidgets(
      'shouldUseLightAtividadesLayout ativa apenas no tema Claro em Atividades',
      (tester) async {
        late bool claroAtividades;
        late bool claroHoras;
        late bool claroTemaNaoSelecionado;
        late bool escuroAtividades;
        late bool axiaAtividades;

        await tester.pumpWidget(
          MaterialApp(
            theme: TaskFlowTheme.light(),
            home: Builder(
              builder: (context) {
                claroAtividades = HeaderBar.shouldUseLightAtividadesLayout(
                  context,
                  isAtividadesScreen: true,
                  isLightThemeSelected: true,
                );
                claroHoras = HeaderBar.shouldUseLightAtividadesLayout(
                  context,
                  isAtividadesScreen: false,
                  isLightThemeSelected: true,
                );
                claroTemaNaoSelecionado =
                    HeaderBar.shouldUseLightAtividadesLayout(
                      context,
                      isAtividadesScreen: true,
                      isLightThemeSelected: false,
                    );
                return const SizedBox.shrink();
              },
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(claroAtividades, isTrue);
        expect(claroHoras, isFalse);
        expect(claroTemaNaoSelecionado, isFalse);

        await tester.pumpWidget(
          MaterialApp(
            theme: TaskFlowTheme.dark(),
            home: Builder(
              builder: (context) {
                escuroAtividades = HeaderBar.shouldUseLightAtividadesLayout(
                  context,
                  isAtividadesScreen: true,
                  isLightThemeSelected: true,
                );
                return const SizedBox.shrink();
              },
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(escuroAtividades, isFalse);

        await tester.pumpWidget(
          MaterialApp(
            theme: TaskFlowTheme.axia(),
            home: Builder(
              builder: (context) {
                axiaAtividades = HeaderBar.shouldUseLightAtividadesLayout(
                  context,
                  isAtividadesScreen: true,
                  isLightThemeSelected: true,
                );
                return const SizedBox.shrink();
              },
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(axiaAtividades, isFalse);
        expect(
          HeaderBar.vivaEngageCommunityUrl,
          'https://engage.cloud.microsoft/main/org/eletrobras.com/groups/eyJfdHlwZSI6Ikdyb3VwIiwiaWQiOiIyMTA0Nzc0MDA5MDEyMjI0In0/new',
        );
      },
    );
  });

  group('HeaderBar · Seletor rápido multisseleção de Segmentos da Divisão', () {
    final segmentosFixture = <Segmento>[
      Segmento(
        id: 'seg-sub',
        segmento: 'Subestação',
        descricao: 'Manutenção de Subestações',
        cor: '#2563EB',
      ),
      Segmento(
        id: 'seg-lt',
        segmento: 'Linhas de Transmissão',
        descricao: 'Manutenção de LTs',
        cor: '#16A34A',
      ),
      Segmento(
        id: 'seg-tel',
        segmento: 'Telecomunicações',
        descricao: 'Automação e Telecom',
      ),
    ];

    testWidgets(
      'Exibe pílula após info do usuário, permite selecionar 1 ou mais segmentos, Todos/Limpar e Cancelar sem overflow',
      (tester) async {
        tester.view.devicePixelRatio = 1.0;
        tester.view.physicalSize = const Size(1920, 1080);
        addTearDown(tester.view.reset);

        final overflows = <String>[];
        final previousOnError = FlutterError.onError;
        FlutterError.onError = (details) {
          final message = details.exceptionAsString();
          if (message.startsWith('A RenderFlex overflowed')) {
            overflows.add(message.split('\n').first);
          } else {
            previousOnError?.call(details);
          }
        };

        var currentSelected = <String>{'seg-sub'};

        try {
          await tester.pumpWidget(
            StatefulBuilder(
              builder: (context, setHostState) => _buildHarness(
                theme: TaskFlowTheme.light(),
                textScale: 1.0,
                header: HeaderBarLightAtividadesLayout(
                  isMobile: false,
                  userName: 'Pereira',
                  title: 'Programação Mensal: Teresina.NEPTRFMT',
                  startDate: DateTime(2026, 12, 1),
                  endDate: DateTime(2026, 12, 31),
                  onDateRangeChanged: (_, _) {},
                  onCreate: () {},
                  onSearch: (_) {},
                  onChat: () {},
                  onConfig: () {},
                  onToggleGantt: () {},
                  onGanttScaleChanged: (_) {},
                  onViewModeChanged: (_) {},
                  onRefreshAtividades: () async {},
                  currentViewMode: 'split',
                  showGantt: true,
                  ganttScale: GanttScale.daily,
                  availableSegmentos: segmentosFixture,
                  selectedSegmentoIds: currentSelected,
                  divisaoLabel: 'NEPTRFMT',
                  onSegmentosChanged: (novos) async {
                    setHostState(() => currentSelected = novos);
                  },
                ),
              ),
            ),
          );
          await tester.pumpAndSettle();

          expect(overflows, isEmpty);
          final pillFinder = find.byKey(HeaderBar.segmentSelectorPillKey);
          expect(pillFinder, findsOneWidget);
          expect(find.text('Subestação'), findsOneWidget);

          // Garante posicionamento logo após a identificação do usuário (à esquerda da busca).
          final titleRect = tester.getRect(
            find.text('Programação Mensal: Teresina.NEPTRFMT'),
          );
          final pillRect = tester.getRect(pillFinder);
          final searchRect = tester.getRect(find.byType(TextField));
          expect(pillRect.left, greaterThanOrEqualTo(titleRect.right));
          expect(pillRect.right, lessThanOrEqualTo(searchRect.left));

          // Abre o popover e marca mais um segmento (Subestação + Linhas de Transmissão).
          await tester.tap(pillFinder);
          await tester.pumpAndSettle();
          expect(find.byKey(HeaderBar.segmentSelectorDialogKey), findsOneWidget);
          expect(find.text('Segmentos da Divisão'), findsOneWidget);
          expect(find.text('Divisão: NEPTRFMT'), findsOneWidget);

          await tester.tap(
            find.byKey(const ValueKey('header_segment_option_seg-lt')),
          );
          await tester.pumpAndSettle();
          expect(find.text('2 de 3 selecionado(s)'), findsOneWidget);

          await tester.tap(
            find.byKey(const ValueKey('header_segment_apply_button')),
          );
          await tester.pumpAndSettle();

          expect(currentSelected, equals({'seg-sub', 'seg-lt'}));
          expect(find.text('Subestação +1'), findsOneWidget);

          // Reabre, clica em Limpar e Aplicar -> volta para Todos (3).
          await tester.tap(pillFinder);
          await tester.pumpAndSettle();
          await tester.tap(
            find.byKey(const ValueKey('header_segment_clear_all')),
          );
          await tester.pumpAndSettle();
          await tester.tap(
            find.byKey(const ValueKey('header_segment_apply_button')),
          );
          await tester.pumpAndSettle();

          expect(currentSelected, isEmpty);
          expect(find.text('Segmentos: Todos (3)'), findsOneWidget);

          // Reabre, marca uma opção mas clica em Cancelar -> não altera estado.
          await tester.tap(pillFinder);
          await tester.pumpAndSettle();
          await tester.tap(
            find.byKey(const ValueKey('header_segment_option_seg-tel')),
          );
          await tester.pumpAndSettle();
          await tester.tap(
            find.byKey(const ValueKey('header_segment_cancel_button')),
          );
          await tester.pumpAndSettle();
          expect(currentSelected, isEmpty);
          expect(overflows, isEmpty);
        } finally {
          FlutterError.onError = previousOnError;
        }
      },
    );

    for (final vp in _claroViewports) {
      testWidgets(
        'Sem overflow com seletor de segmentos ativo em ${vp.id}',
        (tester) async {
          tester.view.devicePixelRatio = 1.0;
          tester.view.physicalSize = Size(vp.width, vp.height);
          addTearDown(tester.view.reset);

          final overflows = <String>[];
          final previousOnError = FlutterError.onError;
          FlutterError.onError = (details) {
            final message = details.exceptionAsString();
            if (message.startsWith('A RenderFlex overflowed')) {
              overflows.add(message.split('\n').first);
            } else {
              previousOnError?.call(details);
            }
          };

          try {
            await tester.pumpWidget(
              _buildHarness(
                theme: TaskFlowTheme.light(),
                textScale: vp.textScale,
                header: HeaderBarLightAtividadesLayout(
                  isMobile: vp.width < 600,
                  userName: 'Pereira',
                  title: 'Programação Mensal: Teresina.NEPTRFMT',
                  startDate: DateTime(2026, 12, 1),
                  endDate: DateTime(2026, 12, 31),
                  onDateRangeChanged: (_, _) {},
                  onCreate: () {},
                  onSearch: (_) {},
                  onChat: () {},
                  onConfig: () {},
                  onToggleGantt: () {},
                  onGanttScaleChanged: (_) {},
                  onViewModeChanged: (_) {},
                  onRefreshAtividades: () async {},
                  currentViewMode: 'split',
                  showGantt: true,
                  ganttScale: GanttScale.daily,
                  isConflictFilterActive: true,
                  onClearConflictFilter: () {},
                  availableSegmentos: segmentosFixture,
                  selectedSegmentoIds: const {'seg-sub', 'seg-lt'},
                  divisaoLabel: 'NEPTRFMT',
                  onSegmentosChanged: (_) async {},
                ),
              ),
            );
            await tester.pumpAndSettle();
            expect(overflows, isEmpty);
            expect(
              find.byKey(HeaderBar.segmentSelectorPillKey),
              findsOneWidget,
            );
          } finally {
            FlutterError.onError = previousOnError;
          }
        },
      );
    }
  });
}
