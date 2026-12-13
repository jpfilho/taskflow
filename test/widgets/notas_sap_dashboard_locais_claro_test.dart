import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:task2026/design_system/taskflow_design_system.dart';
import 'package:task2026/models/nota_sap.dart';
import 'package:task2026/services/theme_service.dart';
import 'package:task2026/widgets/notas_sap_dashboard_view.dart';

List<NotaSAP> _buildNotasPorLocal(
  List<MapEntry<String?, int>> especificacoes, {
  String statusSistema = 'MSPN',
  int startId = 1,
}) {
  final notas = <NotaSAP>[];
  var nextId = startId;
  for (final spec in especificacoes) {
    for (var i = 0; i < spec.value; i++) {
      notas.add(
        NotaSAP(
          id: 'nota-$nextId',
          nota: '${100000 + nextId}',
          local: spec.key,
          statusSistema: statusSistema,
        ),
      );
      nextId++;
    }
  }
  return notas;
}

Future<void> _pumpCard(
  WidgetTester tester, {
  required List<NotaSAP> notas,
  required AppTheme appTheme,
  required Size viewportSize,
  double textScale = 1.0,
  Widget Function(Widget card)? wrapCard,
}) async {
  tester.view.physicalSize = viewportSize;
  tester.view.devicePixelRatio = 1.0;
  addTearDown(() {
    tester.view.resetPhysicalSize();
    tester.view.resetDevicePixelRatio();
  });

  final card = NotasAbertasPorLocalCard(
    notas: notas,
    appTheme: appTheme,
  );

  await tester.pumpWidget(
    MaterialApp(
      theme: TaskFlowTheme.getThemeData(appTheme),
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
        body: SingleChildScrollView(
          padding: const EdgeInsets.all(TFSpacing.s8),
          child: wrapCard != null ? wrapCard(card) : card,
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  group('NotasAbertasPorLocalCard - UI-SAP-005 (Tema Claro)', () {
    testWidgets(
      'em 390px com texto 1.6 exibe 10 itens por extenso, quantidade única à direita, '
      'barra proporcional abaixo, cores/ordem reaproveitadas e altura livre sem rolagem interna',
      (tester) async {
        final expectedTop10 = <MapEntry<String, int>>[
          const MapEntry(
            'Subestação Regional Norte - Pátio 230kV Circuito 01',
            20,
          ),
          const MapEntry(
            'Subestação Regional Norte - Pátio 230kV Circuito 02',
            18,
          ),
          const MapEntry(
            'Subestação Regional Norte - Casa de Relés Auxiliar',
            16,
          ),
          const MapEntry(
            'Subestação Regional Sul - Transformador Principal T1',
            14,
          ),
          const MapEntry(
            'Subestação Regional Sul - Transformador Principal T2',
            12,
          ),
          const MapEntry(
            'Usina Hidrelétrica Leste - Galeria de Drenagem Sul',
            10,
          ),
          const MapEntry(
            'Usina Hidrelétrica Leste - Casa de Máquinas Unidade 4',
            8,
          ),
          const MapEntry(
            'Linha de Transmissão Oeste - Torre 145 Trecho Serra',
            6,
          ),
          const MapEntry(
            'Linha de Transmissão Oeste - Torre 208 Trecho Vale',
            4,
          ),
          const MapEntry('Sem Local', 2),
        ];

        // Entrada fora de ordem, com item nulo ("Sem Local"), 11o local (deve ficar fora)
        // e notas encerradas MSEN (devem ser ignoradas).
        final notas = <NotaSAP>[
          ..._buildNotasPorLocal(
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
            statusSistema: 'MSPN',
            startId: 1,
          ),
          ..._buildNotasPorLocal(
            [
              const MapEntry('Subestação Encerrada MSEN - Ignorar', 25),
            ],
            statusSistema: 'MSEN',
            startId: 500,
          ),
        ];

        await _pumpCard(
          tester,
          notas: notas,
          appTheme: AppTheme.light,
          viewportSize: const Size(390, 900),
          textScale: 1.6,
        );

        expect(tester.takeException(), isNull);
        expect(find.text('Notas Abertas por Local'), findsOneWidget);
        expect(
          find.byKey(NotasAbertasPorLocalCard.claroNarrowListKey),
          findsOneWidget,
        );
        expect(
          find.byKey(NotasAbertasPorLocalCard.legacyChartListKey),
          findsNothing,
        );

        // Sem rolagem interna no card: a tela já rola.
        expect(
          find.descendant(
            of: find.byType(NotasAbertasPorLocalCard),
            matching: find.byType(Scrollable),
          ),
          findsNothing,
        );

        // Excedente 11o e notas MSEN não aparecem.
        expect(
          find.text('Subestação Excedente 11 - Deve Ficar Fora do Top 10'),
          findsNothing,
        );
        expect(
          find.text('Subestação Encerrada MSEN - Ignorar'),
          findsNothing,
        );

        final cardRect = tester.getRect(find.byType(NotasAbertasPorLocalCard));
        // Com 10 itens e texto 1.6, a altura cresce além dos 320px fixos antigos.
        expect(cardRect.height, greaterThan(400));

        final expectedBarColors = NotasAbertasPorLocalCard.resolveBarColors(
          TFSemanticColors.light(),
        );
        double? previousRowTop;

        for (var i = 0; i < expectedTop10.length; i++) {
          final expected = expectedTop10[i];
          final rowFinder = find.byKey(NotasAbertasPorLocalCard.rowKey(i));
          final trackFinder = find.byKey(NotasAbertasPorLocalCard.trackKey(i));
          final barFinder = find.byKey(NotasAbertasPorLocalCard.barKey(i));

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

          // Local por extenso (sem truncar em 8/12 caracteres) e quantidade uma única vez.
          expect(labelFinder, findsOneWidget);
          expect(countFinder, findsOneWidget);
          expect(find.text('${expected.value}'), findsOneWidget);

          if (expected.key.length > 8) {
            expect(
              find.text('${expected.key.substring(0, 8)}...'),
              findsNothing,
            );
          }

          final labelText = tester.widget<Text>(labelFinder);
          expect(labelText.maxLines, isNull);
          expect(labelText.overflow, isNot(TextOverflow.ellipsis));
          expect(labelText.softWrap, isTrue);

          final countText = tester.widget<Text>(countFinder);
          expect(countText.textAlign, TextAlign.right);

          final rowRect = tester.getRect(rowFinder);
          final labelRect = tester.getRect(labelFinder);
          final countRect = tester.getRect(countFinder);
          final trackRect = tester.getRect(trackFinder);
          final barRect = tester.getRect(barFinder);

          // Ordem decrescente preservada verticalmente.
          if (previousRowTop != null) {
            expect(rowRect.top, greaterThan(previousRowTop));
          }
          previousRowTop = rowRect.top;

          // Quantidade à direita do local e alinhada à borda direita da linha.
          expect(countRect.left, greaterThanOrEqualTo(labelRect.right));
          expect((rowRect.right - countRect.right).abs(), lessThanOrEqualTo(1.0));

          // Barra proporcional posicionada abaixo do texto e da quantidade.
          expect(trackRect.top, greaterThanOrEqualTo(labelRect.bottom - 0.5));
          expect(trackRect.top, greaterThanOrEqualTo(countRect.bottom - 0.5));

          // Comprimento da barra proporcional a valor / maxValue (max = 20).
          final expectedFactor = expected.value / 20.0;
          expect(trackRect.width, greaterThan(0));
          expect(
            barRect.width,
            closeTo(trackRect.width * expectedFactor, 1.0),
          );

          // Cor da barra reaproveitada na mesma ordem.
          final barContainer = tester.widget<Container>(barFinder);
          final barDecoration = barContainer.decoration as BoxDecoration;
          expect(barDecoration.color, expectedBarColors[i]);

          // Linha contida dentro do card (sem corte/overflow).
          expect(rowRect.bottom, lessThanOrEqualTo(cardRect.bottom + 0.5));
        }
      },
    );

    testWidgets(
      'preserva estado vazio no tema Claro em 390px com texto 1.6 (lista vazia e apenas MSEN)',
      (tester) async {
        await _pumpCard(
          tester,
          notas: const [],
          appTheme: AppTheme.light,
          viewportSize: const Size(390, 900),
          textScale: 1.6,
        );

        expect(tester.takeException(), isNull);
        expect(find.byType(TFEmptyState), findsOneWidget);
        expect(find.text('Sem dados de Notas Abertas por Local'), findsOneWidget);

        final somenteConcluidas = _buildNotasPorLocal(
          const [MapEntry('Subestação Concluída', 4)],
          statusSistema: 'MSEN',
        );

        await _pumpCard(
          tester,
          notas: somenteConcluidas,
          appTheme: AppTheme.light,
          viewportSize: const Size(390, 900),
          textScale: 1.6,
        );

        expect(tester.takeException(), isNull);
        expect(find.byType(TFEmptyState), findsOneWidget);
        expect(find.text('Sem dados de Notas Abertas por Local'), findsOneWidget);
      },
    );

    testWidgets(
      'preserva layout desktop no tema Claro (1280px e 1024px em duas colunas)',
      (tester) async {
        const local1 = 'Subestação Centro Norte 01';
        const local2 = 'Usina Hidrelétrica Leste 02';
        const local3 = 'Linha Transmissão Sul 03';

        final notas = _buildNotasPorLocal(
          const [
            MapEntry(local1, 15),
            MapEntry(local2, 9),
            MapEntry(local3, 3),
          ],
        );

        await _pumpCard(
          tester,
          notas: notas,
          appTheme: AppTheme.light,
          viewportSize: const Size(1280, 900),
        );

        expect(tester.takeException(), isNull);
        expect(
          find.descendant(
            of: find.byType(NotasAbertasPorLocalCard),
            matching: find.byType(LayoutBuilder),
          ),
          findsNothing,
        );
        expect(
          find.byKey(NotasAbertasPorLocalCard.legacyChartListKey),
          findsOneWidget,
        );
        expect(
          find.byKey(NotasAbertasPorLocalCard.claroNarrowListKey),
          findsNothing,
        );
        expect(find.text('${local1.substring(0, 12)}...'), findsOneWidget);
        expect(find.text('${local2.substring(0, 12)}...'), findsOneWidget);
        expect(find.text('${local3.substring(0, 12)}...'), findsOneWidget);
        // Layout legado exibe quantidade dentro da barra e ao lado.
        expect(find.text('15'), findsNWidgets(2));
        expect(find.text('9'), findsNWidgets(2));
        expect(find.text('3'), findsNWidgets(2));

        // Simula desktop 1024px com 2 colunas em IntrinsicHeight + stretch.
        await _pumpCard(
          tester,
          notas: notas,
          appTheme: AppTheme.light,
          viewportSize: const Size(1024, 900),
          wrapCard: (card) => IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Expanded(child: SizedBox(height: 100)),
                const SizedBox(width: TFSpacing.s12),
                Expanded(child: card),
              ],
            ),
          ),
        );

        expect(tester.takeException(), isNull);
        expect(
          find.descendant(
            of: find.byType(NotasAbertasPorLocalCard),
            matching: find.byType(LayoutBuilder),
          ),
          findsNothing,
        );
        expect(
          find.byKey(NotasAbertasPorLocalCard.legacyChartListKey),
          findsOneWidget,
        );
        expect(
          find.byKey(NotasAbertasPorLocalCard.claroNarrowListKey),
          findsNothing,
        );
      },
    );

    testWidgets(
      'preserva IntrinsicHeight + stretch no desktop com 2 cards lado a lado '
      '(um preenchido e um vazio) com alturas iguais em Claro, Axia e Escuro',
      (tester) async {
        const local1 = 'Subestação Centro Norte 01';
        const local2 = 'Usina Hidrelétrica Leste 02';
        final notas = _buildNotasPorLocal(
          const [
            MapEntry(local1, 15),
            MapEntry(local2, 9),
          ],
        );

        for (final theme in AppTheme.values) {
          tester.view.physicalSize = const Size(1280, 900);
          tester.view.devicePixelRatio = 1.0;
          addTearDown(() {
            tester.view.resetPhysicalSize();
            tester.view.resetDevicePixelRatio();
          });

          const filledKey = Key('desktop_card_preenchido');
          const emptyKey = Key('desktop_card_vazio');

          await tester.pumpWidget(
            MaterialApp(
              theme: TaskFlowTheme.getThemeData(theme),
              home: Scaffold(
                body: SingleChildScrollView(
                  padding: const EdgeInsets.all(TFSpacing.s16),
                  child: IntrinsicHeight(
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Expanded(
                          child: NotasAbertasPorLocalCard(
                            key: filledKey,
                            notas: notas,
                            appTheme: theme,
                          ),
                        ),
                        const SizedBox(width: TFSpacing.s12),
                        Expanded(
                          child: NotasAbertasPorLocalCard(
                            key: emptyKey,
                            notas: const [],
                            appTheme: theme,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          );
          await tester.pumpAndSettle();

          expect(tester.takeException(), isNull);
          expect(
            find.descendant(
              of: find.byType(NotasAbertasPorLocalCard),
              matching: find.byType(LayoutBuilder),
            ),
            findsNothing,
          );
          expect(
            find.byKey(NotasAbertasPorLocalCard.legacyChartListKey),
            findsOneWidget,
          );
          expect(
            find.byKey(NotasAbertasPorLocalCard.claroNarrowListKey),
            findsNothing,
          );
          expect(find.byType(TFEmptyState), findsOneWidget);

          final filledRect = tester.getRect(find.byKey(filledKey));
          final emptyRect = tester.getRect(find.byKey(emptyKey));

          expect(filledRect.height, greaterThan(400));
          expect(emptyRect.height, closeTo(filledRect.height, 0.5));
          expect(emptyRect.top, closeTo(filledRect.top, 0.5));
          expect(emptyRect.bottom, closeTo(filledRect.bottom, 0.5));
        }
      },
    );

    testWidgets(
      'preserva layout mobile original no tema Axia em 390px',
      (tester) async {
        const local1 = 'Subestação Centro Norte 01';
        const local2 = 'Usina Hidrelétrica Leste 02';
        const local3 = 'Linha Transmissão Sul 03';

        final notas = _buildNotasPorLocal(
          const [
            MapEntry(local1, 15),
            MapEntry(local2, 9),
            MapEntry(local3, 3),
          ],
        );

        await _pumpCard(
          tester,
          notas: notas,
          appTheme: AppTheme.axia,
          viewportSize: const Size(390, 900),
        );

        expect(tester.takeException(), isNull);
        expect(
          find.descendant(
            of: find.byType(NotasAbertasPorLocalCard),
            matching: find.byType(LayoutBuilder),
          ),
          findsNothing,
        );
        expect(
          find.byKey(NotasAbertasPorLocalCard.legacyChartListKey),
          findsOneWidget,
        );
        expect(
          find.byKey(NotasAbertasPorLocalCard.claroNarrowListKey),
          findsNothing,
        );
        expect(find.text('${local1.substring(0, 8)}...'), findsOneWidget);
        expect(find.text('${local2.substring(0, 8)}...'), findsOneWidget);
        expect(find.text('${local3.substring(0, 8)}...'), findsOneWidget);
        expect(find.text('15'), findsNWidgets(2));
        expect(find.text('9'), findsNWidgets(2));
        expect(find.text('3'), findsNWidgets(2));
      },
    );

    testWidgets(
      'preserva layout mobile original no tema Escuro em 390px',
      (tester) async {
        const local1 = 'Subestação Centro Norte 01';
        final notas = _buildNotasPorLocal(
          const [MapEntry(local1, 12)],
        );

        await _pumpCard(
          tester,
          notas: notas,
          appTheme: AppTheme.dark,
          viewportSize: const Size(390, 900),
        );

        expect(tester.takeException(), isNull);
        expect(
          find.descendant(
            of: find.byType(NotasAbertasPorLocalCard),
            matching: find.byType(LayoutBuilder),
          ),
          findsNothing,
        );
        expect(
          find.byKey(NotasAbertasPorLocalCard.legacyChartListKey),
          findsOneWidget,
        );
        expect(
          find.byKey(NotasAbertasPorLocalCard.claroNarrowListKey),
          findsNothing,
        );
        expect(find.text('${local1.substring(0, 8)}...'), findsOneWidget);
        expect(find.text('12'), findsNWidgets(2));
      },
    );

    test('regras puras de breakpoint, proporção e top 10', () {
      expect(
        NotasAbertasPorLocalCard.shouldUseClaroNarrowLayout(
          appTheme: AppTheme.light,
          availableWidth: 390,
        ),
        isTrue,
      );
      expect(
        NotasAbertasPorLocalCard.shouldUseClaroNarrowLayout(
          appTheme: AppTheme.light,
          availableWidth: NotasAbertasPorLocalCard.narrowLayoutMaxWidth - 0.1,
        ),
        isTrue,
      );
      expect(
        NotasAbertasPorLocalCard.shouldUseClaroNarrowLayout(
          appTheme: AppTheme.light,
          availableWidth: NotasAbertasPorLocalCard.narrowLayoutMaxWidth,
        ),
        isFalse,
      );
      expect(
        NotasAbertasPorLocalCard.shouldUseClaroNarrowLayout(
          appTheme: AppTheme.axia,
          availableWidth: 390,
        ),
        isFalse,
      );
      expect(
        NotasAbertasPorLocalCard.shouldUseClaroNarrowLayout(
          appTheme: AppTheme.dark,
          availableWidth: 390,
        ),
        isFalse,
      );

      expect(NotasAbertasPorLocalCard.calculateBarFactor(10, 20), 0.5);
      expect(NotasAbertasPorLocalCard.calculateBarFactor(20, 20), 1.0);
      expect(NotasAbertasPorLocalCard.calculateBarFactor(0, 20), 0.0);
      expect(NotasAbertasPorLocalCard.calculateBarFactor(10, 0), 0.0);
    });
  });
}
