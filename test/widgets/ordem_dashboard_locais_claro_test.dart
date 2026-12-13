import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:task2026/design_system/taskflow_design_system.dart';
import 'package:task2026/models/ordem.dart';
import 'package:task2026/services/theme_service.dart';
import 'package:task2026/widgets/ordem_dashboard_view.dart';

List<Ordem> _buildOrdensPorLocal(
  List<MapEntry<String?, int>> especificacoes, {
  String statusSistema = 'ABER',
  String tipo = 'PREV',
  int startId = 1,
}) {
  final ordens = <Ordem>[];
  var nextId = startId;
  for (final spec in especificacoes) {
    for (var i = 0; i < spec.value; i++) {
      ordens.add(
        Ordem(
          id: 'ordem-$nextId',
          ordem: '${400000 + nextId}',
          local: spec.key,
          statusSistema: statusSistema,
          tipo: tipo,
          gpm: '210',
        ),
      );
      nextId++;
    }
  }
  return ordens;
}

bool _isLegacyRenderFlexOverflow(FlutterErrorDetails details) {
  return details.exceptionAsString().contains('A RenderFlex overflowed');
}

Future<void> _pumpDashboard(
  WidgetTester tester, {
  required List<Ordem> ordens,
  required AppTheme appTheme,
  required Size viewportSize,
  double textScale = 1.0,
  AppTheme? explicitAppTheme,
  bool allowLegacyAhemOverflow = false,
}) async {
  await ThemeService.saveTheme(appTheme);

  tester.view.physicalSize = viewportSize;
  tester.view.devicePixelRatio = 1.0;
  addTearDown(() {
    tester.view.resetPhysicalSize();
    tester.view.resetDevicePixelRatio();
  });

  final previousOnError = FlutterError.onError;
  final unexpectedErrors = <FlutterErrorDetails>[];
  if (allowLegacyAhemOverflow) {
    FlutterError.onError = (details) {
      if (_isLegacyRenderFlexOverflow(details)) {
        return;
      }
      unexpectedErrors.add(details);
      previousOnError?.call(details);
    };
  }

  try {
    await tester.pumpWidget(
      MaterialApp(
        theme: TaskFlowTheme.getThemeData(explicitAppTheme ?? appTheme),
        builder: (context, child) {
          final mediaQuery = MediaQuery.of(context);
          return MediaQuery(
            data: mediaQuery.copyWith(
              textScaler: TextScaler.linear(textScale),
            ),
            child: child ?? const SizedBox.shrink(),
          );
        },
        home: Scaffold(
          body: OrdemDashboardView(
            ordens: ordens,
            appTheme: explicitAppTheme,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
  } finally {
    if (allowLegacyAhemOverflow) {
      FlutterError.onError = previousOnError;
    }
  }
  expect(unexpectedErrors, isEmpty);
}

void main() {
  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await ThemeService.saveTheme(AppTheme.light);
  });

  tearDown(() async {
    await ThemeService.saveTheme(AppTheme.light);
  });

  group('OrdemDashboardView - UI-SAP-011 (Ordens Abertas por Local no Claro)', () {
    testWidgets(
      'no dashboard real em 390px com texto 1.6 e tema Claro exibe top 10 empilhado '
      'sem corte nas legendas (RenderParagraph), exclui ENCE/ENTE, mostra valor único '
      'à direita, barras proporcionais abaixo e preserva gráficos de tipo e status',
      (tester) async {
        const expectedTop10 = <MapEntry<String, int>>[
          MapEntry('Subestação Regional Norte - Pátio 230kV Circuito 01', 20),
          MapEntry('Subestação Regional Norte - Pátio 230kV Circuito 02', 18),
          MapEntry('Subestação Regional Norte - Casa de Relés Auxiliar', 16),
          MapEntry('Subestação Regional Sul - Transformador Principal T1', 14),
          MapEntry('Subestação Regional Sul - Transformador Principal T2', 12),
          MapEntry('Usina Hidrelétrica Leste - Galeria de Drenagem Sul', 10),
          MapEntry('Usina Hidrelétrica Leste - Casa de Máquinas Unidade 4', 8),
          MapEntry('Linha de Transmissão Oeste - Torre 145 Trecho Serra', 6),
          MapEntry('Linha de Transmissão Oeste - Torre 208 Trecho Vale', 4),
          MapEntry('Sem Local', 2),
        ];

        final ordens = <Ordem>[
          ..._buildOrdensPorLocal(
            [
              const MapEntry(
                'Subestação Excedente 11 - Deve Ficar Fora do Top 10',
                1,
              ),
              const MapEntry(null, 2),
              MapEntry(expectedTop10[4].key, expectedTop10[4].value),
              MapEntry(expectedTop10[0].key, expectedTop10[0].value),
              MapEntry(expectedTop10[7].key, expectedTop10[7].value),
              MapEntry(expectedTop10[2].key, expectedTop10[2].value),
              MapEntry(expectedTop10[8].key, expectedTop10[8].value),
              MapEntry(expectedTop10[1].key, expectedTop10[1].value),
              MapEntry(expectedTop10[5].key, expectedTop10[5].value),
              MapEntry(expectedTop10[3].key, expectedTop10[3].value),
              MapEntry(expectedTop10[6].key, expectedTop10[6].value),
            ],
            statusSistema: 'ABER',
            tipo: 'PREV',
            startId: 1,
          ),
          // Finalizadas ENCE/ENTE (inclusive em local aberto e em status composto/minúsculo).
          ..._buildOrdensPorLocal(
            [
              MapEntry(expectedTop10[0].key, 5),
              const MapEntry('Subestação Encerrada ENCE - Ignorar', 25),
            ],
            statusSistema: 'LIB ENCE',
            tipo: 'CORR',
            startId: 500,
          ),
          ..._buildOrdensPorLocal(
            const [
              MapEntry('Subestação Encerrada ENTE - Ignorar', 22),
            ],
            statusSistema: 'aber ente',
            tipo: 'INSP',
            startId: 600,
          ),
        ];

        await _pumpDashboard(
          tester,
          ordens: ordens,
          appTheme: AppTheme.light,
          viewportSize: const Size(390, 900),
          textScale: 1.6,
        );

        expect(tester.takeException(), isNull);

        final cardFinder = find.byKey(
          OrdemDashboardView.ordensAbertasLocalCardKey,
        );
        expect(cardFinder, findsOneWidget);
        expect(
          find.descendant(
            of: cardFinder,
            matching: find.text('Ordens Abertas por Local'),
          ),
          findsOneWidget,
        );
        expect(
          find.byKey(OrdemDashboardView.ordensAbertasLocalClaroListKey),
          findsOneWidget,
        );
        expect(
          find.byKey(OrdemDashboardView.ordensAbertasLocalLegacyListKey),
          findsNothing,
        );

        // Excedente 11o e encerradas ENCE/ENTE não entram no ranking de abertas.
        expect(
          find.descendant(
            of: cardFinder,
            matching: find.text(
              'Subestação Excedente 11 - Deve Ficar Fora do Top 10',
            ),
          ),
          findsNothing,
        );
        expect(
          find.descendant(
            of: cardFinder,
            matching: find.text('Subestação Encerrada ENCE - Ignorar'),
          ),
          findsNothing,
        );
        expect(
          find.descendant(
            of: cardFinder,
            matching: find.text('Subestação Encerrada ENTE - Ignorar'),
          ),
          findsNothing,
        );

        final cardRect = tester.getRect(cardFinder);
        final expectedBarColors = OrdemDashboardView.resolveLocalBarColors(
          TFSemanticColors.light(),
        );
        double? previousRowTop;
        double? previousBarWidth;

        for (var i = 0; i < expectedTop10.length; i++) {
          final expected = expectedTop10[i];
          final rowFinder = find.byKey(
            OrdemDashboardView.ordensAbertasLocalRowKey(i),
          );
          final trackFinder = find.byKey(
            OrdemDashboardView.ordensAbertasLocalTrackKey(i),
          );
          final barFinder = find.byKey(
            OrdemDashboardView.ordensAbertasLocalBarKey(i),
          );

          expect(rowFinder, findsOneWidget);
          expect(trackFinder, findsOneWidget);
          expect(barFinder, findsOneWidget);

          final labelFinder = find.descendant(
            of: rowFinder,
            matching: find.text(expected.key),
          );
          final countFinder = find.descendant(
            of: rowFinder,
            matching: find.text('${expected.value}'),
          );

          expect(labelFinder, findsOneWidget);
          expect(countFinder, findsOneWidget);

          final labelText = tester.widget<Text>(labelFinder);
          expect(labelText.maxLines, isNull);
          expect(labelText.overflow, isNot(TextOverflow.ellipsis));
          expect(labelText.softWrap, isTrue);

          final richTextFinder = find.descendant(
            of: labelFinder,
            matching: find.byType(RichText),
          );
          final paragraph = tester.renderObject<RenderParagraph>(richTextFinder);
          expect(paragraph.didExceedMaxLines, isFalse);
          expect(paragraph.overflow, isNot(TextOverflow.ellipsis));
          expect(paragraph.text.toPlainText(), expected.key);

          final countText = tester.widget<Text>(countFinder);
          expect(countText.textAlign, TextAlign.end);

          final rowRect = tester.getRect(rowFinder);
          final labelRect = tester.getRect(labelFinder);
          final countRect = tester.getRect(countFinder);
          final trackRect = tester.getRect(trackFinder);
          final barRect = tester.getRect(barFinder);

          expect(paragraph.size.width, lessThanOrEqualTo(rowRect.width + 0.5));
          if (expected.key.length > 25) {
            expect(labelRect.height, greaterThan(countRect.height));
          }

          // Ordem decrescente preservada verticalmente.
          if (previousRowTop != null) {
            expect(rowRect.top, greaterThan(previousRowTop));
          }
          previousRowTop = rowRect.top;

          // Quantidade à direita do nome e alinhada à borda direita.
          expect(countRect.left, greaterThanOrEqualTo(labelRect.right));
          expect(
            (rowRect.right - countRect.right).abs(),
            lessThanOrEqualTo(1.0),
          );

          // Barra proporcional posicionada abaixo do nome e do valor.
          expect(trackRect.top, greaterThanOrEqualTo(labelRect.bottom - 0.5));
          expect(trackRect.top, greaterThanOrEqualTo(countRect.bottom - 0.5));

          final expectedFactor = (expected.value / 20.0).clamp(0.02, 1.0);
          expect(trackRect.width, greaterThan(0));
          expect(
            barRect.width,
            closeTo(trackRect.width * expectedFactor, 1.0),
          );
          if (previousBarWidth != null) {
            expect(barRect.width, lessThan(previousBarWidth));
          }
          previousBarWidth = barRect.width;

          final barContainer = tester.widget<Container>(barFinder);
          final barDecoration = barContainer.decoration as BoxDecoration;
          expect(barDecoration.color, expectedBarColors[i]);

          expect(rowRect.right, lessThanOrEqualTo(cardRect.right + 0.5));
          expect(rowRect.bottom, lessThanOrEqualTo(cardRect.bottom + 0.5));
        }

        // Gráficos de Tipo e Status que reutilizam o helper continuam no layout legado.
        final tipoCardFinder = find
            .ancestor(
              of: find.text('Ordens por Tipo'),
              matching: find.byType(Container),
            )
            .first;
        final tipoLabelFinder = find.descendant(
          of: tipoCardFinder,
          matching: find.text('PREV'),
        );
        expect(tipoLabelFinder, findsOneWidget);
        expect(
          tester.widget<Text>(tipoLabelFinder).overflow,
          TextOverflow.ellipsis,
        );
        expect(
          tester
              .widget<SizedBox>(
                find
                    .ancestor(
                      of: tipoLabelFinder,
                      matching: find.byType(SizedBox),
                    )
                    .first,
              )
              .width,
          65,
        );

        final statusCardFinder = find
            .ancestor(
              of: find.text('Ordens por Status Sistema'),
              matching: find.byType(Container),
            )
            .first;
        final statusLabelFinder = find.descendant(
          of: statusCardFinder,
          matching: find.text('ABER'),
        );
        expect(statusLabelFinder, findsOneWidget);
        expect(
          tester.widget<Text>(statusLabelFinder).overflow,
          TextOverflow.ellipsis,
        );
        expect(
          tester
              .widget<SizedBox>(
                find
                    .ancestor(
                      of: statusLabelFinder,
                      matching: find.byType(SizedBox),
                    )
                    .first,
              )
              .width,
          65,
        );
      },
    );

    testWidgets(
      'preserva estado vazio no tema Claro em 390px com texto 1.6 '
      '(lista vazia e apenas ordens ENCE/ENTE)',
      (tester) async {
        await _pumpDashboard(
          tester,
          ordens: const [],
          appTheme: AppTheme.light,
          viewportSize: const Size(390, 900),
          textScale: 1.6,
        );

        expect(tester.takeException(), isNull);
        expect(
          find.text('Sem dados para exibir em Ordens Abertas por Local'),
          findsOneWidget,
        );
        expect(
          find.byKey(OrdemDashboardView.ordensAbertasLocalClaroListKey),
          findsNothing,
        );

        final somenteEncerradas = <Ordem>[
          ..._buildOrdensPorLocal(
            const [MapEntry('Subestação Concluída A', 3)],
            statusSistema: 'ENCE',
            startId: 1,
          ),
          ..._buildOrdensPorLocal(
            const [MapEntry('Subestação Concluída B', 2)],
            statusSistema: 'ENTE',
            startId: 10,
          ),
        ];

        await _pumpDashboard(
          tester,
          ordens: somenteEncerradas,
          appTheme: AppTheme.light,
          viewportSize: const Size(390, 900),
          textScale: 1.6,
        );

        expect(tester.takeException(), isNull);
        expect(
          find.text('Sem dados para exibir em Ordens Abertas por Local'),
          findsOneWidget,
        );
        expect(
          find.byKey(OrdemDashboardView.ordensAbertasLocalClaroListKey),
          findsNothing,
        );
      },
    );

    testWidgets(
      'preserva layout desktop com IntrinsicHeight + stretch e sem LayoutBuilder '
      'no caminho do card (1280px preenchido e 1024px vazio)',
      (tester) async {
        const local1 = 'Subestação Regional Norte - Pátio 230kV Circuito 01';
        const local2 = 'Subestação Regional Norte - Pátio 230kV Circuito 02';
        final ordens = _buildOrdensPorLocal(
          const [
            MapEntry(local1, 15),
            MapEntry(local2, 9),
          ],
        );

        await _pumpDashboard(
          tester,
          ordens: ordens,
          appTheme: AppTheme.light,
          viewportSize: const Size(1280, 900),
          allowLegacyAhemOverflow: true,
        );

        expect(tester.takeException(), isNull);
        expect(find.byType(IntrinsicHeight), findsOneWidget);
        final intrinsicRow = tester.widget<Row>(
          find
              .descendant(
                of: find.byType(IntrinsicHeight),
                matching: find.byType(Row),
              )
              .first,
        );
        expect(intrinsicRow.crossAxisAlignment, CrossAxisAlignment.stretch);

        final rightCardFinder = find.byKey(
          OrdemDashboardView.ordensAbertasLocalCardKey,
        );
        final leftCardFinder = find
            .ancestor(
              of: find.textContaining('Tolerância de Ordens em'),
              matching: find.byType(Container),
            )
            .first;

        expect(
          find.descendant(
            of: rightCardFinder,
            matching: find.byType(LayoutBuilder),
          ),
          findsNothing,
        );
        expect(
          find.byKey(OrdemDashboardView.ordensAbertasLocalLegacyListKey),
          findsOneWidget,
        );
        expect(
          find.byKey(OrdemDashboardView.ordensAbertasLocalClaroListKey),
          findsNothing,
        );

        final desktopLabelFinder = find.descendant(
          of: rightCardFinder,
          matching: find.text(local1),
        );
        expect(desktopLabelFinder, findsOneWidget);
        expect(
          tester.widget<Text>(desktopLabelFinder).overflow,
          TextOverflow.ellipsis,
        );
        expect(
          tester
              .widget<SizedBox>(
                find
                    .ancestor(
                      of: desktopLabelFinder,
                      matching: find.byType(SizedBox),
                    )
                    .first,
              )
              .width,
          85,
        );

        final leftRect = tester.getRect(leftCardFinder);
        final rightRect = tester.getRect(rightCardFinder);
        expect(rightRect.height, closeTo(leftRect.height, 0.5));
        expect(rightRect.top, closeTo(leftRect.top, 0.5));
        expect(rightRect.bottom, closeTo(leftRect.bottom, 0.5));

        // 1024px com card direito vazio também mantém IntrinsicHeight + stretch.
        await _pumpDashboard(
          tester,
          ordens: _buildOrdensPorLocal(
            const [MapEntry(local1, 4)],
            statusSistema: 'ENCE',
          ),
          appTheme: AppTheme.light,
          viewportSize: const Size(1024, 900),
          allowLegacyAhemOverflow: true,
        );

        expect(tester.takeException(), isNull);
        expect(find.byType(IntrinsicHeight), findsOneWidget);
        expect(
          find.text('Sem dados para exibir em Ordens Abertas por Local'),
          findsOneWidget,
        );

        final leftEmptyRect = tester.getRect(leftCardFinder);
        final rightEmptyRect = tester.getRect(rightCardFinder);
        expect(rightEmptyRect.height, closeTo(leftEmptyRect.height, 0.5));
        expect(rightEmptyRect.top, closeTo(leftEmptyRect.top, 0.5));
        expect(rightEmptyRect.bottom, closeTo(leftEmptyRect.bottom, 0.5));
      },
    );

    testWidgets(
      'preserva layout mobile original nos temas AXIA e Escuro em 390px '
      'detectando o tema real via ThemeService',
      (tester) async {
        const local1 = 'Subestação Regional Norte - Pátio 230kV Circuito 01';
        const local2 = 'Subestação Regional Norte - Pátio 230kV Circuito 02';
        final ordens = _buildOrdensPorLocal(
          const [
            MapEntry(local1, 15),
            MapEntry(local2, 9),
          ],
        );

        for (final theme in [AppTheme.axia, AppTheme.dark]) {
          await _pumpDashboard(
            tester,
            ordens: ordens,
            appTheme: theme,
            viewportSize: const Size(390, 900),
            allowLegacyAhemOverflow: true,
          );

          expect(tester.takeException(), isNull);
          final cardFinder = find.byKey(
            OrdemDashboardView.ordensAbertasLocalCardKey,
          );
          expect(
            find.descendant(
              of: cardFinder,
              matching: find.byType(LayoutBuilder),
            ),
            findsNothing,
          );
          expect(
            find.byKey(OrdemDashboardView.ordensAbertasLocalLegacyListKey),
            findsOneWidget,
          );
          expect(
            find.byKey(OrdemDashboardView.ordensAbertasLocalClaroListKey),
            findsNothing,
          );

          final labelFinder = find.descendant(
            of: cardFinder,
            matching: find.text(local1),
          );
          expect(labelFinder, findsOneWidget);
          expect(
            tester.widget<Text>(labelFinder).overflow,
            TextOverflow.ellipsis,
          );
          expect(
            tester
                .widget<SizedBox>(
                  find
                      .ancestor(
                        of: labelFinder,
                        matching: find.byType(SizedBox),
                      )
                      .first,
                )
                .width,
            65,
          );
        }

        // Também respeita appTheme explícito quando informado.
        await _pumpDashboard(
          tester,
          ordens: ordens,
          appTheme: AppTheme.light,
          explicitAppTheme: AppTheme.axia,
          viewportSize: const Size(390, 900),
          allowLegacyAhemOverflow: true,
        );

        expect(tester.takeException(), isNull);
        expect(
          find.byKey(OrdemDashboardView.ordensAbertasLocalLegacyListKey),
          findsOneWidget,
        );
        expect(
          find.byKey(OrdemDashboardView.ordensAbertasLocalClaroListKey),
          findsNothing,
        );
      },
    );

    test('regras puras de breakpoint para Claro estreito até 480px', () {
      expect(
        OrdemDashboardView.shouldUseClaroNarrowLayout(
          appTheme: AppTheme.light,
          viewportWidth: 390,
        ),
        isTrue,
      );
      expect(
        OrdemDashboardView.shouldUseClaroNarrowLayout(
          appTheme: AppTheme.light,
          viewportWidth: OrdemDashboardView.claroNarrowMaxWidth,
        ),
        isTrue,
      );
      expect(
        OrdemDashboardView.shouldUseClaroNarrowLayout(
          appTheme: AppTheme.light,
          viewportWidth: OrdemDashboardView.claroNarrowMaxWidth + 0.1,
        ),
        isFalse,
      );
      expect(
        OrdemDashboardView.shouldUseClaroNarrowLayout(
          appTheme: AppTheme.axia,
          viewportWidth: 390,
        ),
        isFalse,
      );
      expect(
        OrdemDashboardView.shouldUseClaroNarrowLayout(
          appTheme: AppTheme.dark,
          viewportWidth: 390,
        ),
        isFalse,
      );
    });
  });
}
