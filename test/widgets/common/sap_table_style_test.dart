import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:task2026/design_system/taskflow_design_system.dart';
import 'package:task2026/widgets/common/activity_table_style.dart';
import 'package:task2026/widgets/common/sap_table_style.dart';

void main() {
  Widget wrapTheme(ThemeData theme, Widget child) {
    return MaterialApp(
      theme: theme,
      home: Scaffold(body: child),
    );
  }

  group('SapTableStyle', () {
    testWidgets('aplica divisória GANTT-H06 e cores distintas em Light e Dark', (tester) async {
      late TableBorder lightBorder;
      late TableBorder darkBorder;
      late Color lightLink;
      late Color darkLink;

      await tester.pumpWidget(wrapTheme(
        TaskFlowTheme.light(),
        Builder(builder: (ctx) {
          lightBorder = SapTableStyle.tableBorder(ctx);
          lightLink = SapTableStyle.linkColor(ctx);
          return const SizedBox();
        }),
      ));

      await tester.pumpWidget(wrapTheme(
        TaskFlowTheme.dark(),
        Builder(builder: (ctx) {
          darkBorder = SapTableStyle.tableBorder(ctx);
          darkLink = SapTableStyle.linkColor(ctx);
          return const SizedBox();
        }),
      ));
      await tester.pumpAndSettle();

      expect(lightBorder.horizontalInside.width, 1.2);
      expect(lightBorder.horizontalInside.color, const Color(0xFFCBD5E1));
      expect(darkBorder.horizontalInside.color, const Color(0xFF475569));
      expect(darkLink, const Color(0xFF60A5FA));
      expect(lightLink != darkLink, isTrue);
    });

    testWidgets('suaviza groupDivider em Light e Dark preservando espessura de 2px', (tester) async {
      late Container lightDivider;
      late Container darkDivider;

      await tester.pumpWidget(wrapTheme(
        TaskFlowTheme.light(),
        Builder(builder: (ctx) {
          lightDivider = ActivityTableStyle.groupDivider(ctx) as Container;
          return lightDivider;
        }),
      ));
      await tester.pumpWidget(wrapTheme(
        TaskFlowTheme.dark(),
        Builder(builder: (ctx) {
          darkDivider = ActivityTableStyle.groupDivider(ctx) as Container;
          return darkDivider;
        }),
      ));
      await tester.pumpAndSettle();

      expect(
        lightDivider.color,
        const Color(0xFF1E3A5F).withValues(alpha: 0.36),
      );
      expect(darkDivider.color, const Color(0xFF64748B));
    });

    testWidgets('respeita densidades do TFDS em dataRowMinHeight e dataRowMaxHeight', (tester) async {
      late double denseMin;
      late double comfortableMin;

      await tester.pumpWidget(wrapTheme(
        TaskFlowTheme.light(
          customExtension: TaskFlowThemeExtension.light(customDensity: TFDensity.dense()),
        ),
        Builder(builder: (ctx) {
          denseMin = SapTableStyle.dataRowMinHeight(ctx);
          return const SizedBox();
        }),
      ));

      await tester.pumpWidget(wrapTheme(
        TaskFlowTheme.light(
          customExtension: TaskFlowThemeExtension.light(customDensity: TFDensity.comfortable()),
        ),
        Builder(builder: (ctx) {
          comfortableMin = SapTableStyle.dataRowMinHeight(ctx);
          return const SizedBox();
        }),
      ));
      await tester.pumpAndSettle();

      expect(denseMin, lessThan(comfortableMin));
    });

    testWidgets('contextBar e compactPaginationBar disparam navegação de página', (tester) async {
      int page = 1;
      await tester.pumpWidget(wrapTheme(
        TaskFlowTheme.light(),
        StatefulBuilder(builder: (ctx, setState) {
          return Column(
            children: [
              SapTableStyle.contextBar(
                ctx,
                entityLabel: 'notas',
                totalCount: 508,
                pageCount: 50,
                currentPage: page,
                totalPages: 11,
                onPreviousPage: page > 1 ? () => setState(() => page--) : null,
                onNextPage: page < 11 ? () => setState(() => page++) : null,
              ),
              SapTableStyle.compactPaginationBar(
                ctx,
                currentPage: page,
                totalPages: 11,
                onPrevious: page > 1 ? () => setState(() => page--) : null,
                onNext: page < 11 ? () => setState(() => page++) : null,
              ),
            ],
          );
        }),
      ));

      expect(find.text('508 notas'), findsOneWidget);
      expect(find.text('Página 1 de 11'), findsNWidgets(2));

      await tester.tap(find.byTooltip('Próxima página').first);
      await tester.pump();
      expect(find.text('Página 2 de 11'), findsNWidgets(2));

      await tester.tap(find.byTooltip('Página anterior').last);
      await tester.pump();
      expect(find.text('Página 1 de 11'), findsNWidgets(2));
    });
  });
}
