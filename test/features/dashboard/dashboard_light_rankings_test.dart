import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:task2026/design_system/taskflow_design_system.dart';
import 'package:task2026/services/theme_service.dart';
import 'package:task2026/widgets/dashboard.dart';

void main() {
  Future<void> pumpRankingHost(
    WidgetTester tester, {
    required ThemeData theme,
    required Size viewportSize,
    required Widget child,
    TextScaler textScaler = TextScaler.noScaling,
    double? cardWidth,
    EdgeInsets? cardPadding,
  }) async {
    tester.view.physicalSize = viewportSize;
    tester.view.devicePixelRatio = 1.0;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });

    final isMobile = viewportSize.width < 600;
    final effectivePadding =
        cardPadding ?? EdgeInsets.all(isMobile ? TFSpacing.s8 : TFSpacing.s12);
    final effectiveWidth = cardWidth ?? (isMobile ? double.infinity : 420.0);

    await tester.pumpWidget(
      MaterialApp(
        key: UniqueKey(),
        theme: theme,
        home: Builder(
          builder: (context) {
            return MediaQuery(
              data: MediaQuery.of(context).copyWith(textScaler: textScaler),
              child: Scaffold(
                body: SingleChildScrollView(
                  padding: EdgeInsets.all(
                    isMobile ? TFSpacing.s8 : TFSpacing.s16,
                  ),
                  child: Align(
                    alignment: Alignment.topLeft,
                    child: SizedBox(
                      width: effectiveWidth,
                      child: TFCard(
                        padding: effectivePadding,
                        child: child,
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
    await tester.pump();
  }

  group('DashboardTopRankingList — Tema Claro em largura estreita (390px)', () {
    const longExecutor =
        'Equipe Linha Viva Regional Norte - Manutenção Pesada';
    const longLocal = 'Subestação Tucuruí 500kV - Setor de Transformação';
    const longCoordenador = 'Maria Fernanda Albuquerque dos Santos';

    testWidgets(
      'empilha nome com quebra de linha, contagem à direita e barra abaixo a 390px sem overflow',
      (tester) async {
        await pumpRankingHost(
          tester,
          theme: ThemeService.getThemeData(AppTheme.light),
          viewportSize: const Size(390, 844),
          child: const Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              DashboardTopRankingList(
                data: {
                  longExecutor: 14,
                  'Equipe Subestação Leste': 7,
                },
                isMobile: true,
                activeTheme: AppTheme.light,
                maxItems: 5,
              ),
              SizedBox(height: TFSpacing.s12),
              DashboardTopRankingList(
                data: {
                  longLocal: 9,
                },
                isMobile: true,
                activeTheme: AppTheme.light,
                maxItems: 5,
              ),
              SizedBox(height: TFSpacing.s12),
              DashboardTopRankingList(
                data: {
                  longCoordenador: 6,
                },
                isMobile: true,
                activeTheme: AppTheme.light,
                maxItems: 8,
              ),
            ],
          ),
        );

        expect(tester.takeException(), isNull);
        expect(find.byType(Tooltip), findsNothing);

        final nameFinder = find.text(longExecutor);
        final countFinder = find.text('14');
        final firstBarFinder = find.byType(LinearProgressIndicator).first;

        final nameWidget = tester.widget<Text>(nameFinder);
        expect(nameWidget.maxLines, isNull);
        expect(nameWidget.overflow, isNull);
        expect(nameWidget.softWrap, isTrue);

        final nameRect = tester.getRect(nameFinder);
        final countRect = tester.getRect(countFinder);
        final barRect = tester.getRect(firstBarFinder);

        expect(nameRect.width, greaterThan(240));
        expect(nameRect.height, greaterThan(20));

        expect(countRect.left, greaterThanOrEqualTo(nameRect.right));
        expect((countRect.top - nameRect.top).abs(), lessThan(1.0));
        expect(countRect.right, closeTo(barRect.right, 0.5));

        expect(barRect.top, greaterThanOrEqualTo(nameRect.bottom));
        expect(barRect.top, greaterThanOrEqualTo(countRect.bottom));
        expect(barRect.left, closeTo(nameRect.left, 0.5));
        expect(barRect.width, greaterThan(300));

        expect(find.text(longLocal), findsOneWidget);
        expect(find.text(longCoordenador), findsOneWidget);
      },
    );

    testWidgets(
      'aplica ramo Claro em todas as densidades via ThemeService.getThemeData e com tokens customizados',
      (tester) async {
        for (final density in TFDensityMode.values) {
          await pumpRankingHost(
            tester,
            theme: ThemeService.getThemeData(
              AppTheme.light,
              densityMode: density,
            ),
            viewportSize: const Size(390, 844),
            child: const DashboardTopRankingList(
              data: {longExecutor: 14, 'Equipe Sul': 7},
              isMobile: true,
              activeTheme: AppTheme.light,
              maxItems: 5,
            ),
          );

          expect(tester.takeException(), isNull);
          final nameRect = tester.getRect(find.text(longExecutor));
          final countRect = tester.getRect(find.text('14'));
          final barRect = tester.getRect(
            find.byType(LinearProgressIndicator).first,
          );

          expect(nameRect.width, greaterThan(240));
          expect(countRect.right, closeTo(barRect.right, 0.5));
          expect(barRect.top, greaterThanOrEqualTo(nameRect.bottom));
        }

        final customLightTheme = TaskFlowTheme.light(
          customExtension: TaskFlowThemeExtension.light().copyWith(
            colors: TFSemanticColors.light().copyWith(
              primary: const Color(0xFF0E7490),
              background: const Color(0xFFFFFDF7),
              textPrimary: const Color(0xFF111827),
            ),
          ),
        );

        await pumpRankingHost(
          tester,
          theme: customLightTheme,
          viewportSize: const Size(390, 844),
          child: const DashboardTopRankingList(
            data: {longExecutor: 14},
            isMobile: true,
            activeTheme: AppTheme.light,
            maxItems: 5,
          ),
        );

        expect(tester.takeException(), isNull);
        final nameRect = tester.getRect(find.text(longExecutor));
        final barRect = tester.getRect(
          find.byType(LinearProgressIndicator).first,
        );
        expect(barRect.top, greaterThanOrEqualTo(nameRect.bottom));
      },
    );

    testWidgets(
      'mantém leitura legível e sem overflow com texto ampliado (1.6x e 2.0x) a 390px',
      (tester) async {
        for (final scale in [1.6, 2.0]) {
          await pumpRankingHost(
            tester,
            theme: ThemeService.getThemeData(AppTheme.light),
            viewportSize: const Size(390, 844),
            textScaler: TextScaler.linear(scale),
            child: const DashboardTopRankingList(
              data: {
                longExecutor: 128,
                longLocal: 64,
                longCoordenador: 32,
              },
              isMobile: true,
              activeTheme: AppTheme.light,
              maxItems: 5,
            ),
          );

          expect(tester.takeException(), isNull);
          expect(find.text(longExecutor), findsOneWidget);
          expect(find.text('128'), findsOneWidget);

          final nameRect = tester.getRect(find.text(longExecutor));
          final countRect = tester.getRect(find.text('128'));
          final barRect = tester.getRect(
            find.byType(LinearProgressIndicator).first,
          );

          expect(countRect.left, greaterThanOrEqualTo(nameRect.right));
          expect(countRect.right, closeTo(barRect.right, 0.5));
          expect(barRect.top, greaterThanOrEqualTo(nameRect.bottom));
          expect(barRect.top, greaterThanOrEqualTo(countRect.bottom));
        }
      },
    );
  });

  group('DashboardTopRankingList — Tema Claro em desktop (1280px)', () {
    const longExecutor =
        'Equipe Linha Viva Regional Norte - Manutenção Pesada';

    testWidgets(
      'preserva densidade e alinhamento em linha única no card de 420px e adiciona Tooltip',
      (tester) async {
        await pumpRankingHost(
          tester,
          theme: ThemeService.getThemeData(AppTheme.light),
          viewportSize: const Size(1280, 800),
          cardWidth: 420.0,
          child: const DashboardTopRankingList(
            data: {
              longExecutor: 14,
              'Equipe Sul': 7,
            },
            isMobile: false,
            activeTheme: AppTheme.light,
            maxItems: 5,
          ),
        );

        expect(tester.takeException(), isNull);

        final nameFinder = find.text(longExecutor);
        final countFinder = find.text('14');
        final barFinder = find.byType(LinearProgressIndicator).first;

        final nameWidget = tester.widget<Text>(nameFinder);
        expect(nameWidget.maxLines, equals(1));
        expect(nameWidget.overflow, equals(TextOverflow.ellipsis));

        final countWidget = tester.widget<Text>(countFinder);
        expect(countWidget.textAlign, equals(TextAlign.right));

        final nameRect = tester.getRect(nameFinder);
        final countRect = tester.getRect(countFinder);
        final barRect = tester.getRect(barFinder);

        expect(nameRect.right, lessThan(countRect.left));
        expect(countRect.right, lessThan(barRect.left));
        expect(countRect.width, closeTo(80.0, 0.5));
        expect((nameRect.center.dy - countRect.center.dy).abs(), lessThan(2.0));
        expect((countRect.center.dy - barRect.center.dy).abs(), lessThan(2.0));

        final tooltips = tester
            .widgetList<Tooltip>(find.byType(Tooltip))
            .toList();
        expect(tooltips.length, equals(2));
        expect(tooltips.first.message, equals(longExecutor));
        expect(tooltips.last.message, equals('Equipe Sul'));
      },
    );
  });

  group('DashboardTopRankingList — Isolamento de temas AXIA e Escuro', () {
    const longName = 'Equipe Linha Viva Regional Norte - Manutenção Pesada';

    testWidgets(
      'AXIA não entra no ramo Claro em 390px nem adiciona Tooltip em desktop',
      (tester) async {
        await pumpRankingHost(
          tester,
          theme: ThemeService.getThemeData(AppTheme.axia),
          viewportSize: const Size(390, 844),
          child: const DashboardTopRankingList(
            data: {longName: 14, 'Equipe Sul': 7},
            isMobile: true,
            activeTheme: AppTheme.axia,
            maxItems: 5,
          ),
        );

        expect(tester.takeException(), isNull);
        expect(find.byType(Tooltip), findsNothing);

        final nameWidget = tester.widget<Text>(find.text(longName));
        expect(nameWidget.maxLines, equals(1));
        expect(nameWidget.overflow, equals(TextOverflow.ellipsis));

        final nameRect = tester.getRect(find.text(longName));
        final countRect = tester.getRect(find.text('14'));
        final barRect = tester.getRect(
          find.byType(LinearProgressIndicator).first,
        );

        expect(nameRect.right, lessThan(countRect.left));
        expect(countRect.right, lessThan(barRect.left));
        expect(countRect.width, closeTo(80.0, 0.5));
        expect((nameRect.center.dy - countRect.center.dy).abs(), lessThan(2.0));
        expect((countRect.center.dy - barRect.center.dy).abs(), lessThan(2.0));

        await pumpRankingHost(
          tester,
          theme: ThemeService.getThemeData(AppTheme.axia),
          viewportSize: const Size(1280, 800),
          child: const DashboardTopRankingList(
            data: {longName: 14},
            isMobile: false,
            activeTheme: AppTheme.axia,
            maxItems: 5,
          ),
        );

        expect(tester.takeException(), isNull);
        expect(find.byType(Tooltip), findsNothing);
      },
    );

    testWidgets(
      'Escuro preserva layout legado em 390px e modo explícito não depende de heurística de cor',
      (tester) async {
        await pumpRankingHost(
          tester,
          theme: ThemeService.getThemeData(AppTheme.dark),
          viewportSize: const Size(390, 844),
          child: const DashboardTopRankingList(
            data: {longName: 14, 'Equipe Sul': 7},
            isMobile: true,
            activeTheme: AppTheme.dark,
            maxItems: 5,
          ),
        );

        expect(tester.takeException(), isNull);
        expect(find.byType(Tooltip), findsNothing);

        final darkNameRect = tester.getRect(find.text(longName));
        final darkCountRect = tester.getRect(find.text('14'));
        final darkBarRect = tester.getRect(
          find.byType(LinearProgressIndicator).first,
        );

        expect(darkNameRect.right, lessThan(darkCountRect.left));
        expect(darkCountRect.right, lessThan(darkBarRect.left));
        expect(darkCountRect.width, closeTo(80.0, 0.5));

        // Mesmo sob ThemeData claro, activeTheme AXIA mantém o layout legado.
        await pumpRankingHost(
          tester,
          theme: TaskFlowTheme.light(),
          viewportSize: const Size(390, 844),
          child: const DashboardTopRankingList(
            data: {longName: 14},
            isMobile: true,
            activeTheme: AppTheme.axia,
            maxItems: 5,
          ),
        );

        expect(tester.takeException(), isNull);
        expect(find.byType(Tooltip), findsNothing);
        final axiaNameRect = tester.getRect(find.text(longName));
        final axiaBarRect = tester.getRect(
          find.byType(LinearProgressIndicator).first,
        );
        expect(axiaNameRect.right, lessThan(axiaBarRect.left));
      },
    );
  });

  group('DashboardTopRankingList — Conteúdo, ordenação, empates e limites', () {
    testWidgets(
      'preserva ordenação decrescente, ordem de empates, limite maxItems=5 e normalização das barras',
      (tester) async {
        const input = <String, int>{
          'Bravo': 4,
          'Alfa': 10,
          'Delta': 7,
          'Charlie': 7,
          'Echo': 2,
          'Foxtrot': 1,
        };

        await pumpRankingHost(
          tester,
          theme: ThemeService.getThemeData(AppTheme.light),
          viewportSize: const Size(390, 844),
          child: const DashboardTopRankingList(
            data: input,
            isMobile: true,
            activeTheme: AppTheme.light,
            maxItems: 5,
          ),
        );

        expect(find.text('Alfa'), findsOneWidget);
        expect(find.text('Delta'), findsOneWidget);
        expect(find.text('Charlie'), findsOneWidget);
        expect(find.text('Bravo'), findsOneWidget);
        expect(find.text('Echo'), findsOneWidget);
        expect(find.text('Foxtrot'), findsNothing);

        expect(find.text('10'), findsOneWidget);
        expect(find.text('7'), findsNWidgets(2));
        expect(find.text('4'), findsOneWidget);
        expect(find.text('2'), findsOneWidget);
        expect(find.text('1'), findsNothing);

        final yAlfa = tester.getTopLeft(find.text('Alfa')).dy;
        final yDelta = tester.getTopLeft(find.text('Delta')).dy;
        final yCharlie = tester.getTopLeft(find.text('Charlie')).dy;
        final yBravo = tester.getTopLeft(find.text('Bravo')).dy;
        final yEcho = tester.getTopLeft(find.text('Echo')).dy;

        expect(yAlfa, lessThan(yDelta));
        expect(yDelta, lessThan(yCharlie));
        expect(yCharlie, lessThan(yBravo));
        expect(yBravo, lessThan(yEcho));

        final bars = tester
            .widgetList<LinearProgressIndicator>(
              find.byType(LinearProgressIndicator),
            )
            .toList();
        expect(bars.length, equals(5));
        expect(bars[0].value, closeTo(1.0, 0.0001));
        expect(bars[1].value, closeTo(0.7, 0.0001));
        expect(bars[2].value, closeTo(0.7, 0.0001));
        expect(bars[3].value, closeTo(0.4, 0.0001));
        expect(bars[4].value, closeTo(0.2, 0.0001));
      },
    );

    testWidgets(
      'respeita limite maxItems=8 usado em Distribuição por Coordenador',
      (tester) async {
        final coordenadores = <String, int>{
          for (var i = 1; i <= 10; i++) 'Coordenador $i': 20 - i,
        };

        await pumpRankingHost(
          tester,
          theme: ThemeService.getThemeData(AppTheme.light),
          viewportSize: const Size(390, 844),
          child: DashboardTopRankingList(
            data: coordenadores,
            isMobile: true,
            activeTheme: AppTheme.light,
            maxItems: 8,
          ),
        );

        expect(find.byType(LinearProgressIndicator), findsNWidgets(8));
        expect(find.text('Coordenador 1'), findsOneWidget);
        expect(find.text('Coordenador 8'), findsOneWidget);
        expect(find.text('Coordenador 9'), findsNothing);
        expect(find.text('Coordenador 10'), findsNothing);
      },
    );

    testWidgets(
      'preserva normalização 0.0 quando todos os valores são zero e estado sem dados',
      (tester) async {
        await pumpRankingHost(
          tester,
          theme: ThemeService.getThemeData(AppTheme.light),
          viewportSize: const Size(390, 844),
          child: const DashboardTopRankingList(
            data: {'Sem Executor': 0, 'Equipe Reserva': 0},
            isMobile: true,
            activeTheme: AppTheme.light,
            maxItems: 5,
          ),
        );

        final bars = tester
            .widgetList<LinearProgressIndicator>(
              find.byType(LinearProgressIndicator),
            )
            .toList();
        expect(bars.length, equals(2));
        expect(bars[0].value, equals(0.0));
        expect(bars[1].value, equals(0.0));

        for (final mode in AppTheme.values) {
          await pumpRankingHost(
            tester,
            theme: ThemeService.getThemeData(mode),
            viewportSize: const Size(390, 844),
            child: DashboardTopRankingList(
              data: const <String, int>{},
              isMobile: true,
              activeTheme: mode,
              maxItems: 5,
            ),
          );

          expect(find.text('Nenhum dado disponível'), findsOneWidget);
          expect(find.byType(LinearProgressIndicator), findsNothing);
        }
      },
    );
  });
}
