import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:task2026/design_system/taskflow_design_system.dart';
import 'package:task2026/models/anexo.dart';
import 'package:task2026/services/anexo_service.dart';
import 'package:task2026/services/theme_service.dart';
import 'package:task2026/widgets/anexos_section.dart';

class _FakeAnexoService implements AnexoService {
  _FakeAnexoService({
    List<Anexo>? initialAnexos,
    this.loadError,
  }) : anexos = List<Anexo>.from(initialAnexos ?? const []);

  List<Anexo> anexos;
  Object? loadError;
  int getAnexosCalls = 0;
  final List<Anexo> deletedAnexos = [];
  final List<Anexo> downloadedAnexos = [];
  final List<Anexo> signedUrlRequests = [];

  @override
  Future<List<Anexo>> getAnexosByTaskId(
    String taskId, {
    bool propagarFalha = false,
  }) async {
    getAnexosCalls++;
    await Future<void>.value();
    if (loadError != null) {
      throw loadError!;
    }
    return List<Anexo>.from(anexos);
  }

  @override
  Future<void> deleteAnexo(Anexo anexo) async {
    await Future<void>.value();
    deletedAnexos.add(anexo);
    anexos.removeWhere((item) => item.id == anexo.id);
  }

  @override
  Future<Uint8List> downloadAnexo(Anexo anexo) async {
    await Future<void>.value();
    downloadedAnexos.add(anexo);
    return Uint8List.fromList([1, 2, 3, 4]);
  }

  @override
  Future<String> getSignedUrl(
    Anexo anexo, {
    Duration expiresIn = const Duration(days: 7),
  }) async {
    await Future<void>.value();
    signedUrlRequests.add(anexo);
    return 'https://example.invalid/signed/${anexo.caminhoArquivo}';
  }

  @override
  String getPublicUrl(Anexo anexo) {
    return 'https://example.invalid/public/${anexo.caminhoArquivo}';
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

Anexo _docAnexo(String id, String nomeArquivo, {int tamanhoBytes = 245760}) {
  return Anexo(
    id: id,
    taskId: 'task-ui-ativ-012',
    nomeArquivo: nomeArquivo,
    tipoArquivo: 'documento',
    caminhoArquivo: 'task-ui-ativ-012/$nomeArquivo',
    tamanhoBytes: tamanhoBytes,
    mimeType: 'application/pdf',
  );
}

Future<void> _pumpAnexosSection(
  WidgetTester tester, {
  required Size viewport,
  required double textScale,
  required AnexoService service,
  ThemeData? theme,
  bool isEditing = true,
  EdgeInsets padding = const EdgeInsets.all(16),
}) async {
  tester.view.physicalSize = viewport;
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);

  await tester.pumpWidget(
    MaterialApp(
      theme: theme ?? ThemeService.getThemeData(AppTheme.light),
      builder: (context, child) {
        final mq = MediaQuery.of(context);
        return MediaQuery(
          data: mq.copyWith(textScaler: TextScaler.linear(textScale)),
          child: child!,
        );
      },
      home: Scaffold(
        body: SingleChildScrollView(
          padding: padding,
          child: AnexosSection(
            taskId: 'task-ui-ativ-012',
            isEditing: isEditing,
            anexoService: service,
          ),
        ),
      ),
    ),
  );
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 300));
}

