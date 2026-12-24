import 'dart:async';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:task2026/design_system/theme/taskflow_theme_extension.dart';
import 'package:task2026/models/nota_historico_tecnico.dart';
import 'package:task2026/models/nota_historico_visual.dart';
import 'package:task2026/models/nota_sap.dart';
import 'package:task2026/models/nota_sap_analise.dart';
import 'package:task2026/models/nota_sap_analise_evidencia.dart';
import 'package:task2026/services/nota_historico_tecnico_service.dart';
import 'package:task2026/services/nota_historico_visual_service.dart';
import 'package:task2026/services/nota_sap_analise_service.dart';
import 'package:task2026/services/nota_sap_pdf_export_service.dart';
import 'package:task2026/services/theme_service.dart';
import 'package:task2026/utils/export_result.dart';
import 'package:task2026/widgets/nota_workspace/nota_workspace_attachments_tab.dart';
import 'package:task2026/widgets/nota_workspace/nota_workspace_pdf_export_controls.dart';

class _FakeAnaliseService extends Fake implements NotaSapAnaliseService {
  _FakeAnaliseService({
    this.anexos = const [],
    this.usosNaAnalise = const {},
    this.onListarAnexos,
  });

  final List<NotaSapAnexo> anexos;
  final Map<String, List<NotaTipoVinculoEvidencia>> usosNaAnalise;
  final Future<List<NotaSapAnexo>> Function(String notaSapId)? onListarAnexos;

  @override
  Future<List<NotaSapAnexo>> listarAnexos(String notaSapId) async {
    if (onListarAnexos != null) {
      return onListarAnexos!(notaSapId);
    }
    return List<NotaSapAnexo>.from(anexos);
  }

  @override
  Future<Map<String, List<NotaTipoVinculoEvidencia>>> buscarUsoDosAnexos(
    String notaSapId,
  ) async {
    return usosNaAnalise;
  }

  @override
  Future<Map<String, List<NotaTipoVinculoEvidencia>>>
      buscarUsoDosAnexosHistoricos(String notaSapId) async {
    return const {};
  }
}

class _FakeHistoricoService extends Fake implements NotaHistoricoTecnicoService {
  _FakeHistoricoService({
    required this.onBuscarHistorico,
  });

  final Future<ResultadoHistoricoSalaPdf> Function(NotaSAP referencia)
      onBuscarHistorico;

  int buscarCalls = 0;

  @override
  Future<ResultadoHistoricoSalaPdf> buscarHistoricoDaSalaParaPdf(
    NotaSAP referencia,
  ) {
    buscarCalls++;
    return onBuscarHistorico(referencia);
  }

  @override
  Future<NotaHistoricoTecnicoResultado> carregarHistoricoAtivoUtil({
    required NotaSAP notaReferencia,
    bool forceRefresh = false,
  }) async {
    return NotaHistoricoTecnicoResultado(
      notaReferencia: notaReferencia,
      calculadoEm: DateTime(2026, 3, 15),
      carregandoSimilares: false,
      carregandoLocalAmplo: false,
    );
  }

  @override
  Future<NotaHistoricoTecnicoResultado> carregarSimilaresAssincrono(
    NotaHistoricoTecnicoResultado resultadoAtual, {
    bool forceRefresh = false,
  }) async {
    return resultadoAtual.copyWith(carregandoSimilares: false);
  }

  @override
  Future<NotaHistoricoTecnicoResultado> carregarLocalAmploAssincrono(
    NotaHistoricoTecnicoResultado resultadoAtual,
  ) async {
    return resultadoAtual.copyWith(carregandoLocalAmplo: false);
  }

  @override
  Future<NotaHistoricoTecnicoItem> carregarDetalhesLazy(
    NotaHistoricoTecnicoItem item,
  ) async {
    return item;
  }
}

class _FakeHistoricoVisualService extends Fake
    implements NotaHistoricoVisualService {
  @override
  Future<HistoricoVisualResultado> buscarHistoricoVisual(
    NotaSAP nota, {
    int limitePorNivel = 100,
  }) async {
    return HistoricoVisualResultado.vazio(localNome: nota.local);
  }
}

class _FakePdfExportService extends NotaSapPdfExportService {
  _FakePdfExportService({
    Future<Uint8List> Function({
      required NotaSAP notaAtual,
      required ResultadoHistoricoSalaPdf historicoSala,
      required List<NotaSapAnexo> anexosNotaAtual,
    })? onGerarPdf,
  }) : _onGerarPdf = onGerarPdf;

  final Future<Uint8List> Function({
    required NotaSAP notaAtual,
    required ResultadoHistoricoSalaPdf historicoSala,
    required List<NotaSapAnexo> anexosNotaAtual,
  })? _onGerarPdf;

  int gerarCalls = 0;
  NotaSAP? ultimaNotaRecebida;
  List<NotaSapAnexo>? ultimosAnexosRecebidos;

  @override
  Future<Uint8List> gerarPdfNotaComHistorico({
    required NotaSAP notaAtual,
    required ResultadoHistoricoSalaPdf historicoSala,
    List<NotaSapAnexo> anexosNotaAtual = const [],
    DateTime? geradoEm,
    pw.Font? fonteRegular,
    pw.Font? fonteBold,
  }) async {
    gerarCalls++;
    ultimaNotaRecebida = notaAtual;
    ultimosAnexosRecebidos = List<NotaSapAnexo>.from(anexosNotaAtual);
    if (_onGerarPdf != null) {
      return _onGerarPdf(
        notaAtual: notaAtual,
        historicoSala: historicoSala,
        anexosNotaAtual: anexosNotaAtual,
      );
    }
    return Uint8List.fromList('%PDF-1.4\nFAKE_PDF_BYTES\n%%EOF'.codeUnits);
  }
}

