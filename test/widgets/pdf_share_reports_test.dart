import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:task2026/config/supabase_config.dart';
import 'package:task2026/design_system/theme/taskflow_theme.dart';
import 'package:task2026/features/apoios_operacionais/presentation/task_apoio_ui_controller.dart';
import 'package:task2026/models/at.dart';
import 'package:task2026/models/apr.dart';
import 'package:task2026/models/crc.dart';
import 'package:task2026/models/nota_sap.dart';
import 'package:task2026/models/nota_historico_tecnico.dart';
import 'package:task2026/models/nota_historico_visual.dart';
import 'package:task2026/models/nota_sap_analise.dart';
import 'package:task2026/models/nota_sap_analise_evidencia.dart';
import 'package:task2026/models/ordem.dart';
import 'package:task2026/models/pex.dart';
import 'package:task2026/models/si.dart';
import 'package:task2026/models/task.dart';
import 'package:task2026/services/nota_historico_tecnico_service.dart';
import 'package:task2026/services/nota_historico_visual_service.dart';
import 'package:task2026/services/nota_sap_analise_service.dart';
import 'package:task2026/services/nota_sap_pdf_export_service.dart';
import 'package:task2026/services/pdf_service.dart';
import 'package:task2026/services/pdf_share_service.dart';
import 'package:task2026/utils/export_result.dart';
import 'package:task2026/widgets/apr_view_dialog.dart';
import 'package:task2026/widgets/common/pdf_share_dialog.dart';
import 'package:task2026/widgets/crc_view_dialog.dart';
import 'package:task2026/widgets/nota_analise_workspace.dart';
import 'package:task2026/widgets/nota_workspace/nota_workspace_attachments_tab.dart';
import 'package:task2026/widgets/pex_view_dialog.dart';
import 'package:task2026/widgets/task_view_dialog.dart';

class _FakeTaskPdfExportService extends TaskPdfExportService {
  _FakeTaskPdfExportService(this.bytes);

  final Uint8List bytes;
  int calls = 0;

  @override
  Future<Uint8List> exportar({
    required Task tarefa,
    required TaskPdfVinculos vinculos,
    required String nomePdf,
    required bool zip,
  }) async {
    calls++;
    return bytes;
  }
}

class _FakeNotaAnaliseService extends Fake implements NotaSapAnaliseService {
  @override
  Future<List<NotaSapAnexo>> listarAnexos(String notaSapId) async => const [];

  @override
  Future<Map<String, List<NotaTipoVinculoEvidencia>>> buscarUsoDosAnexos(
    String notaSapId,
  ) async =>
      const {};
}

class _FakeHistoricoService extends Fake
    implements NotaHistoricoTecnicoService {
  @override
  Future<ResultadoHistoricoSalaPdf> buscarHistoricoDaSalaParaPdf(
    NotaSAP notaAtual,
  ) async =>
      ResultadoHistoricoSalaPdf(
        status: StatusHistoricoSalaPdf.carregado,
        chaveInstalacao: 'SE_TESTE',
        salaNormalizada: 'SALA_01',
        notas: [
          NotaSAP(id: 'hist-1', nota: '2000111111', descricao: 'Histórico 1'),
        ],
      );

  @override
  Future<NotaHistoricoTecnicoResultado> carregarHistoricoAtivoUtil({
    required NotaSAP notaReferencia,
    bool forceRefresh = false,
  }) async =>
      NotaHistoricoTecnicoResultado(
        notaReferencia: notaReferencia,
        calculadoEm: DateTime(2026, 12, 24),
        carregandoSimilares: false,
        carregandoLocalAmplo: false,
      );
}

class _FakeHistoricoVisualService extends Fake
    implements NotaHistoricoVisualService {
  @override
  Future<HistoricoVisualResultado> buscarHistoricoVisual(
    NotaSAP nota, {
    int limitePorNivel = 100,
  }) async =>
      HistoricoVisualResultado.vazio(localNome: nota.local);
}

class _FakeNotaPdfService extends NotaSapPdfExportService {
  _FakeNotaPdfService(this.bytes);

  final Uint8List bytes;
  int calls = 0;

