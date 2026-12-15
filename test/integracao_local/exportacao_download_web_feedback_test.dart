import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:task2026/design_system/taskflow_design_system.dart';
import 'package:task2026/utils/file_export_helper.dart';

import 'captura_r3.dart';

void main() {
  for (final size in [const Size(1440, 900), const Size(390, 844)]) {
    testWidgets(
      'download web distingue a solicitação do salvamento em ${size.width}',
      (tester) async {
        tester.view.devicePixelRatio = 1;
        tester.view.physicalSize = size;
        addTearDown(tester.view.resetDevicePixelRatio);
        addTearDown(tester.view.resetPhysicalSize);
        await prepararCapturaR3(tester);
        await tester.pumpWidget(
          MaterialApp(
            debugShowCheckedModeBanner: false,
            theme: TaskFlowTheme.light(),
            home: Scaffold(
              body: Builder(
                builder: (context) => TextButton(
                  onPressed: () => FileExportHelper.showExportSuccessDialog(
                    context,
                    const ExportResult(
                      success: true,
                      filename: 'programacao_teste.csv',
                      pathOrLocation: '',
                      browserDownloadRequested: true,
                    ),
                    itemsCount: 1,
                    formatName: 'CSV (.csv)',
                  ),
                  child: const Text('Exportar CSV'),
                ),
              ),
            ),
          ),
        );
        await tester.tap(find.text('Exportar CSV'));
        await tester.pumpAndSettle();

        expect(find.text('Download solicitado'), findsOneWidget);
        expect(find.text('Nome sugerido'), findsOneWidget);
        expect(find.text('programacao_teste.csv'), findsOneWidget);
        expect(find.text('Exportação Concluída'), findsNothing);
        expect(find.text('Local de salvamento:'), findsNothing);
        expect(find.textContaining('exportada com sucesso'), findsNothing);
        expect(find.text('Abrir Arquivo'), findsNothing);
        await capturarR3(tester, 'csv-download-solicitado', pasta: 'r7');
        await tester.tap(find.text('OK'));
        await tester.pumpAndSettle();
        expect(find.text('Download solicitado'), findsNothing);
      },
    );
  }
}