NotaSAP _criarNotaExemplo() {
  return NotaSAP(
    id: 'nota-100',
    nota: '2000456789',
    tipo: 'NM',
    descricao: 'Vibração anormal no transformador auxiliar T1',
    localInstalacao: 'SE-ABC-01-SALA02-TR01',
    local: 'SE ABC',
    sala: 'SALA 02',
    equipamento: 'TR-01',
    statusSistema: 'MSPR',
    textPrioridade: 'Alta',
    criadoEm: DateTime(2026, 3, 15, 10, 30),
  );
}

List<NotaSapAnexo> _criarAnexosExemplo() {
  return [
    NotaSapAnexo(
      id: 'anexo-1',
      notaSapId: 'nota-100',
      nomeArquivo: 'laudo_termografia.pdf',
      nomeOriginal: 'Laudo Termografia T1.pdf',
      tipoArquivo: NotaAnexoTipo.pdf,
      caminhoArquivo: 'notas/nota-100/laudo_termografia.pdf',
      tamanhoBytes: 120000,
      mimeType: 'application/pdf',
      origem: 'SAP',
      relevanteAnalise: true,
      createdAt: DateTime(2026, 3, 15, 11, 0),
    ),
    NotaSapAnexo(
      id: 'anexo-2',
      notaSapId: 'nota-100',
      nomeArquivo: 'relatorio_campo.pdf',
      nomeOriginal: 'Relatório Campo Sala 02.pdf',
      tipoArquivo: NotaAnexoTipo.pdf,
      caminhoArquivo: 'notas/nota-100/relatorio_campo.pdf',
      tamanhoBytes: 64000,
      mimeType: 'application/pdf',
      origem: 'TASKFLOW',
      relevanteAnalise: false,
      createdAt: DateTime(2026, 3, 14, 9, 15),
    ),
  ];
}

ResultadoHistoricoSalaPdf _criarHistoricoValido() {
  return ResultadoHistoricoSalaPdf(
    status: StatusHistoricoSalaPdf.carregado,
    chaveInstalacao: 'SE-ABC-01',
    salaNormalizada: 'SALA 02',
    notas: [
      NotaSAP(
        id: 'nota-099',
        nota: '2000451111',
        descricao: 'Inspeção preventiva anterior na Sala 02',
        localInstalacao: 'SE-ABC-01-SALA02-TR01',
        sala: 'SALA 02',
        statusSistema: 'MSEN',
        criadoEm: DateTime(2026, 1, 10, 8, 0),
      ),
    ],
  );
}

void _expectNoWidgetFlexOverflow(WidgetTester tester) {
  final root = find.byType(NotaWorkspaceAttachmentsTab);
  expect(root, findsOneWidget);

  final flexDescendants = find.descendant(
    of: root,
    matching: find.byWidgetPredicate((widget) => widget is Flex),
  );
  expect(flexDescendants, findsAtLeastNWidgets(1));

  for (final element in flexDescendants.evaluate()) {
    expect(
      element.renderObject?.toStringShort(),
      isNot(contains('OVERFLOWING')),
      reason: 'Nenhum Flex da aba Anexos pode sofrer overflow.',
    );
  }
}

