import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:task2026/design_system/taskflow_design_system.dart';
import 'package:task2026/main.dart' show showExportProgramacaoFormatDialog;

class _ExportDialogTestFixture extends StatefulWidget {
  final ThemeData theme;
  final double textScale;
  final void Function(String? format) onResult;

  const _ExportDialogTestFixture({
    required this.theme,
    required this.textScale,
    required this.onResult,
  });

  @override
  State<_ExportDialogTestFixture> createState() =>
      _ExportDialogTestFixtureState();
}

class _ExportDialogTestFixtureState extends State<_ExportDialogTestFixture> {
  // Fixture fictícia em memória — nenhum arquivo real é gerado ou gravado.
  final List<String> _fictitiousTasks = const [
    'Inspeção Linha Norte 01',
    'Manutenção Preventiva Subestação Sul',
  ];

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      theme: widget.theme,
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(context).copyWith(
          textScaler: TextScaler.linear(widget.textScale),
        ),
        child: child!,
      ),
      home: Scaffold(
        body: Builder(
          builder: (context) => Center(
            child: ElevatedButton(
              onPressed: () async {
                if (_fictitiousTasks.isEmpty) return;
                final formato = await showExportProgramacaoFormatDialog(context);
                widget.onResult(formato);
              },
              child: const Text('Abrir exportação'),
            ),
          ),
        ),
      ),
    );
  }
}

Future<void> _tapVisible(WidgetTester tester, Finder target) async {
  expect(target, findsOneWidget);
  await tester.ensureVisible(target);
  await tester.pumpAndSettle();
  expect(target.hitTestable(), findsOneWidget);
  await tester.tap(target.hitTestable());
  await tester.pumpAndSettle();
}

Future<({bool completed, String? value})> _runExportDialogFlow(
  WidgetTester tester, {
  required ThemeData theme,
  required Size viewportSize,
  double textScale = 1.0,
  required Future<void> Function(Finder dialog) onDialogOpen,
}) async {
  tester.view.physicalSize = viewportSize;
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);

  var completed = false;
  String? selectedFormat;

  await tester.pumpWidget(
    _ExportDialogTestFixture(
      theme: theme,
      textScale: textScale,
      onResult: (value) {
        selectedFormat = value;
        completed = true;
      },
    ),
  );
  await tester.pumpAndSettle();

  final overflowErrors = <String>{};
  final previousOnError = FlutterError.onError;
  FlutterError.onError = (details) {
    final firstLine = details.exceptionAsString().split('\n').first;
    if (firstLine.startsWith('A RenderFlex overflowed')) {
      overflowErrors.add(firstLine);
    } else {
      previousOnError?.call(details);
    }
  };

  try {
    await _tapVisible(tester, find.text('Abrir exportação'));
    final dialog = find.byType(Dialog);
    expect(dialog, findsOneWidget);
    await onDialogOpen(dialog);
    expect(overflowErrors, isEmpty, reason: 'Sem overflow no diálogo de formato');
  } finally {
    FlutterError.onError = previousOnError;
  }

  expect(tester.takeException(), isNull);
  return (completed: completed, value: selectedFormat);
}

