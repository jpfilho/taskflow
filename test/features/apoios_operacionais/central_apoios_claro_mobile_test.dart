import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:task2026/design_system/taskflow_design_system.dart';
import 'package:task2026/features/apoios_operacionais/presentation/task_apoio_ui_controller.dart';
import 'package:task2026/features/apoios_operacionais/presentation/views/central_apoios_view.dart';
import 'package:task2026/services/theme_service.dart';

Widget _wrapCentral(
  Widget child, {
  ThemeData? theme,
  required Size size,
  double textScale = 1.6,
}) {
  return MaterialApp(
    theme: theme ?? TaskFlowTheme.light(),
    home: MediaQuery(
      data: MediaQueryData(
        size: size,
        textScaler: TextScaler.linear(textScale),
      ),
      child: Scaffold(body: child),
    ),
  );
}

void _configureViewport(WidgetTester tester, Size size) {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
}

void main() {
  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await ThemeService.saveTheme(AppTheme.light);
  });

  tearDown(() async {
    await ThemeService.saveTheme(AppTheme.light);
  });

  group('CentralApoiosView — Claro estreito (UI-APOIO-001)', () {
    testWidgets(
      '360x800 com TextScaler 1.6 e edição preserva acesso ao primeiro cartão, busca, filtros, indicadores e abas',
      (tester) async {
        _configureViewport(tester, const Size(360, 800));

        final ctrl = TaskApoioUiController();
        await ctrl.ativarModoDemonstracaoDev();

        await tester.pumpWidget(
          _wrapCentral(
            CentralApoiosView(
              controller: ctrl,
              usuarioAtualId: 'demo-user-frota',
              usuarioAtualNome: 'Gestor Frota',
              divisaoAtualId: 'demo-div-frota',
              podeEditar: true,
            ),
            size: const Size(360, 800),
          ),
        );
        await tester.pumpAndSettle();

        expect(tester.takeException(), isNull);
        expect(find.text('Central de Apoios Operacionais'), findsOneWidget);
        expect(find.byTooltip('Atualizar'), findsOneWidget);
        expect(find.text('Nova solicitação'), findsOneWidget);

        // Indicadores iniciam recolhidos no Claro estreito para preservar altura dos cartões
        expect(find.text('Mostrar indicadores do período'), findsOneWidget);
        expect(find.text('Essenciais em risco'), findsNothing);

        // Busca com label legível e controle de filtros acessível
        expect(find.text('Buscar apoio'), findsOneWidget);
        expect(find.text('Filtros'), findsOneWidget);

        // Primeiro cartão visível e acessível acima da paginação sem rolagem prévia
        final firstCard = find.byType(TFCard).first;
        final pagination = find.textContaining('registro(s)');
        expect(firstCard, findsOneWidget);
        final cardRect = tester.getRect(firstCard);
        final paginationRect = tester.getRect(pagination);
        expect(cardRect.top, greaterThanOrEqualTo(0));
        expect(cardRect.top, lessThan(paginationRect.top));
        expect(paginationRect.top - cardRect.top, greaterThanOrEqualTo(120));

        // No Claro estreito o título aproveita a largura do cartão e o status fica abaixo
        final titleRect = tester.getRect(
          find.text('[DEMONSTRAÇÃO] Trator para roço de faixa'),
        );
        final statusRect = tester.getRect(
          find.text('Parcialmente programado'),
        );
        expect(statusRect.top, greaterThanOrEqualTo(titleRect.bottom));
        expect(titleRect.width, greaterThan(cardRect.width * 0.7));

        // Acesso ao primeiro cartão abre detalhamento em bottom sheet
        await tester.tap(
          find.text('[DEMONSTRAÇÃO] Trator para roço de faixa'),
        );
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        expect(find.text('Detalhamento do Apoio'), findsOneWidget);
        expect(find.text('Parcialmente programado'), findsWidgets);
        await tester.tap(find.byIcon(Icons.close));
        await tester.pumpAndSettle();
        expect(find.text('Detalhamento do Apoio'), findsNothing);

        // Indicadores expansíveis mantêm cartões acessíveis sem overflow
        await tester.tap(find.text('Mostrar indicadores do período'));
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        expect(find.text('Indicadores do período'), findsOneWidget);
        expect(find.text('Aguardando resposta'), findsOneWidget);
        expect(find.text('Essenciais em risco'), findsOneWidget);
        expect(
          tester.getRect(find.byType(TFCard).first).top,
          lessThan(tester.getRect(find.textContaining('registro(s)')).top),
        );
        await tester.tap(find.text('Indicadores do período'));
        await tester.pumpAndSettle();
        expect(find.text('Mostrar indicadores do período'), findsOneWidget);

        // Consulta textual, estado dos filtros e ação de edição no cartão filtrado
        await tester.enterText(find.byType(TextField).first, 'Prancha');
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        expect(find.text('[DEMONSTRAÇÃO] Prancha transporte'), findsOneWidget);
        expect(find.text('Filtros (1)'), findsOneWidget);
        expect(find.text('Limpar'), findsOneWidget);

        final analisarBtn = find.text('Analisar').first;
        await tester.ensureVisible(analisarBtn);
        await tester.pumpAndSettle();
        await tester.tap(analisarBtn);
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        expect(find.text('Aceitar / Decidir'), findsWidgets);

        await tester.tap(find.text('Limpar'));
        await tester.pumpAndSettle();
        expect(find.text('Filtros'), findsOneWidget);
        expect(find.text('Limpar'), findsNothing);

        // Acesso aos filtros avançados com atualização de estado
        await tester.tap(find.text('Filtros'));
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        expect(find.text('Filtros avançados'), findsOneWidget);

        final incluirAnt = find.text('Incluir pendências anteriores');
        await tester.ensureVisible(incluirAnt);
        await tester.pumpAndSettle();
        await tester.tap(incluirAnt);
        await tester.pumpAndSettle();
        await tester.tap(find.text('Aplicar filtros'));
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        expect(find.text('Filtros (1)'), findsOneWidget);
        expect(find.text('Inclui anteriores'), findsOneWidget);

        await tester.tap(find.text('Limpar'));
        await tester.pumpAndSettle();
        expect(find.text('Filtros'), findsOneWidget);

        // Alternância de abas navegável sob escala 1.6
        final tabProgramados = find.textContaining('Programados (');
        await tester.ensureVisible(tabProgramados);
        await tester.pumpAndSettle();
        await tester.tap(tabProgramados);
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        expect(find.text('5 registro(s) • Pág. 1/1'), findsOneWidget);
        expect(
          find.text('[DEMONSTRAÇÃO] Caminhão Munck com operador'),
          findsOneWidget,
        );
      },
    );

    testWidgets(
      '390x844 com TextScaler 1.6 e somente leitura preserva permissões, busca, abas e acesso ao primeiro cartão',
      (tester) async {
        _configureViewport(tester, const Size(390, 844));

        final ctrl = TaskApoioUiController();
        await ctrl.ativarModoDemonstracaoDev();

        await tester.pumpWidget(
          _wrapCentral(
            CentralApoiosView(
              controller: ctrl,
              usuarioAtualId: 'demo-user-frota',
              usuarioAtualNome: 'Consulta Frota',
              divisaoAtualId: 'demo-div-frota',
              podeEditar: false,
            ),
            size: const Size(390, 844),
          ),
        );
        await tester.pumpAndSettle();

        expect(tester.takeException(), isNull);
        expect(find.text('Nova solicitação'), findsNothing);
        expect(find.text('Analisar'), findsNothing);
        expect(find.text('Aceitar / Decidir'), findsNothing);
        expect(find.text('Consultar'), findsWidgets);
        expect(find.text('Buscar apoio'), findsOneWidget);
        expect(find.text('Mostrar indicadores do período'), findsOneWidget);

        final cardRect = tester.getRect(find.byType(TFCard).first);
        final paginationRect =
            tester.getRect(find.textContaining('registro(s)'));
        expect(cardRect.top, lessThan(paginationRect.top));
        expect(paginationRect.top - cardRect.top, greaterThanOrEqualTo(150));

        // Consulta textual mantém somente ação de consulta
        await tester.enterText(find.byType(TextField).first, 'Prancha');
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        expect(find.text('[DEMONSTRAÇÃO] Prancha transporte'), findsOneWidget);
        expect(find.text('Analisar'), findsNothing);
        expect(find.text('Consultar'), findsOneWidget);

        // Acesso ao cartão filtrado abre detalhamento
        await tester.tap(find.text('[DEMONSTRAÇÃO] Prancha transporte'));
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        expect(find.text('Detalhamento do Apoio'), findsOneWidget);
        await tester.tap(find.byIcon(Icons.close));
        await tester.pumpAndSettle();

        await tester.tap(find.text('Limpar'));
        await tester.pumpAndSettle();

        final tabPendencias = find.textContaining('Pendências e riscos (');
        await tester.ensureVisible(tabPendencias);
        await tester.pumpAndSettle();
        await tester.tap(tabPendencias);
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        expect(find.byType(TFCard), findsWidgets);
      },
    );

    testWidgets(
      '360x800 com TextScaler 1.6 preserva banner de backend protegido e ativação do modo demonstração',
      (tester) async {
        _configureViewport(tester, const Size(360, 800));

        final ctrl = TaskApoioUiController();

        await tester.pumpWidget(
          _wrapCentral(
            CentralApoiosView(
              controller: ctrl,
              usuarioAtualId: 'demo-user-frota',
              divisaoAtualId: 'demo-div-frota',
            ),
            size: const Size(360, 800),
          ),
        );
        await tester.pumpAndSettle();

        expect(tester.takeException(), isNull);
        expect(
          find.textContaining('Apoios Operacionais protegidos'),
          findsOneWidget,
        );
        expect(find.text('Autenticar nos Apoios'), findsOneWidget);
        expect(find.text('Ativar Modo Demonstração (DEV)'), findsOneWidget);

        await tester.tap(find.text('Ativar Modo Demonstração (DEV)'));
        await tester.pumpAndSettle();

        expect(tester.takeException(), isNull);
        expect(find.textContaining('MODO DEMONSTRAÇÃO (DEV)'), findsOneWidget);
        expect(find.byType(TFCard), findsWidgets);
      },
    );

    testWidgets(
      'Mantém apresentação padrão inalterada em Escuro, AXIA e Desktop Claro',
      (tester) async {
        final ctrl = TaskApoioUiController();
        await ctrl.ativarModoDemonstracaoDev();

        // Escuro estreito
        _configureViewport(tester, const Size(390, 844));
        await ThemeService.saveTheme(AppTheme.dark);
        await tester.pumpWidget(
          _wrapCentral(
            CentralApoiosView(
              key: const ValueKey('dark-narrow'),
              controller: ctrl,
              usuarioAtualId: 'demo-user-frota',
              divisaoAtualId: 'demo-div-frota',
            ),
            theme: TaskFlowTheme.dark(),
            size: const Size(390, 844),
            textScale: 1.0,
          ),
        );
        await tester.pumpAndSettle();
        expect(find.text('Indicadores do período'), findsOneWidget);
        expect(find.text('Filtros avançados'), findsOneWidget);
        expect(find.text('Atualizar'), findsOneWidget);
        expect(find.text('Buscar apoio'), findsNothing);

        // AXIA estreito
        await ThemeService.saveTheme(AppTheme.axia);
        await tester.pumpWidget(
          _wrapCentral(
            CentralApoiosView(
              key: const ValueKey('axia-narrow'),
              controller: ctrl,
              usuarioAtualId: 'demo-user-frota',
              divisaoAtualId: 'demo-div-frota',
            ),
            theme: TaskFlowTheme.axia(),
            size: const Size(390, 844),
            textScale: 1.0,
          ),
        );
        await tester.pumpAndSettle();
        expect(find.text('Indicadores do período'), findsOneWidget);
        expect(find.text('Filtros avançados'), findsOneWidget);
        expect(find.text('Atualizar'), findsOneWidget);
        expect(find.text('Buscar apoio'), findsNothing);

        // Desktop Claro
        tester.view.physicalSize = const Size(1280, 840);
        await ThemeService.saveTheme(AppTheme.light);
        await tester.pumpWidget(
          _wrapCentral(
            CentralApoiosView(
              key: const ValueKey('light-desktop'),
              controller: ctrl,
              usuarioAtualId: 'demo-user-frota',
              divisaoAtualId: 'demo-div-frota',
            ),
            theme: TaskFlowTheme.light(),
            size: const Size(1280, 840),
            textScale: 1.0,
          ),
        );
        await tester.pumpAndSettle();
        expect(find.text('Indicadores do período'), findsOneWidget);
        expect(find.text('Filtros avançados'), findsOneWidget);
        expect(find.text('Buscar apoio'), findsNothing);
      },
    );
  });
}