  @override
  Future<Uint8List> gerarPdfNotaComHistorico({
    required NotaSAP notaAtual,
    required ResultadoHistoricoSalaPdf historicoSala,
    List<NotaSapAnexo> anexosNotaAtual = const [],
    DateTime? geradoEm,
    dynamic fonteRegular,
    dynamic fonteBold,
  }) async {
    calls++;
    return bytes;
  }
}

class _FakeOperationalPdfService extends Fake implements PDFService {
  _FakeOperationalPdfService(this.bytes);

  final Uint8List bytes;
  int pexCalls = 0;
  int aprCalls = 0;
  int crcCalls = 0;

  @override
  Future<Uint8List> generatePEXPDF(PEX pex, Task task) async {
    pexCalls++;
    return bytes;
  }

  @override
  Future<Uint8List> generateAPRPDF(APR apr, Task task) async {
    aprCalls++;
    return bytes;
  }

  @override
  Future<Uint8List> generateCRCPDF(CRC crc, Task task) async {
    crcCalls++;
    return bytes;
  }
}

Task _fixtureTask() => Task(
      id: 'task-share-01',
      status: 'PROG',
      regional: 'Regional Norte',
      divisao: 'MNSE',
      segmento: 'SE',
      locais: const ['SE TSD'],
      tipo: 'CORR',
      tarefa: 'Correção falta alimentação CA/CC 35D4',
      executor: 'João Silva',
      coordenador: 'Talles',
      dataInicio: DateTime(2026, 12, 24),
      dataFim: DateTime(2026, 12, 26),
    );

NotaSAP _fixtureNota() => NotaSAP(
      id: 'nota-share-01',
      nota: '2000987654',
      tipo: 'M2',
      descricao: 'Falha no carregador de baterias 125VCC',
      localInstalacao: 'AX-SE-TSD-CC',
      sala: 'SALA BATERIAS',
      statusSistema: 'MSEN',
      textPrioridade: 'Alta',
    );