void main() {
  const claroLayouts = <({
    String name,
    Size size,
    double textScale,
    bool expectStacked,
  })>[
    (
      name: '320x640/200%',
      size: Size(320, 640),
      textScale: 2.0,
      expectStacked: true,
    ),
    (
      name: '390x844/100%',
      size: Size(390, 844),
      textScale: 1.0,
      expectStacked: true,
    ),
    (
      name: '390x844/160%',
      size: Size(390, 844),
      textScale: 1.6,
      expectStacked: true,
    ),
    (
      name: '768x900/160%',
      size: Size(768, 900),
      textScale: 1.6,
      expectStacked: true,
    ),
    (
      name: '1440x900/100%',
      size: Size(1440, 900),
      textScale: 1.0,
      expectStacked: false,
    ),
  ];

  group('showExportProgramacaoFormatDialog — Tema Claro', () {
    for (final layout in claroLayouts) {
      testWidgets(
        'título, hierarquia e alcance das 4 ações em ${layout.name}',
        (tester) async {
          final result = await _runExportDialogFlow(
            tester,
            theme: TaskFlowTheme.light(),
            viewportSize: layout.size,
            textScale: layout.textScale,
            onDialogOpen: (dialog) async {
              expect(find.byType(AlertDialog), findsNothing);

              Finder textInDialog(String label) => find.descendant(
                    of: dialog,
                    matching: find.text(label),
                  );

              final titleFinder = textInDialog('Exportar Programação');
              expect(titleFinder, findsOneWidget);
              expect(
                textInDialog(
                  'Escolha o formato desejado para exportar as atividades:',
                ),
                findsOneWidget,
              );

              // Preserva escala de texto sem encolher ou truncar o título.
              final titleElement = tester.element(titleFinder);
              expect(
                MediaQuery.textScalerOf(titleElement).scale(1.0),
                equals(layout.textScale),
              );
              expect(
                find.ancestor(
                  of: titleFinder,
                  matching: find.byType(FittedBox),
                ),
                findsNothing,
              );
              final titleWidget = tester.widget<Text>(titleFinder);
              expect(titleWidget.softWrap, isTrue);
              expect(titleWidget.maxLines, isNull);
              expect(titleWidget.overflow, isNull);

              final titleRect = tester.getRect(titleFinder);
              expect(titleRect.left, greaterThanOrEqualTo(0.0));
              expect(titleRect.right, lessThanOrEqualTo(layout.size.width));

              // Identidade navy preservada no ícone do cabeçalho.
              final headerIcon = tester.widget<Icon>(
                find.descendant(
                  of: dialog,
                  matching: find.byIcon(Icons.file_download_outlined),
                ),
              );
              expect(headerIcon.color, equals(TFPrimitiveColors.navy800));

              // Hierarquia e disposição dos 3 formatos + Cancelar.
              final csvBtn = find.ancestor(
                of: textInDialog('CSV'),
                matching: find.byType(OutlinedButton),
              );
              final excelBtn = find.ancestor(
                of: textInDialog('Excel (.xlsx)'),
                matching: find.byType(OutlinedButton),
              );
              final pdfBtn = find.ancestor(
                of: textInDialog('PDF'),
                matching: find.byType(OutlinedButton),
              );
              final cancelBtn = find.ancestor(
                of: textInDialog('Cancelar'),
                matching: find.byType(TextButton),
              );

              expect(csvBtn, findsOneWidget);
              expect(excelBtn, findsOneWidget);
              expect(pdfBtn, findsOneWidget);
              expect(cancelBtn, findsOneWidget);

              final csvRect = tester.getRect(csvBtn);
              final excelRect = tester.getRect(excelBtn);
              final pdfRect = tester.getRect(pdfBtn);
              final cancelRect = tester.getRect(cancelBtn);

              if (layout.expectStacked) {
                expect(csvRect.bottom, lessThanOrEqualTo(excelRect.top));
                expect(excelRect.bottom, lessThanOrEqualTo(pdfRect.top));
              } else {
                expect(csvRect.top, closeTo(excelRect.top, 0.5));
                expect(excelRect.top, closeTo(pdfRect.top, 0.5));
                expect(csvRect.height, closeTo(excelRect.height, 0.5));
                expect(excelRect.height, closeTo(pdfRect.height, 0.5));
                expect(csvRect.right, lessThanOrEqualTo(excelRect.left));
                expect(excelRect.right, lessThanOrEqualTo(pdfRect.left));
                expect(cancelRect.top, greaterThan(csvRect.bottom));
              }

              // Alcance e contenção na viewport para todas as 4 ações.
              final viewport = Offset.zero & layout.size;
              for (final label in const [
                'CSV',
                'Excel (.xlsx)',
                'PDF',
                'Cancelar',
              ]) {
                final control = textInDialog(label);
                expect(control, findsOneWidget);
                await tester.ensureVisible(control);
                await tester.pumpAndSettle();
                expect(control.hitTestable(), findsOneWidget, reason: label);
                final box = tester.getRect(control);
                expect(
                  viewport.contains(box.topLeft),
                  isTrue,
                  reason: '$label inicia dentro da viewport em ${layout.name}',
                );
                expect(
                  viewport.contains(box.bottomRight.translate(-0.1, -0.1)),
                  isTrue,
                  reason: '$label termina dentro da viewport em ${layout.name}',
                );
              }

              await _tapVisible(tester, textInDialog('Cancelar'));
              expect(find.byType(Dialog), findsNothing);
            },
          );

          expect(result.completed, isTrue);
          expect(result.value, isNull);
        },
      );
    }

    testWidgets(
      'retorna CSV, Excel, PDF e null sem acionar arquivo real em 1440x900/100% e 320x640/200%',
      (tester) async {
        const returnCases = <({String label, String? expected})>[
          (label: 'CSV', expected: 'CSV'),
          (label: 'Excel (.xlsx)', expected: 'Excel'),
          (label: 'PDF', expected: 'PDF'),
          (label: 'Cancelar', expected: null),
        ];

        const viewports = <({Size size, double textScale})>[
          (size: Size(1440, 900), textScale: 1.0),
          (size: Size(320, 640), textScale: 2.0),
        ];

        for (final vp in viewports) {
          for (final testCase in returnCases) {
            final result = await _runExportDialogFlow(
              tester,
              theme: TaskFlowTheme.light(),
              viewportSize: vp.size,
              textScale: vp.textScale,
              onDialogOpen: (dialog) async {
                final target = find.descendant(
                  of: dialog,
                  matching: find.text(testCase.label),
                );
                await _tapVisible(tester, target);
                expect(find.byType(Dialog), findsNothing);
              },
            );

            expect(result.completed, isTrue);
            expect(result.value, equals(testCase.expected));
          }
        }
      },
    );
  });

  group('showExportProgramacaoFormatDialog — Preservação Escuro e AXIA', () {
    for (final entry in <({String name, ThemeData theme})>[
      (name: 'Escuro', theme: TaskFlowTheme.dark()),
      (name: 'AXIA', theme: TaskFlowTheme.axia()),
    ]) {
      testWidgets(
        'preserva AlertDialog legado e retornos no tema ${entry.name}',
        (tester) async {
          const returnCases = <({String label, String? expected})>[
            (label: 'CSV', expected: 'CSV'),
            (label: 'Excel (.xlsx)', expected: 'Excel'),
            (label: 'PDF', expected: 'PDF'),
            (label: 'Cancelar', expected: null),
          ];

          for (final testCase in returnCases) {
            final result = await _runExportDialogFlow(
              tester,
              theme: entry.theme,
              viewportSize: const Size(1440, 900),
              onDialogOpen: (dialog) async {
                expect(find.byType(AlertDialog), findsOneWidget);
                expect(find.byType(OutlinedButton), findsNothing);

                final icon = tester.widget<Icon>(
                  find.descendant(
                    of: dialog,
                    matching: find.byIcon(Icons.file_download_outlined),
                  ),
                );
                expect(icon.color, equals(Colors.blue));

                final target = find.descendant(
                  of: dialog,
                  matching: find.text(testCase.label),
                );
                await _tapVisible(tester, target);
                expect(find.byType(Dialog), findsNothing);
              },
            );

            expect(result.completed, isTrue);
            expect(result.value, equals(testCase.expected));
          }
        },
      );
    }
  });
}
