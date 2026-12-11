import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:task2026/design_system/taskflow_design_system.dart';
import 'package:task2026/widgets/segmento_form_dialog.dart';
import 'package:task2026/widgets/status_form_dialog.dart';
import 'package:task2026/features/media_albums/presentation/pages/status_album_form_dialog.dart';

void main() {
  group('Subetapa 1D — Validação Dark Mode nos FormDialogs preservados', () {
    for (final entry in <String, ThemeData>{
      'Claro': TaskFlowTheme.light(),
      'Escuro': TaskFlowTheme.dark(),
      'AXIA': TaskFlowTheme.axia(),
    }.entries) {
      testWidgets(
        'SegmentoFormDialog, StatusFormDialog e StatusAlbumFormDialog renderizam sem overflow no tema ${entry.key}',
        (tester) async {
          tester.view.physicalSize = const Size(1280, 800);
          tester.view.devicePixelRatio = 1.0;
          addTearDown(tester.view.resetPhysicalSize);
          addTearDown(tester.view.resetDevicePixelRatio);

          await tester.pumpWidget(
            MaterialApp(
              theme: entry.value,
              home: const Scaffold(body: SegmentoFormDialog()),
            ),
          );
          await tester.pumpAndSettle();
          expect(find.byType(TFFormDialog), findsOneWidget);

          await tester.pumpWidget(
            MaterialApp(
              theme: entry.value,
              home: const Scaffold(body: StatusFormDialog()),
            ),
          );
          await tester.pumpAndSettle();
          expect(find.byType(TFFormDialog), findsOneWidget);

          await tester.pumpWidget(
            MaterialApp(
              theme: entry.value,
              home: const Scaffold(body: StatusAlbumFormDialog()),
            ),
          );
          await tester.pumpAndSettle();
          expect(find.byType(TFFormDialog), findsOneWidget);
        },
      );
    }
  });
}