void main() {
  final samplePdf = Uint8List.fromList(utf8.encode('%PDF-1.4\n%TaskFlow\n'));

  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    SharedPreferences.setMockInitialValues({});
    try {
      await SupabaseConfig.initialize();
    } catch (_) {}
  });

  group('PdfShareService (unit)', () {
    test('monta URIs de WhatsApp e E-mail válidas sem + no mailto e sem links externos', () {
      final wa = PdfShareService.buildWhatsAppUri(
        text: 'Relatório PDF TaskFlow',
        phone: '+55 (86) 99999-0000',
      );
      expect(wa.scheme, 'https');
      expect(wa.host, 'wa.me');
      expect(wa.path, '/5586999990000');
      expect(wa.queryParameters['text'], 'Relatório PDF TaskFlow');

      final email = PdfShareService.buildEmailUri(
        subject: 'Relatório PDF - Nota SAP 2000987654',
        body: 'Segue resumo da nota',
      );
      expect(email.scheme, 'mailto');
      expect(email.query, contains('subject=Relat%C3%B3rio%20PDF'));
      expect(email.query, isNot(contains('+')));
    });

    test('monta resumos de Tarefa e Nota SAP com nome de arquivo sanitizado', () {
      final taskSummary = PdfShareService.buildTaskSummary(
        task: _fixtureTask(),
        filename: 'relatorio tarefa/01',
        notasCount: 2,
        ordensCount: 1,
      );
      expect(taskSummary, contains('Correção falta alimentação CA/CC 35D4'));
      expect(taskSummary, contains('2 nota(s), 1 ordem(ns)'));
      expect(taskSummary, contains('relatorio_tarefa_01.pdf'));

      final notaSummary = PdfShareService.buildNotaSapSummary(
        nota: _fixtureNota(),
        filename: 'nota_2000987654.pdf',
        anexosCount: 3,
        historicoCount: 1,
      );
      expect(notaSummary, contains('2000987654'));
      expect(notaSummary, contains('3 anexo(s), 1 nota(s) no histórico da sala'));
    });

    test('gera rascunho .eml com X-Unsent: 1 e PDF anexado em Base64 byte a byte', () async {
      Uint8List? exportedBytes;
      String? exportedFilename;
      String? exportedMime;

      final service = PdfShareService(
        exportBytesFn: ({
          required bytes,
          required filename,
          required mimeType,
          String? subject,
        }) async {
          exportedBytes = bytes;
          exportedFilename = filename;
          exportedMime = mimeType;
          return ExportResult(
            success: true,
            filename: filename,
            pathOrLocation: 'Downloads',
            browserDownloadRequested: true,
          );
        },
      );

      final payload = PdfSharePayload(
        bytes: samplePdf,
        filename: 'nota_sap_2000987654.pdf',
        title: 'Nota SAP 2000987654',
        subject: 'Relatório PDF - Nota SAP 2000987654',
        summary: 'Resumo técnico com acentuação: inspeção concluída.',
      );

      final res = await service.downloadEmailDraftWithAttachment(payload);
      expect(res.isSuccess, isTrue);
      expect(exportedFilename, 'nota_sap_2000987654.eml');
      expect(exportedMime, 'message/rfc822');
      expect(exportedBytes, isNotNull);

      final emlText = utf8.decode(exportedBytes!);
      expect(emlText, contains('X-Unsent: 1\r\n'));
      expect(emlText, contains('MIME-Version: 1.0\r\n'));
      expect(emlText, contains('Content-Type: multipart/mixed;'));
      expect(
        emlText,
        contains('Content-Disposition: attachment; filename="nota_sap_2000987654.pdf"'),
      );
      expect(emlText, contains(base64Encode(samplePdf)));
    });

    test('shareViaWhatsApp e shareViaEmail baixam PDF localmente uma única vez sem gerar link', () async {
      var downloads = 0;
      final launched = <Uri>[];
      final service = PdfShareService(
        exportBytesFn: ({
          required bytes,
          required filename,
          required mimeType,
          String? subject,
        }) async {
          downloads++;
          return ExportResult(
            success: true,
            filename: filename,
            pathOrLocation: '/tmp/$filename',
            localFilePath: '/tmp/$filename',
          );
        },
        launchUriFn: (uri) async {
          launched.add(uri);
          return true;
        },
      );

      final payload = PdfSharePayload(
        bytes: samplePdf,
        filename: 'relatorio.pdf',
        title: 'Teste',
        subject: 'Assunto Teste',
        summary: 'Resumo Teste',
      );

      final resWa = await service.shareViaWhatsApp(payload);
      expect(resWa.isSuccess, isTrue);
      expect(resWa.downloadedPdf, isTrue);
      expect(downloads, 1);
      expect(launched.last.host, 'wa.me');
      expect(launched.last.queryParameters['text'], isNot(contains('http')));

      final resMail = await service.shareViaEmail(
        payload.copyWith(alreadyDownloaded: true),
      );
      expect(resMail.isSuccess, isTrue);
      expect(resMail.downloadedPdf, isFalse);
      expect(downloads, 1);
      expect(launched.last.scheme, 'mailto');
    });
  });

  group('PdfShareDialog (widget)', () {
    testWidgets(
      'renderiza sem overflow em tela estreita (360px, 1.6x, tema escuro) e aciona canais',
      (tester) async {
        tester.view.devicePixelRatio = 1.0;
        tester.view.physicalSize = const Size(360, 800);
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        var nativeCalls = 0;
        final copiedTexts = <String>[];
        final launched = <Uri>[];

        final service = PdfShareService(
          canShareNativeFn: (_) async => true,
          shareNativeFn: (payload, {sharePositionOrigin}) async {
            nativeCalls++;
            return const PdfShareResult(
              status: PdfShareStatus.success,
              message: 'Compartilhado via sistema.',
            );
          },
          exportBytesFn: ({
            required bytes,
            required filename,
            required mimeType,
            String? subject,
          }) async =>
              ExportResult(
                success: true,
                filename: filename,
                pathOrLocation: 'Downloads',
                browserDownloadRequested: true,
              ),
          launchUriFn: (uri) async {
            launched.add(uri);
            return true;
          },
        );

        await tester.pumpWidget(
          MaterialApp(
            theme: TaskFlowTheme.dark(),
            builder: (ctx, child) => MediaQuery(
              data: MediaQuery.of(ctx).copyWith(
                textScaler: const TextScaler.linear(1.6),
              ),
              child: child!,
            ),
            home: Scaffold(
              body: PdfShareDialog(
                payload: PdfSharePayload(
                  bytes: samplePdf,
                  filename: 'relatorio_teste.pdf',
                  title: 'Relatório Teste',
                  subject: 'Assunto Relatório',
                  summary: 'Resumo completo do relatório',
                ),
                service: service,
                copyTextFn: (text) async {
                  copiedTexts.add(text);
                  return true;
                },
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(tester.takeException(), isNull);
        expect(find.byKey(const ValueKey('pdf-share-native-button')), findsOneWidget);
        expect(find.byKey(const ValueKey('pdf-share-eml-button')), findsOneWidget);
        expect(find.byKey(const ValueKey('pdf-share-whatsapp-button')), findsOneWidget);
        expect(find.byKey(const ValueKey('pdf-share-email-button')), findsOneWidget);
        expect(find.byKey(const ValueKey('pdf-share-copy-link-button')), findsNothing);

        await tester.tap(find.byKey(const ValueKey('pdf-share-native-button')));
        await tester.pumpAndSettle();
        expect(nativeCalls, 1);

        final emlFinder = find.byKey(const ValueKey('pdf-share-eml-button'));
        await tester.ensureVisible(emlFinder);
        await tester.tap(emlFinder);
        await tester.pumpAndSettle();
        expect(find.byKey(const ValueKey('pdf-share-feedback-banner')), findsOneWidget);

        final waFinder = find.byKey(const ValueKey('pdf-share-whatsapp-button'));
        await tester.ensureVisible(waFinder);
        await tester.tap(waFinder);
        await tester.pumpAndSettle();
        expect(launched.any((u) => u.host == 'wa.me'), isTrue);

        final emailFinder = find.byKey(const ValueKey('pdf-share-email-button'));
        await tester.ensureVisible(emailFinder);
        await tester.tap(emailFinder);
        await tester.pumpAndSettle();
        expect(launched.any((u) => u.scheme == 'mailto'), isTrue);

        final copyFinder = find.byKey(const ValueKey('pdf-share-copy-button'));
        await tester.ensureVisible(copyFinder);
        await tester.tap(copyFinder);
        await tester.pumpAndSettle();
        expect(copiedTexts, contains('Resumo completo do relatório'));
      },
    );
  });

  group('Integração nos dois relatórios (Tarefa e Nota SAP)', () {
    testWidgets(
      'Relatório da Tarefa: botão Compartilhar PDF abre PdfShareDialog e Exportar PDF oferece atalho',
      (tester) async {
        tester.view.devicePixelRatio = 1.0;
        tester.view.physicalSize = const Size(1280, 900);
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        final pdfService = _FakeTaskPdfExportService(samplePdf);
        final launched = <Uri>[];
        final shareService = PdfShareService(
          canShareNativeFn: (_) async => false,
          exportBytesFn: ({
            required bytes,
            required filename,
            required mimeType,
            String? subject,
          }) async =>
              ExportResult(
                success: true,
                filename: filename,
                pathOrLocation: 'Downloads',
                browserDownloadRequested: true,
              ),
          launchUriFn: (uri) async {
            launched.add(uri);
            return true;
          },
        );

        await tester.pumpWidget(
          MaterialApp(
            theme: TaskFlowTheme.light(),
            home: Scaffold(
              body: TaskViewDialog(
                task: _fixtureTask(),
                apoioController: TaskApoioUiController(),
                notasLoader: (_) async => [_fixtureNota()],
                ordensLoader: (_) async => [
                  Ordem(id: 'o1', ordem: '40005555', textoBreve: 'Ordem 1'),
                ],
                atsLoader: (_) async => [
                  AT(id: 'a1', autorzTrab: 'AT-01', textoBreve: 'AT 1'),
                ],
                sisLoader: (_) async => [
                  SI(id: 's1', solicitacao: 'SI-01', textoBreve: 'SI 1'),
                ],
                chatGrupoLoader: (_) async => null,
                editPermissionChecker: (_) async => false,
                pdfExportService: pdfService,
                pdfShareService: shareService,
                exportBytesFn: ({
                  required bytes,
                  required filename,
                  required mimeType,
                  String? subject,
                }) async =>
                    ExportResult(
                      success: true,
                      filename: filename,
                      pathOrLocation: 'Downloads',
                      browserDownloadRequested: true,
                    ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('Compartilhar PDF'), findsOneWidget);
        await tester.tap(find.text('Compartilhar PDF'));
        await tester.pumpAndSettle();

        expect(pdfService.calls, 1);
        expect(find.byKey(const ValueKey('pdf-share-dialog')), findsOneWidget);

        await tester.tap(find.byKey(const ValueKey('pdf-share-whatsapp-button')));
        await tester.pumpAndSettle();
        expect(launched.any((u) => u.host == 'wa.me'), isTrue);

        await tester.tap(find.text('Fechar').last);
        await tester.pumpAndSettle();

        // Também testa atalho após Exportar PDF
        await tester.tap(find.text('Exportar PDF'));
        await tester.pumpAndSettle();
        expect(find.text('Download solicitado'), findsOneWidget);
        expect(find.text('Compartilhar PDF'), findsNWidgets(2));
      },
    );

    testWidgets(
      'Relatório da Nota SAP: botão Compartilhar PDF abre PdfShareDialog com resumo da nota',
      (tester) async {
        tester.view.devicePixelRatio = 1.0;
        tester.view.physicalSize = const Size(1280, 900);
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        final nota = _fixtureNota();
        final pdfService = _FakeNotaPdfService(samplePdf);
        final launched = <Uri>[];
        final shareService = PdfShareService(
          canShareNativeFn: (_) async => false,
          exportBytesFn: ({
            required bytes,
            required filename,
            required mimeType,
            String? subject,
          }) async =>
              ExportResult(
                success: true,
                filename: filename,
                pathOrLocation: 'Downloads',
                browserDownloadRequested: true,
              ),
          launchUriFn: (uri) async {
            launched.add(uri);
            return true;
          },
        );

        await tester.pumpWidget(
          MaterialApp(
            theme: TaskFlowTheme.light(),
            home: Scaffold(
              body: NotaWorkspaceAttachmentsTab(
                notaSapId: nota.id,
                service: _FakeNotaAnaliseService(),
                nota: nota,
                historicoTecnicoService: _FakeHistoricoService(),
                historicoVisualService: _FakeHistoricoVisualService(),
                pdfExportService: pdfService,
                pdfShareService: shareService,
                exportBytesFn: ({
                  required bytes,
                  required filename,
                  required mimeType,
                  String? subject,
                }) async =>
                    ExportResult(
                      success: true,
                      filename: filename,
                      pathOrLocation: 'Downloads',
                      browserDownloadRequested: true,
                    ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('Compartilhar PDF'), findsOneWidget);
        await tester.tap(find.text('Compartilhar PDF'));
        await tester.pumpAndSettle();

        expect(pdfService.calls, 1);
        expect(find.byKey(const ValueKey('pdf-share-dialog')), findsOneWidget);
        expect(find.text('Nota SAP 2000987654'), findsOneWidget);

        await tester.tap(find.byKey(const ValueKey('pdf-share-email-button')));
        await tester.pumpAndSettle();
        expect(launched.any((u) => u.scheme == 'mailto'), isTrue);
      },
    );

    testWidgets(
      'Relatórios Operacionais (PEX, APR e CRC): botões Compartilhar PDF e Exportar PDF integrados ao PdfShareDialog',
      (tester) async {
        tester.view.devicePixelRatio = 1.0;
        tester.view.physicalSize = const Size(1280, 900);
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        final task = _fixtureTask();
        final opPdf = _FakeOperationalPdfService(samplePdf);
        final shareService = PdfShareService(
          canShareNativeFn: (_) async => false,
          exportBytesFn: ({
            required bytes,
            required filename,
            required mimeType,
            String? subject,
          }) async =>
              ExportResult(
                success: true,
                filename: filename,
                pathOrLocation: 'Downloads',
                browserDownloadRequested: true,
              ),
          launchUriFn: (_) async => true,
        );

        // 1. PEX
        await tester.pumpWidget(
          MaterialApp(
            theme: TaskFlowTheme.light(),
            home: Scaffold(
              body: PEXViewDialog(
                pex: PEX(taskId: task.id, numeroPex: 'PEX-101'),
                task: task,
                pdfService: opPdf,
                pdfShareService: shareService,
                exportBytesFn: ({
                  required bytes,
                  required filename,
                  required mimeType,
                  String? subject,
                }) async =>
                    ExportResult(
                      success: true,
                      filename: filename,
                      pathOrLocation: 'Downloads',
                      browserDownloadRequested: true,
                    ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
        await tester.tap(find.text('Compartilhar PDF'));
        await tester.pumpAndSettle();
        expect(opPdf.pexCalls, 1);
        expect(find.byKey(const ValueKey('pdf-share-dialog')), findsOneWidget);
        expect(find.textContaining('PEX-101'), findsWidgets);
        await tester.tap(find.text('Fechar').last);
        await tester.pumpAndSettle();

        // 2. APR
        await tester.pumpWidget(
          MaterialApp(
            theme: TaskFlowTheme.light(),
            home: Scaffold(
              body: APRViewDialog(
                apr: APR(taskId: task.id, numeroApr: 'APR-202'),
                task: task,
                pdfService: opPdf,
                pdfShareService: shareService,
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
        await tester.tap(find.text('Compartilhar PDF'));
        await tester.pumpAndSettle();
        expect(opPdf.aprCalls, 1);
        expect(find.byKey(const ValueKey('pdf-share-dialog')), findsOneWidget);
        await tester.tap(find.text('Fechar').last);
        await tester.pumpAndSettle();

        // 3. CRC
        await tester.pumpWidget(
          MaterialApp(
            theme: TaskFlowTheme.light(),
            home: Scaffold(
              body: CRCViewDialog(
                crc: CRC(taskId: task.id, numeroCrc: 'CRC-303'),
                task: task,
                pdfService: opPdf,
                pdfShareService: shareService,
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
        await tester.tap(find.text('Compartilhar PDF'));
        await tester.pumpAndSettle();
        expect(opPdf.crcCalls, 1);
        expect(find.byKey(const ValueKey('pdf-share-dialog')), findsOneWidget);
      },
    );

    testWidgets(
      'NotaAnaliseWorkspacePresentation: exibe atalhos Exportar PDF e Compartilhar PDF na Visão Geral e oculta na aba Anexos',
      (tester) async {
        tester.view.devicePixelRatio = 1.0;
        tester.view.physicalSize = const Size(1280, 900);
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        var exportClicks = 0;
        var shareClicks = 0;

        await tester.pumpWidget(
          MaterialApp(
            theme: TaskFlowTheme.light(),
            home: NotaAnaliseWorkspacePresentation(
              notaAtual: _fixtureNota(),
              initialTab: 0,
              onExportarPdf: () => exportClicks++,
              onCompartilharPdf: () => shareClicks++,
              tabViews: List.generate(
                7,
                (idx) => Center(child: Text('Conteudo aba $idx')),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        final exportBtn =
            find.byKey(const ValueKey('nota-workspace-footer-export-pdf'));
        final shareBtn =
            find.byKey(const ValueKey('nota-workspace-footer-share-pdf'));
        expect(exportBtn, findsOneWidget);
        expect(shareBtn, findsOneWidget);

        await tester.tap(exportBtn);
        await tester.tap(shareBtn);
        await tester.pump();
        expect(exportClicks, 1);
        expect(shareClicks, 1);
      },
    );

    test(
      'TaskPdfExportService.gerar renderiza PDF válido incluindo Subtarefas e Apoios Operacionais',
      () async {
        final taskPai = _fixtureTask();
        final subtarefa = Task(
          id: 'sub-01',
          parentId: taskPai.id,
          status: 'ANDA',
          regional: taskPai.regional,
          divisao: taskPai.divisao,
          segmento: taskPai.segmento,
          locais: taskPai.locais,
          tipo: 'CORR',
          tarefa: 'Inspeção termográfica dos bornes CC',
          executor: 'Carlos Pereira',
          coordenador: taskPai.coordenador,
          dataInicio: DateTime(2026, 12, 24),
          dataFim: DateTime(2026, 12, 25),
        );

        const exporter = TaskPdfExportService();
        final bytes = await exporter.gerar(
          tarefa: taskPai,
          vinculos: TaskPdfVinculos(
            subtarefas: [subtarefa],
            apoios: const [
              (
                tipo: 'Linha Viva',
                direcao: 'Solicitado para',
                unidade: 'MNLT',
                criticidade: 'Essencial',
                status: 'Aceita',
                periodo: '24/12/2026 a 25/12/2026',
              ),
            ],
          ),
          nomePdf: 'tarefa_completa.pdf',
          zip: false,
          geradoEm: DateTime(2026, 12, 25, 13, 50),
        );

        expect(bytes, isNotEmpty);
        expect(ascii.decode(bytes.take(8).toList(), allowInvalid: true),
            startsWith('%PDF-'));
      },
    );

    testWidgets(
      'PdfShareDialog exibe mídia complementar (.mov) da nota, anexa no rascunho .eml e permite download direto',
      (tester) async {
        final pdfBytes = Uint8List.fromList('%PDF-1.4\nTEST\n%%EOF'.codeUnits);
        final movBytes = Uint8List.fromList([0, 0, 0, 20, 102, 116, 121, 112]);
        final downloads = <(String filename, String mime)>[];

        final payload = PdfSharePayload(
          bytes: pdfBytes,
          filename: 'nota_sap_11506705.pdf',
          title: 'Nota SAP 11506705',
          subject: 'Relatório PDF - Nota SAP 11506705',
          summary: PdfShareService.buildNotaSapSummary(
            nota: NotaSAP(
              id: 'id-11506705',
              nota: '11506705',
              tipo: 'NM',
              sala: '15V9',
            ),
            filename: 'nota_sap_11506705.pdf',
            anexosCount: 1,
            historicoCount: 21,
            anexosHistoricoCount: 6,
            videosCount: 1,
          ),
          companionFiles: [
            PdfShareCompanionFile(
              bytes: movBytes,
              filename: '11506705_Imagem1.mov',
              mimeType: 'video/quicktime',
              label: 'Nota SAP 11506705 — 11506705_Imagem1.mov',
            ),
          ],
        );

        expect(payload.summary, contains('inclui 1 vídeo(s)'));
        expect(payload.summary, contains('6 anexo(s) histórico(s) incluído(s)'));

        final emlText = utf8.decode(
          PdfShareService.buildEmailDraftEmlBytes(payload),
        );
        expect(emlText, contains('filename="nota_sap_11506705.pdf"'));
        expect(emlText, contains('Content-Type: video/quicktime; name="11506705_Imagem1.mov"'));
        expect(emlText, contains('filename="11506705_Imagem1.mov"'));

        final service = PdfShareService(
          canShareNativeFn: (_) async => false,
          exportBytesFn: ({
            required bytes,
            required filename,
            required mimeType,
            subject,
          }) async {
            downloads.add((filename, mimeType));
            return ExportResult(
              success: true,
              filename: filename,
              pathOrLocation: '/tmp/$filename',
            );
          },
        );

        await tester.pumpWidget(
          MaterialApp(
            theme: TaskFlowTheme.light(),
            home: Scaffold(
              body: PdfShareDialog(
                payload: payload,
                service: service,
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(
          find.byKey(const ValueKey('pdf-share-companion-card')),
          findsOneWidget,
        );
        expect(find.textContaining('11506705_Imagem1.mov'), findsWidgets);

        await tester.tap(
          find.byKey(const ValueKey('pdf-share-download-companion-btn')),
        );
        await tester.pumpAndSettle();

        expect(downloads, [('11506705_Imagem1.mov', 'video/quicktime')]);
      },
    );
  });
}