Future<void> _pumpTab(
  WidgetTester tester, {
  required double width,
  double height = 1400,
  double textScale = 1.0,
  AppTheme appTheme = AppTheme.light,
  required NotaSapAnaliseService analiseService,
  NotaSAP? nota,
  NotaHistoricoTecnicoService? historicoService,
  NotaHistoricoVisualService? historicoVisualService,
  NotaSapPdfExportService? pdfService,
  Future<ExportResult> Function({
    required Uint8List bytes,
    required String filename,
    required String mimeType,
    String? subject,
  })? exportBytesFn,
}) async {
  SharedPreferences.setMockInitialValues({});
  await ThemeService.saveTheme(appTheme);

  tester.view.physicalSize = Size(width, height);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(() {
    tester.view.resetPhysicalSize();
    tester.view.resetDevicePixelRatio();
  });

  await tester.pumpWidget(
    MaterialApp(
      theme: ThemeService.getThemeData(appTheme),
      builder: (context, child) {
        final mediaQuery = MediaQuery.of(context);
        return MediaQuery(
          data: mediaQuery.copyWith(textScaler: TextScaler.linear(textScale)),
          child: child!,
        );
      },
      home: Scaffold(
        body: NotaWorkspaceAttachmentsTab(
          notaSapId: nota?.id ?? 'nota-100',
          service: analiseService,
          nota: nota,
          historicoTecnicoService: historicoService,
          historicoVisualService:
              historicoVisualService ?? _FakeHistoricoVisualService(),
          pdfExportService: pdfService,
          exportBytesFn: exportBytesFn,
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  tearDown(() async {
    SharedPreferences.setMockInitialValues({});
    await ThemeService.saveTheme(AppTheme.light);
  });

  group('NotaWorkspaceAttachmentsTab - Exportar PDF', () {
    testWidgets(
      'Desktop (1280px): botão Exportar PDF visível e funcional inclusive com anexos vazios',
      (tester) async {
        final nota = _criarNotaExemplo();
        final analiseService = _FakeAnaliseService(anexos: const []);
        final historicoService = _FakeHistoricoService(
          onBuscarHistorico: (_) async => _criarHistoricoValido(),
        );
        final pdfService = _FakePdfExportService();

        String? exportedMimeType;
        String? exportedFilename;
        Uint8List? exportedBytes;

        await _pumpTab(
          tester,
          width: 1280,
          height: 1000,
          analiseService: analiseService,
          nota: nota,
          historicoService: historicoService,
          pdfService: pdfService,
          exportBytesFn: ({
            required bytes,
            required filename,
            required mimeType,
            subject,
          }) async {
            exportedBytes = bytes;
            exportedFilename = filename;
            exportedMimeType = mimeType;
            return ExportResult(
              success: true,
              filename: filename,
              pathOrLocation: '/tmp/$filename',
            );
          },
        );

        _expectNoWidgetFlexOverflow(tester);
        expect(find.byType(NotaWorkspacePdfExportButton), findsOneWidget);
        expect(find.text('Exportar PDF'), findsOneWidget);

        await tester.tap(find.text('Exportar PDF'));
        await tester.pumpAndSettle();

        expect(historicoService.buscarCalls, 1);
        expect(pdfService.gerarCalls, 1);
        expect(pdfService.ultimosAnexosRecebidos, isEmpty);
        expect(exportedMimeType, 'application/pdf');
        expect(exportedFilename, startsWith('nota_sap_2000456789_'));
        expect(exportedFilename, endsWith('.pdf'));
        expect(exportedBytes, isNotEmpty);

        // Diálogo nativo de sucesso exibido e fechável
        expect(find.text('Exportação Concluída'), findsOneWidget);
        await tester.tap(find.text('OK'));
        await tester.pumpAndSettle();
      },
    );

    for (final width in [360.0, 390.0]) {
      testWidgets(
        'Claro estreito (${width.toInt()}px a 1,6x): botão Exportar PDF visível com anexos vazios, altura >= 44px e zero overflow',
        (tester) async {
          final nota = _criarNotaExemplo();
          final analiseService = _FakeAnaliseService(anexos: const []);
          final historicoService = _FakeHistoricoService(
            onBuscarHistorico: (_) async => _criarHistoricoValido(),
          );
          final pdfService = _FakePdfExportService();

          var exportCalls = 0;

          await _pumpTab(
            tester,
            width: width,
            height: 1600,
            textScale: 1.6,
            appTheme: AppTheme.light,
            analiseService: analiseService,
            nota: nota,
            historicoService: historicoService,
            pdfService: pdfService,
            exportBytesFn: ({
              required bytes,
              required filename,
              required mimeType,
              subject,
            }) async {
              exportCalls++;
              return ExportResult(
                success: true,
                filename: filename,
                pathOrLocation: 'Downloads do navegador',
                browserDownloadRequested: true,
              );
            },
          );

          expect(tester.takeException(), isNull);
          _expectNoWidgetFlexOverflow(tester);

          final pdfBtnFinder = find.byType(NotaWorkspacePdfExportButton);
          final novoAnexoBtnFinder = find.ancestor(
            of: find.text('Novo Anexo'),
            matching: find.byWidgetPredicate((w) => w is ElevatedButton),
          );

          expect(pdfBtnFinder, findsOneWidget);
          expect(novoAnexoBtnFinder, findsOneWidget);

          final pdfRect = tester.getRect(pdfBtnFinder);
          final novoRect = tester.getRect(novoAnexoBtnFinder);

          expect(pdfRect.height, greaterThanOrEqualTo(44.0));
          expect(novoRect.height, greaterThanOrEqualTo(44.0));
          expect(pdfRect.left, greaterThanOrEqualTo(0));
          expect(pdfRect.right, lessThanOrEqualTo(width + 0.5));
          expect(pdfRect.top, greaterThanOrEqualTo(novoRect.bottom - 0.5));
          expect(pdfRect.overlaps(novoRect), isFalse);

          await tester.tap(pdfBtnFinder);
          await tester.pumpAndSettle();

          expect(exportCalls, 1);
          expect(find.text('Download solicitado'), findsOneWidget);
        },
      );
    }

    testWidgets(
      'Quando nota == null: botão Exportar PDF aparece desabilitado com Tooltip explicativo',
      (tester) async {
        final analiseService = _FakeAnaliseService(
          anexos: _criarAnexosExemplo(),
        );

        await _pumpTab(
          tester,
          width: 1280,
          height: 1000,
          analiseService: analiseService,
          nota: null,
        );

        final pdfOutlinedFinder = find.descendant(
          of: find.byType(NotaWorkspacePdfExportButton),
          matching: find.byType(OutlinedButton),
        );
        expect(pdfOutlinedFinder, findsOneWidget);
        expect(
          tester.widget<OutlinedButton>(pdfOutlinedFinder).onPressed,
          isNull,
        );

        final tooltipFinder = find.byTooltip(
          'Dados da nota indisponíveis para gerar o PDF.',
        );
        expect(tooltipFinder, findsOneWidget);
      },
    );

    testWidgets(
      'Estado de geração ("Gerando PDF...") bloqueia clique duplo/repetido e chama o serviço apenas 1 vez',
      (tester) async {
        final nota = _criarNotaExemplo();
        final analiseService = _FakeAnaliseService(
          anexos: _criarAnexosExemplo(),
        );
        final completer = Completer<ResultadoHistoricoSalaPdf>();
        final historicoService = _FakeHistoricoService(
          onBuscarHistorico: (_) => completer.future,
        );
        final pdfService = _FakePdfExportService();

        var exportCalls = 0;

        await _pumpTab(
          tester,
          width: 1280,
          height: 1000,
          analiseService: analiseService,
          nota: nota,
          historicoService: historicoService,
          pdfService: pdfService,
          exportBytesFn: ({
            required bytes,
            required filename,
            required mimeType,
            subject,
          }) async {
            exportCalls++;
            return ExportResult(
              success: true,
              filename: filename,
              pathOrLocation: 'Downloads do navegador',
              browserDownloadRequested: true,
            );
          },
        );

        // Primeiro clique inicia a geração
        await tester.tap(find.byType(NotaWorkspacePdfExportButton));
        await tester.pump();

        expect(find.text('Gerando PDF...'), findsOneWidget);
        expect(find.text('Exportar PDF'), findsNothing);
        expect(
          find.descendant(
            of: find.byType(NotaWorkspacePdfExportButton),
            matching: find.byType(CircularProgressIndicator),
          ),
          findsOneWidget,
        );

        final outlinedButton = tester.widget<OutlinedButton>(
          find.descendant(
            of: find.byType(NotaWorkspacePdfExportButton),
            matching: find.byType(OutlinedButton),
          ),
        );
        expect(outlinedButton.onPressed, isNull);

        // Tentativa de segundo clique rápido enquanto gera
        await tester.tap(
          find.byType(NotaWorkspacePdfExportButton),
          warnIfMissed: false,
        );
        await tester.pump();

        expect(historicoService.buscarCalls, 1);
        expect(pdfService.gerarCalls, 0);

        // Conclui o Completer e verifica resultado final
        completer.complete(_criarHistoricoValido());
        await tester.pumpAndSettle();

        expect(historicoService.buscarCalls, 1);
        expect(pdfService.gerarCalls, 1);
        expect(exportCalls, 1);
        expect(find.text('Exportar PDF'), findsOneWidget);
        expect(find.text('Download solicitado'), findsOneWidget);
      },
    );

    testWidgets(
      'Sucesso no navegador (browserDownloadRequested: true) exibe "Download solicitado" e "Nome sugerido", sem afirmar local nem "Exportação Concluída"',
      (tester) async {
        final nota = _criarNotaExemplo();
        final analiseService = _FakeAnaliseService(
          anexos: _criarAnexosExemplo(),
        );
        final historicoService = _FakeHistoricoService(
          onBuscarHistorico: (_) async => _criarHistoricoValido(),
        );
        final pdfService = _FakePdfExportService();

        late String nomeGerado;

        await _pumpTab(
          tester,
          width: 1280,
          height: 1000,
          analiseService: analiseService,
          nota: nota,
          historicoService: historicoService,
          pdfService: pdfService,
          exportBytesFn: ({
            required bytes,
            required filename,
            required mimeType,
            subject,
          }) async {
            nomeGerado = filename;
            return ExportResult(
              success: true,
              filename: filename,
              pathOrLocation: 'Pasta Downloads do navegador',
              browserDownloadRequested: true,
            );
          },
        );

        await tester.tap(find.text('Exportar PDF'));
        await tester.pumpAndSettle();

        expect(find.text('Download solicitado'), findsOneWidget);
        expect(
          find.text(
            'O navegador gerencia o salvamento. Confira o status nos downloads.',
          ),
          findsOneWidget,
        );
        expect(find.text('Nome sugerido'), findsOneWidget);
        expect(find.text(nomeGerado), findsOneWidget);

        // Não pode afirmar sucesso nativo nem caminho de salvamento
        expect(find.text('Exportação Concluída'), findsNothing);
        expect(find.text('Local de salvamento:'), findsNothing);
        expect(find.text('Pasta Downloads do navegador'), findsNothing);
      },
    );

    testWidgets(
      'Erro recuperável na consulta do histórico exibe aviso + "Tentar novamente" e conclui com sucesso na nova tentativa',
      (tester) async {
        final nota = _criarNotaExemplo();
        final analiseService = _FakeAnaliseService(
          anexos: _criarAnexosExemplo(),
        );
        var deveFalhar = true;
        final historicoService = _FakeHistoricoService(
          onBuscarHistorico: (_) async {
            if (deveFalhar) {
              throw const NotaHistoricoPdfException(
                'Não foi possível consultar o histórico da sala para o PDF.',
              );
            }
            return _criarHistoricoValido();
          },
        );
        final pdfService = _FakePdfExportService();

        var exportCalls = 0;

        await _pumpTab(
          tester,
          width: 1280,
          height: 1000,
          analiseService: analiseService,
          nota: nota,
          historicoService: historicoService,
          pdfService: pdfService,
          exportBytesFn: ({
            required bytes,
            required filename,
            required mimeType,
            subject,
          }) async {
            exportCalls++;
            return ExportResult(
              success: true,
              filename: filename,
              pathOrLocation: 'Downloads do navegador',
              browserDownloadRequested: true,
            );
          },
        );

        // Primeira tentativa falha
        await tester.tap(find.text('Exportar PDF'));
        await tester.pumpAndSettle();

        expect(find.byType(NotaWorkspacePdfExportErrorBanner), findsOneWidget);
        expect(
          find.text(
            'Não foi possível consultar o histórico da sala para o PDF.',
          ),
          findsOneWidget,
        );
        expect(find.text('Tentar novamente'), findsOneWidget);
        expect(exportCalls, 0);

        // Segunda tentativa via "Tentar novamente" sucede
        deveFalhar = false;
        await tester.tap(find.text('Tentar novamente'));
        await tester.pumpAndSettle();

        expect(historicoService.buscarCalls, 2);
        expect(pdfService.gerarCalls, 1);
        expect(exportCalls, 1);
        expect(find.byType(NotaWorkspacePdfExportErrorBanner), findsNothing);
        expect(find.text('Download solicitado'), findsOneWidget);
      },
    );

    testWidgets(
      'Erro recuperável na exportação (result.success == false) em Claro estreito 360px a 1,6x renderiza sem overflow e permite fechar o aviso',
      (tester) async {
        final nota = _criarNotaExemplo();
        final analiseService = _FakeAnaliseService(
          anexos: _criarAnexosExemplo(),
        );
        final historicoService = _FakeHistoricoService(
          onBuscarHistorico: (_) async => _criarHistoricoValido(),
        );
        final pdfService = _FakePdfExportService();

        await _pumpTab(
          tester,
          width: 360,
          height: 1600,
          textScale: 1.6,
          appTheme: AppTheme.light,
          analiseService: analiseService,
          nota: nota,
          historicoService: historicoService,
          pdfService: pdfService,
          exportBytesFn: ({
            required bytes,
            required filename,
            required mimeType,
            subject,
          }) async {
            return ExportResult(
              success: false,
              filename: filename,
              pathOrLocation: '',
              errorMessage: 'O navegador bloqueou o download automático.',
            );
          },
        );

        await tester.tap(find.byType(NotaWorkspacePdfExportButton));
        await tester.pumpAndSettle();

        expect(tester.takeException(), isNull);
        _expectNoWidgetFlexOverflow(tester);

        expect(find.byType(NotaWorkspacePdfExportErrorBanner), findsOneWidget);
        expect(
          find.text('O navegador bloqueou o download automático.'),
          findsOneWidget,
        );
        expect(find.text('Tentar novamente'), findsOneWidget);

        // Valida contraste no Claro: texto e botão fechar usam textPrimary, ícone usa danger
        final lightColors = ThemeService.getThemeData(
          AppTheme.light,
        ).extension<TaskFlowThemeExtension>()!.colors;
        final msgText = tester.widget<Text>(
          find.text('O navegador bloqueou o download automático.'),
        );
        expect(msgText.style?.color, lightColors.textPrimary);
        expect(msgText.style?.color, isNot(Colors.white));
        final alertIcon = tester.widget<Icon>(
          find.descendant(
            of: find.byType(NotaWorkspacePdfExportErrorBanner),
            matching: find.byIcon(Icons.error_outline),
          ),
        );
        expect(alertIcon.color, lightColors.danger);
        final closeIcon = tester.widget<Icon>(
          find.descendant(
            of: find.byType(NotaWorkspacePdfExportErrorBanner),
            matching: find.byIcon(Icons.close),
          ),
        );
        expect(closeIcon.color, lightColors.textPrimary);

        // Fecha o aviso pelo botão close
        await tester.tap(find.byTooltip('Fechar aviso'));
        await tester.pumpAndSettle();
        expect(find.byType(NotaWorkspacePdfExportErrorBanner), findsNothing);
      },
    );

    testWidgets(
      'Banner de erro no tema AXIA mantém alto contraste (textPrimary sobre dangerBackground e ícone danger)',
      (tester) async {
        final nota = _criarNotaExemplo();
        final analiseService = _FakeAnaliseService(
          anexos: _criarAnexosExemplo(),
        );
        final historicoService = _FakeHistoricoService(
          onBuscarHistorico: (_) async {
            throw const NotaHistoricoPdfException(
              'Falha ao buscar histórico no tema AXIA.',
            );
          },
        );

        await _pumpTab(
          tester,
          width: 1280,
          height: 1000,
          appTheme: AppTheme.axia,
          analiseService: analiseService,
          nota: nota,
          historicoService: historicoService,
        );

        await tester.tap(find.text('Exportar PDF'));
        await tester.pumpAndSettle();

        final axiaColors = ThemeService.getThemeData(
          AppTheme.axia,
        ).extension<TaskFlowThemeExtension>()!.colors;

        final bannerFinder = find.byType(NotaWorkspacePdfExportErrorBanner);
        expect(bannerFinder, findsOneWidget);

        final msgText = tester.widget<Text>(
          find.text('Falha ao buscar histórico no tema AXIA.'),
        );
        expect(msgText.style?.color, axiaColors.textPrimary);
        expect(msgText.style?.color, isNot(Colors.white));

        final alertIcon = tester.widget<Icon>(
          find.descendant(
            of: bannerFinder,
            matching: find.byIcon(Icons.error_outline),
          ),
        );
        expect(alertIcon.color, axiaColors.danger);

        final closeIcon = tester.widget<Icon>(
          find.descendant(
            of: bannerFinder,
            matching: find.byIcon(Icons.close),
          ),
        );
        expect(closeIcon.color, axiaColors.textPrimary);
      },
    );

    testWidgets(
      'Preserva busca, filtros dos cards métricos e painel lateral no desktop',
      (tester) async {
        final analiseService = _FakeAnaliseService(
          anexos: _criarAnexosExemplo(),
          usosNaAnalise: const {
            'anexo-1': [NotaTipoVinculoEvidencia.diagnostico],
          },
        );

        await _pumpTab(
          tester,
          width: 1280,
          height: 1000,
          analiseService: analiseService,
          nota: null,
        );

        _expectNoWidgetFlexOverflow(tester);

        // Painel lateral de inspeção rápida preservado
        expect(find.text('Inspeção Técnica Rápida'), findsOneWidget);
        expect(find.text('Galeria'), findsOneWidget);

        // Busca local filtra normalmente
        await tester.enterText(find.byType(TextField), 'Termografia');
        await tester.pumpAndSettle();
        expect(find.text('Laudo Termografia T1.pdf'), findsWidgets);
        expect(find.text('Relatório Campo Sala 02.pdf'), findsNothing);

        // Limpa busca
        await tester.tap(find.byIcon(Icons.clear));
        await tester.pumpAndSettle();
        expect(find.text('Relatório Campo Sala 02.pdf'), findsWidgets);

        // Filtro por card métrico (Origem SAP), desambiguado pelo ícone Icons.sync
        final cardOrigemSap = find.ancestor(
          of: find.byIcon(Icons.sync),
          matching: find.byType(InkWell),
        );
        await tester.tap(cardOrigemSap);
        await tester.pumpAndSettle();
        expect(find.text('Laudo Termografia T1.pdf'), findsWidgets);
        expect(find.text('Relatório Campo Sala 02.pdf'), findsNothing);
      },
    );

    testWidgets(
      'Enquanto listarAnexos está pendente, Exportar PDF fica desabilitado com tooltip de aguarde e habilita após concluir (mesmo vazio)',
      (tester) async {
        final nota = _criarNotaExemplo();
        final anexosCompleter = Completer<List<NotaSapAnexo>>();
        final analiseService = _FakeAnaliseService(
          onListarAnexos: (_) => anexosCompleter.future,
        );
        final historicoService = _FakeHistoricoService(
          onBuscarHistorico: (_) async => _criarHistoricoValido(),
        );
        final pdfService = _FakePdfExportService();

        var exportCalls = 0;

        SharedPreferences.setMockInitialValues({});
        await ThemeService.saveTheme(AppTheme.light);

        tester.view.physicalSize = const Size(1280, 1000);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });

        await tester.pumpWidget(
          MaterialApp(
            theme: ThemeService.getThemeData(AppTheme.light),
            home: Scaffold(
              body: NotaWorkspaceAttachmentsTab(
                notaSapId: nota.id,
                service: analiseService,
                nota: nota,
                historicoTecnicoService: historicoService,
                historicoVisualService: _FakeHistoricoVisualService(),
                pdfExportService: pdfService,
                exportBytesFn: ({
                  required bytes,
                  required filename,
                  required mimeType,
                  subject,
                }) async {
                  exportCalls++;
                  return ExportResult(
                    success: true,
                    filename: filename,
                    pathOrLocation: 'Downloads do navegador',
                    browserDownloadRequested: true,
                  );
                },
              ),
            ),
          ),
        );
        await tester.pump();

        // Enquanto carrega anexos, botão fica desabilitado com tooltip específico
        final outlinedFinder = find.descendant(
          of: find.byType(NotaWorkspacePdfExportButton),
          matching: find.byType(OutlinedButton),
        );
        expect(outlinedFinder, findsOneWidget);
        expect(tester.widget<OutlinedButton>(outlinedFinder).onPressed, isNull);
        expect(
          find.byTooltip(
            'Aguarde o carregamento dos anexos para exportar o PDF.',
          ),
          findsOneWidget,
        );

        // Tentativa de clique durante carregamento não dispara exportação
        await tester.tap(
          find.byType(NotaWorkspacePdfExportButton),
          warnIfMissed: false,
        );
        await tester.pump();
        expect(historicoService.buscarCalls, 0);
        expect(pdfService.gerarCalls, 0);
        expect(exportCalls, 0);

        // Conclui carregamento com lista vazia -> habilita e exporta normalmente
        anexosCompleter.complete(const []);
        await tester.pumpAndSettle();

        expect(
          tester.widget<OutlinedButton>(outlinedFinder).onPressed,
          isNotNull,
        );

        await tester.tap(find.text('Exportar PDF'));
        await tester.pumpAndSettle();

        expect(historicoService.buscarCalls, 1);
        expect(pdfService.gerarCalls, 1);
        expect(pdfService.ultimosAnexosRecebidos, isEmpty);
        expect(exportCalls, 1);
        expect(find.text('Download solicitado'), findsOneWidget);
      },
    );

    testWidgets(
      'Snapshot no clique filtra anexos de outra nota e ignora alterações durante o await da consulta histórica',
      (tester) async {
        final nota = _criarNotaExemplo();
        final anexoNotaAtual = NotaSapAnexo(
          id: 'anexo-atual-1',
          notaSapId: nota.id,
          nomeArquivo: 'evidencia_atual.pdf',
          nomeOriginal: 'Evidência Atual.pdf',
          tipoArquivo: NotaAnexoTipo.pdf,
          caminhoArquivo: 'notas/nota-100/evidencia_atual.pdf',
          tamanhoBytes: 42000,
          mimeType: 'application/pdf',
          origem: 'SAP',
          relevanteAnalise: true,
          createdAt: DateTime(2026, 3, 15, 11, 0),
        );
        final anexoOutraNota = NotaSapAnexo(
          id: 'anexo-outra-nota',
          notaSapId: 'nota-999',
          nomeArquivo: 'intruso.pdf',
          nomeOriginal: 'Anexo Outra Nota.pdf',
          tipoArquivo: NotaAnexoTipo.pdf,
          caminhoArquivo: 'notas/nota-999/intruso.pdf',
          tamanhoBytes: 12000,
          mimeType: 'application/pdf',
          origem: 'SAP',
          relevanteAnalise: false,
          createdAt: DateTime(2026, 3, 14, 10, 0),
        );
        final anexoAposReload = NotaSapAnexo(
          id: 'anexo-novo-reload',
          notaSapId: nota.id,
          nomeArquivo: 'pos_reload.pdf',
          nomeOriginal: 'Anexo Pós Reload.pdf',
          tipoArquivo: NotaAnexoTipo.pdf,
          caminhoArquivo: 'notas/nota-100/pos_reload.pdf',
          tamanhoBytes: 18000,
          mimeType: 'application/pdf',
          origem: 'TASKFLOW',
          relevanteAnalise: false,
          createdAt: DateTime(2026, 3, 16, 8, 0),
        );

        var listarCalls = 0;
        final analiseService = _FakeAnaliseService(
          onListarAnexos: (_) async {
            listarCalls++;
            if (listarCalls == 1) {
              return [anexoNotaAtual, anexoOutraNota];
            }
            return [anexoNotaAtual, anexoAposReload];
          },
        );

        final historicoCompleter = Completer<ResultadoHistoricoSalaPdf>();
        final historicoService = _FakeHistoricoService(
          onBuscarHistorico: (_) => historicoCompleter.future,
        );
        final pdfService = _FakePdfExportService();

        var exportCalls = 0;

        await _pumpTab(
          tester,
          width: 1280,
          height: 1000,
          analiseService: analiseService,
          nota: nota,
          historicoService: historicoService,
          pdfService: pdfService,
          exportBytesFn: ({
            required bytes,
            required filename,
            required mimeType,
            subject,
          }) async {
            exportCalls++;
            return ExportResult(
              success: true,
              filename: filename,
              pathOrLocation: 'Downloads do navegador',
              browserDownloadRequested: true,
            );
          },
        );

        // Inicia exportação (snapshot tirado no momento do clique)
        await tester.tap(find.text('Exportar PDF'));
        await tester.pump();
        expect(find.text('Gerando PDF...'), findsOneWidget);

        // Dispara recarregamento dos anexos enquanto o histórico ainda aguarda
        await tester.tap(find.byTooltip('Recarregar anexos do servidor'));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 50));
        expect(listarCalls, 2);

        // Conclui consulta histórica e verifica que o PDF recebeu o snapshot exato
        historicoCompleter.complete(_criarHistoricoValido());
        await tester.pumpAndSettle();

        expect(pdfService.gerarCalls, 1);
        expect(exportCalls, 1);
        expect(pdfService.ultimaNotaRecebida?.id, nota.id);
        expect(
          pdfService.ultimosAnexosRecebidos?.map((a) => a.id).toList(),
          equals([anexoNotaAtual.id]),
        );
      },
    );

    testWidgets(
      'Troca de nota durante consulta/geração do PDF cancela entrega da nota antiga (sem download, diálogo ou erro) e mantém a nova nota pronta',
      (tester) async {
        final notaA = _criarNotaExemplo();
        final notaB = NotaSAP(
          id: 'nota-200',
          nota: '2000999999',
          tipo: 'NM',
          descricao: 'Temperatura elevada no cubículo B2',
          localInstalacao: 'SE-XYZ-02-SALA05-CB02',
          local: 'SE XYZ',
          sala: 'SALA 05',
          equipamento: 'CB-02',
          statusSistema: 'MSPR',
          textPrioridade: 'Média',
          criadoEm: DateTime(2026, 3, 20, 14, 0),
        );

        final anexoNotaA = NotaSapAnexo(
          id: 'anexo-a',
          notaSapId: notaA.id,
          nomeArquivo: 'a.pdf',
          nomeOriginal: 'Anexo Nota A.pdf',
          tipoArquivo: NotaAnexoTipo.pdf,
          caminhoArquivo: 'notas/nota-100/a.pdf',
          tamanhoBytes: 10000,
          mimeType: 'application/pdf',
          origem: 'SAP',
          relevanteAnalise: false,
          createdAt: DateTime(2026, 3, 15, 11, 0),
        );
        final anexoNotaB = NotaSapAnexo(
          id: 'anexo-b',
          notaSapId: notaB.id,
          nomeArquivo: 'b.pdf',
          nomeOriginal: 'Anexo Nota B.pdf',
          tipoArquivo: NotaAnexoTipo.pdf,
          caminhoArquivo: 'notas/nota-200/b.pdf',
          tamanhoBytes: 20000,
          mimeType: 'application/pdf',
          origem: 'TASKFLOW',
          relevanteAnalise: true,
          createdAt: DateTime(2026, 3, 20, 15, 0),
        );

        final analiseService = _FakeAnaliseService(
          onListarAnexos: (notaSapId) async {
            if (notaSapId == notaA.id) return [anexoNotaA];
            if (notaSapId == notaB.id) return [anexoNotaB];
            return const [];
          },
        );

        final completerHistoricoA = Completer<ResultadoHistoricoSalaPdf>();
        final completerHistoricoAErro = Completer<ResultadoHistoricoSalaPdf>();
        var chamadasNotaA = 0;

        final historicoService = _FakeHistoricoService(
          onBuscarHistorico: (ref) {
            if (ref.id == notaA.id) {
              chamadasNotaA++;
              return chamadasNotaA == 1
                  ? completerHistoricoA.future
                  : completerHistoricoAErro.future;
            }
            return Future.value(_criarHistoricoValido());
          },
        );
        final pdfService = _FakePdfExportService();

        var exportCalls = 0;
        String? ultimoFilenameExportado;

        SharedPreferences.setMockInitialValues({});
        await ThemeService.saveTheme(AppTheme.light);

        tester.view.physicalSize = const Size(1280, 1000);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });

        NotaSAP notaAtiva = notaA;
        late StateSetter setHostState;

        await tester.pumpWidget(
          MaterialApp(
            theme: ThemeService.getThemeData(AppTheme.light),
            home: Scaffold(
              body: StatefulBuilder(
                builder: (context, setState) {
                  setHostState = setState;
                  return NotaWorkspaceAttachmentsTab(
                    notaSapId: notaAtiva.id,
                    service: analiseService,
                    nota: notaAtiva,
                    historicoTecnicoService: historicoService,
                    historicoVisualService: _FakeHistoricoVisualService(),
                    pdfExportService: pdfService,
                    exportBytesFn: ({
                      required bytes,
                      required filename,
                      required mimeType,
                      subject,
                    }) async {
                      exportCalls++;
                      ultimoFilenameExportado = filename;
                      return ExportResult(
                        success: true,
                        filename: filename,
                        pathOrLocation: 'Downloads do navegador',
                        browserDownloadRequested: true,
                      );
                    },
                  );
                },
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        // Inicia exportação na nota A
        await tester.tap(find.text('Exportar PDF'));
        await tester.pump();
        expect(find.text('Gerando PDF...'), findsOneWidget);

        // Troca para a nota B antes de completar a consulta da nota A
        setHostState(() {
          notaAtiva = notaB;
        });
        await tester.pumpAndSettle();

        // Na nota B, o estado de geração foi limpo e o botão está pronto
        expect(find.text('Exportar PDF'), findsOneWidget);
        expect(find.text('Gerando PDF...'), findsNothing);

        // Completa a consulta atrasada da nota A -> não pode gerar PDF nem solicitar download
        completerHistoricoA.complete(_criarHistoricoValido());
        await tester.pumpAndSettle();

        expect(pdfService.gerarCalls, 0);
        expect(exportCalls, 0);
        expect(find.text('Download solicitado'), findsNothing);
        expect(find.byType(NotaWorkspacePdfExportErrorBanner), findsNothing);

        // Volta para nota A, inicia novamente e troca para nota B antes de falhar -> sem banner de erro na nota B
        setHostState(() {
          notaAtiva = notaA;
        });
        await tester.pumpAndSettle();
        await tester.tap(find.text('Exportar PDF'));
        await tester.pump();

        setHostState(() {
          notaAtiva = notaB;
        });
        await tester.pumpAndSettle();

        completerHistoricoAErro.completeError(
          const NotaHistoricoPdfException('Erro atrasado da nota A.'),
        );
        await tester.pumpAndSettle();

        expect(find.byType(NotaWorkspacePdfExportErrorBanner), findsNothing);
        expect(exportCalls, 0);

        // Nova nota (nota B) continua pronta para exportar normalmente
        await tester.tap(find.text('Exportar PDF'));
        await tester.pumpAndSettle();

        expect(pdfService.gerarCalls, 1);
        expect(pdfService.ultimaNotaRecebida?.id, notaB.id);
        expect(
          pdfService.ultimosAnexosRecebidos?.map((a) => a.id).toList(),
          equals([anexoNotaB.id]),
        );
        expect(exportCalls, 1);
        expect(ultimoFilenameExportado, contains(notaB.nota));
        expect(find.text('Download solicitado'), findsOneWidget);
      },
    );

    testWidgets(
      'Desmontagem do widget durante geração do PDF não chama exportBytesFn nem lança exceção',
      (tester) async {
        final nota = _criarNotaExemplo();
        final analiseService = _FakeAnaliseService(
          anexos: _criarAnexosExemplo(),
        );
        final historicoService = _FakeHistoricoService(
          onBuscarHistorico: (_) async => _criarHistoricoValido(),
        );
        final pdfCompleter = Completer<Uint8List>();
        final pdfService = _FakePdfExportService(
          onGerarPdf: ({
            required notaAtual,
            required historicoSala,
            required anexosNotaAtual,
          }) =>
              pdfCompleter.future,
        );

        var exportCalls = 0;

        await _pumpTab(
          tester,
          width: 1280,
          height: 1000,
          analiseService: analiseService,
          nota: nota,
          historicoService: historicoService,
          pdfService: pdfService,
          exportBytesFn: ({
            required bytes,
            required filename,
            required mimeType,
            subject,
          }) async {
            exportCalls++;
            return ExportResult(
              success: true,
              filename: filename,
              pathOrLocation: 'Downloads do navegador',
              browserDownloadRequested: true,
            );
          },
        );

        // Inicia geração do PDF e aguarda chegar em gerarPdfNotaComHistorico
        await tester.tap(find.text('Exportar PDF'));
        await tester.pump();
        await tester.pump();
        expect(pdfService.gerarCalls, 1);

        // Desmonta o widget antes de o PDF finalizar
        await tester.pumpWidget(
          const MaterialApp(
            home: Scaffold(body: SizedBox.shrink()),
          ),
        );
        await tester.pump();

        // Conclui geração após desmontagem -> não solicita download nem lança erro
        pdfCompleter.complete(
          Uint8List.fromList('%PDF-1.4\nAFTER_DISPOSE\n%%EOF'.codeUnits),
        );
        await tester.pumpAndSettle();

        expect(exportCalls, 0);
        expect(tester.takeException(), isNull);
      },
    );
  });
}