void main() {
  const longFilename =
      'Relatorio_tecnico_inspecao_preventiva_subestacao_TSD_transformador_05T2_revisao_2026_final.pdf';

  group('UI-ATIV-012 — AnexosSection no Tema Claro', () {
    for (final spec in <(String, Size, double)>[
      ('celular 360px @1.6x', const Size(360, 800), 1.6),
      ('celular 390px @1.6x', const Size(390, 844), 1.6),
      ('desktop 1440px @1.0x', const Size(1440, 900), 1.0),
    ]) {
      testWidgets('Estado vazio sem overflow em ${spec.$1}', (tester) async {
        final fake = _FakeAnexoService(initialAnexos: const []);

        await _pumpAnexosSection(
          tester,
          viewport: spec.$2,
          textScale: spec.$3,
          service: fake,
        );

        expect(tester.takeException(), isNull);
        expect(fake.getAnexosCalls, 1);
        expect(find.text('Anexos'), findsOneWidget);
        expect(find.text('Adicionar arquivo'), findsOneWidget);
        expect(find.text('Nenhum arquivo anexado'), findsOneWidget);
        expect(
          tester.getRect(find.text('Adicionar arquivo')).right,
          lessThanOrEqualTo(spec.$2.width),
        );
      });

      testWidgets('Estado de erro exibe SnackBar sem overflow em ${spec.$1}', (
        tester,
      ) async {
        final fake = _FakeAnexoService(
          loadError: Exception('Falha simulada ao carregar anexos'),
        );

        await _pumpAnexosSection(
          tester,
          viewport: spec.$2,
          textScale: spec.$3,
          service: fake,
        );

        expect(tester.takeException(), isNull);
        expect(fake.getAnexosCalls, 1);
        expect(find.byType(SnackBar), findsOneWidget);
        expect(
          find.textContaining('Erro ao carregar anexos:'),
          findsOneWidget,
        );
        expect(find.text('Nenhum arquivo anexado'), findsOneWidget);
      });

      testWidgets(
        'Lista com nome longo melhora leitura e alcance das ações em ${spec.$1}',
        (tester) async {
          final fake = _FakeAnexoService(
            initialAnexos: [
              _docAnexo('anexo-longo', longFilename, tamanhoBytes: 1548576),
            ],
          );

          await _pumpAnexosSection(
            tester,
            viewport: spec.$2,
            textScale: spec.$3,
            service: fake,
          );

          expect(tester.takeException(), isNull);

          final titleFinder = find.text(longFilename);
          expect(titleFinder, findsOneWidget);
          final titleWidget = tester.widget<Text>(titleFinder);
          final titleRect = tester.getRect(titleFinder);

          final viewBtn = find.byTooltip('Visualizar');
          final downloadBtn = find.byTooltip('Download');
          final deleteBtn = find.byTooltip('Excluir');
          expect(viewBtn, findsOneWidget);
          expect(downloadBtn, findsOneWidget);
          expect(deleteBtn, findsOneWidget);

          expect(
            tester.getRect(viewBtn).right,
            lessThanOrEqualTo(spec.$2.width),
          );
          expect(
            tester.getRect(downloadBtn).right,
            lessThanOrEqualTo(spec.$2.width),
          );
          expect(
            tester.getRect(deleteBtn).right,
            lessThanOrEqualTo(spec.$2.width),
          );

          if (spec.$2.width < TFBreakpoints.xs) {
            expect(find.byType(ListTile), findsNothing);
            expect(
              titleRect.width,
              greaterThanOrEqualTo(spec.$2.width - 120),
              reason:
                  'No Claro estreito (${spec.$1}), o nome longo não deve ser espremido pelas três ações na mesma linha.',
            );
            expect(titleWidget.maxLines, 2);
            expect(titleWidget.softWrap, isTrue);
            expect(
              tester.getRect(viewBtn).top,
              greaterThanOrEqualTo(titleRect.bottom),
              reason: 'As ações devem quebrar para linha dedicada abaixo do texto.',
            );

            final titleTooltipFinder = find.ancestor(
              of: titleFinder,
              matching: find.byType(Tooltip),
            );
            expect(titleTooltipFinder, findsOneWidget);
            expect(
              tester.widget<Tooltip>(titleTooltipFinder).message,
              longFilename,
            );
          } else {
            expect(find.byType(ListTile), findsOneWidget);
            expect(titleWidget.maxLines, 1);
            expect(titleRect.width, greaterThan(400));
          }
        },
      );

      testWidgets('Rolagem alcança o último anexo sem overflow em ${spec.$1}', (
        tester,
      ) async {
        final items = List<Anexo>.generate(
          8,
          (i) => _docAnexo(
            'anexo-$i',
            'Anexo_${(i + 1).toString().padLeft(2, '0')}_relatorio_manutencao_subestacao_TSD.pdf',
            tamanhoBytes: (i + 1) * 102400,
          ),
        );
        final fake = _FakeAnexoService(initialAnexos: items);

        await _pumpAnexosSection(
          tester,
          viewport: spec.$2,
          textScale: spec.$3,
          service: fake,
        );

        expect(tester.takeException(), isNull);
        expect(find.text(items.first.nomeArquivo), findsOneWidget);

        final listViewFinder = find.byType(ListView);
        expect(listViewFinder, findsOneWidget);
        if (spec.$2.width < TFBreakpoints.xs) {
          expect(find.byType(Scrollbar), findsOneWidget);
        }

        await tester.scrollUntilVisible(
          find.text(items.last.nomeArquivo),
          120,
          scrollable: find.descendant(
            of: listViewFinder,
            matching: find.byType(Scrollable),
          ),
        );
        await tester.pump(const Duration(milliseconds: 300));

        expect(tester.takeException(), isNull);
        expect(find.text(items.last.nomeArquivo), findsOneWidget);
        expect(find.byTooltip('Visualizar'), findsWidgets);
        expect(find.byTooltip('Download'), findsWidgets);
        expect(find.byTooltip('Excluir'), findsWidgets);
      });
    }

    testWidgets(
      'Download simulado preserva fluxo no celular 360px @1.6x',
      (tester) async {
        final anexo = _docAnexo('anexo-download', longFilename);
        final fake = _FakeAnexoService(initialAnexos: [anexo]);

        await _pumpAnexosSection(
          tester,
          viewport: const Size(360, 800),
          textScale: 1.6,
          service: fake,
        );

        await tester.tap(find.byTooltip('Download'));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 300));

        expect(tester.takeException(), isNull);
        expect(fake.signedUrlRequests.length, 1);
        expect(fake.downloadedAnexos.length, 1);
        expect(find.text('Download iniciado'), findsOneWidget);
      },
    );

    testWidgets(
      'Exclusão simulada preserva diálogo, remoção e recarga no celular 360px @1.6x',
      (tester) async {
        final anexo = _docAnexo('anexo-exclusao', longFilename);
        final fake = _FakeAnexoService(initialAnexos: [anexo]);

        await _pumpAnexosSection(
          tester,
          viewport: const Size(360, 800),
          textScale: 1.6,
          service: fake,
        );

        await tester.tap(find.byTooltip('Excluir'));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 300));
        expect(find.text('Confirmar exclusão'), findsOneWidget);

        await tester.tap(find.widgetWithText(TextButton, 'Excluir'));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 300));

        expect(tester.takeException(), isNull);
        expect(fake.deletedAnexos.length, 1);
        expect(fake.deletedAnexos.first.id, anexo.id);
        expect(find.text('Arquivo excluído com sucesso!'), findsOneWidget);
        expect(find.text('Nenhum arquivo anexado'), findsOneWidget);
      },
    );

    testWidgets(
      'Nome completo acessível por Tooltip e semântica no Claro compacto 390px @1.6x',
      (tester) async {
        final fake = _FakeAnexoService(
          initialAnexos: [
            _docAnexo('anexo-tooltip', longFilename, tamanhoBytes: 2097152),
          ],
        );

        await _pumpAnexosSection(
          tester,
          viewport: const Size(390, 844),
          textScale: 1.6,
          service: fake,
        );

        final titleFinder = find.text(longFilename);
        expect(titleFinder, findsOneWidget);

        final titleText = tester.widget<Text>(titleFinder);
        expect(titleText.maxLines, 2);
        expect(titleText.overflow, TextOverflow.ellipsis);

        final titleTooltipFinder = find.ancestor(
          of: titleFinder,
          matching: find.byType(Tooltip),
        );
        expect(titleTooltipFinder, findsOneWidget);
        expect(
          tester.widget<Tooltip>(titleTooltipFinder).message,
          longFilename,
        );

        final semanticsHandle = tester.ensureSemantics();
        try {
          await tester.pump();
          final titleSemantics = tester.getSemantics(titleFinder);
          expect(titleSemantics.label, contains(longFilename));
          final tooltipSemantics = tester.getSemantics(titleTooltipFinder);
          expect(tooltipSemantics.tooltip, longFilename);
        } finally {
          semanticsHandle.dispose();
        }

        // Toque no nome truncado abre o Tooltip exibindo o nome completo
        await tester.tap(titleFinder);
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 200));

        expect(tester.takeException(), isNull);
        expect(find.text(longFilename), findsNWidgets(2));

        // Avança tempo para dispensar o overlay do Tooltip antes do fim do teste
        await tester.pump(const Duration(seconds: 2));
      },
    );

    for (final entry in <(String, AppTheme)>[
      ('Escuro', AppTheme.dark),
      ('AXIA', AppTheme.axia),
    ]) {
      testWidgets(
        'Regressão: tema ${entry.$1} preserva composição e tipografia legadas mesmo em 390px @1.6x',
        (tester) async {
          final fake = _FakeAnexoService(
            initialAnexos: [
              _docAnexo('anexo-legado', longFilename, tamanhoBytes: 512000),
            ],
          );

          await _pumpAnexosSection(
            tester,
            viewport: const Size(390, 844),
            textScale: 1.6,
            service: fake,
            theme: ThemeService.getThemeData(entry.$2),
          );

          expect(tester.takeException(), isNull);

          // Mantém ListTile legado em linha única (sem layout compacto nem Scrollbar do Claro)
          expect(find.byType(ListTile), findsOneWidget);
          expect(find.byType(Scrollbar), findsNothing);

          // Mantém tipografia legada no cabeçalho e no item (sem TFTypography/height/tabularFigures)
          final headerText = tester.widget<Text>(find.text('Anexos'));
          expect(headerText.style?.fontSize, 14);
          expect(headerText.style?.fontWeight, FontWeight.w600);
          expect(headerText.style?.height, isNull);
          expect(headerText.style?.fontFeatures, isNull);

          final titleText = tester.widget<Text>(find.text(longFilename));
          expect(titleText.maxLines, 1);
          expect(titleText.style?.fontSize, 13);
          expect(titleText.style?.height, isNull);
          expect(titleText.style?.fontFeatures, isNull);

          // Ações permanecem presentes sem alterar callbacks/tooltips
          expect(find.byTooltip('Visualizar'), findsOneWidget);
          expect(find.byTooltip('Download'), findsOneWidget);
          expect(find.byTooltip('Excluir'), findsOneWidget);
        },
      );
    }
  });
}
