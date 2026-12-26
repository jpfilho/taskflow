import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:archive/archive.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:task2026/config/supabase_config.dart';
import 'package:task2026/design_system/theme/taskflow_theme.dart';
import 'package:task2026/features/apoios_operacionais/presentation/task_apoio_ui_controller.dart';
import 'package:task2026/models/at.dart';
import 'package:task2026/models/nota_sap.dart';
import 'package:task2026/models/ordem.dart';
import 'package:task2026/models/si.dart';
import 'package:task2026/models/task.dart';
import 'package:task2026/services/nota_sap_pdf_export_service.dart';
import 'package:task2026/utils/export_result.dart';
import 'package:task2026/widgets/task_view_dialog.dart';

class _FakeTaskPdfExportService extends TaskPdfExportService {
  _FakeTaskPdfExportService({required this.onExport});

  final Future<Uint8List> Function({
    required Task tarefa,
    required TaskPdfVinculos vinculos,
    required String nomePdf,
    required bool zip,
  }) onExport;

  int calls = 0;

  @override
  Future<Uint8List> exportar({
    required Task tarefa,
    required TaskPdfVinculos vinculos,
    required String nomePdf,
    required bool zip,
  }) {
    calls++;
    return onExport(
      tarefa: tarefa,
      vinculos: vinculos,
      nomePdf: nomePdf,
      zip: zip,
    );
  }
}

Task _buildFixtureTask() {
  final inicio = DateTime(2026, 12, 24);
  final fim = DateTime(2026, 12, 26);
  return Task(
    id: 'task-pdf-01',
    status: 'PROG',
    regional: 'Regional Norte',
    divisao: 'MNSE',
    segmento: 'LT',
    locais: const ['SE TESTE 01'],
    tipo: 'MP',
    tarefa: 'Inspeção Preventiva LT 230kV',
    executor: 'Equipe Alpha',
    coordenador: 'Coord Teste',
    dataInicio: inicio,
    dataFim: fim,
  );
}

void main() {
  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    SharedPreferences.setMockInitialValues({});
    try {
      await SupabaseConfig.initialize();
    } catch (_) {}
  });

  test('TaskPdfExportService.gerar produz PDF e ZIP válidos com anexos originais', () async {
    const service = TaskPdfExportService();
    final task = _buildFixtureTask();
    final vinculos = TaskPdfVinculos(
      notas: [
        NotaSAP(
          id: 'nota-1',
          nota: '11590001',
          descricao: 'Falha em relé auxiliar',
          localInstalacao: 'SE-TESTE-01',
        ),
      ],
      ordens: [Ordem(id: 'ord-1', ordem: '40001234', textoBreve: 'Ordem teste')],
      ats: [AT(id: 'at-1', autorzTrab: 'AT-2026-01', textoBreve: 'AT teste')],
      sis: [SI(id: 'si-1', solicitacao: 'SI-2026-01', textoBreve: 'SI teste')],
    );

    final pdfBytes = await service.gerar(
      tarefa: task,
      vinculos: vinculos,
      nomePdf: 'tarefa_teste.pdf',
      zip: false,
      geradoEm: DateTime(2026, 12, 24, 17, 50),
    );
    expect(ascii.decode(pdfBytes.take(5).toList()), '%PDF-');

    final anexoBytes = Uint8List.fromList(utf8.encode('col1;col2\n1;2\n'));
    final zipBytes = await service.gerar(
      tarefa: task,
      vinculos: vinculos,
      nomePdf: 'tarefa_teste.pdf',
      zip: true,
      arquivos: [
        (
          nome: 'planilha.csv',
          mime: 'text/csv',
          legenda: 'Anexo da tarefa',
          ler: () async => anexoBytes,
        ),
      ],
      geradoEm: DateTime(2026, 12, 24, 17, 50),
    );
    final archive = ZipDecoder().decodeBytes(zipBytes);
    final names = archive.files.map((f) => f.name).toSet();
    expect(names, contains('tarefa_teste.pdf'));
    expect(names, contains('anexos_originais/planilha.csv'));

    // Modo compartilhamento leve (> 18 MB): pula download de manuais pesados e HEICs brutos, gerando PDF compacto (< 5 MB)
    var heavyDownloads = 0;
    var lightDownloads = 0;
    const shareService = TaskPdfExportService(modoCompartilhamento: true);
    final compactPdf = await shareService.gerar(
      tarefa: task,
      vinculos: vinculos,
      nomePdf: 'tarefa_share.pdf',
      zip: false,
      arquivos: [
        (
          nome: 'Manual_3AS2.pdf',
          mime: 'application/pdf',
          legenda: 'Manual 30MB',
          ler: () async {
            heavyDownloads++;
            return Uint8List(10);
          },
        ),
        (
          nome: 'foto_campo.heic',
          mime: 'image/heic',
          legenda: 'Foto HEIC 12MB',
          ler: () async {
            heavyDownloads++;
            return Uint8List(10);
          },
        ),
        (
          nome: 'resumo.csv',
          mime: 'text/csv',
          legenda: 'Arquivo leve',
          ler: () async {
            lightDownloads++;
            return anexoBytes;
          },
        ),
      ],
      tamanhosEstimadosPorIndice: const {
        0: 30 * 1024 * 1024,
        1: 12 * 1024 * 1024,
        2: 1024,
      },
      geradoEm: DateTime(2026, 12, 24, 17, 50),
    );
    expect(ascii.decode(compactPdf.take(5).toList()), '%PDF-');
    expect(heavyDownloads, 0);
    expect(lightDownloads, 1);
  });

  testWidgets(
    'TaskViewDialog desktop: Exportar PDF e ZIP aguardam carga SAP, bloqueiam duplo clique e exibem confirmação de download',
    (tester) async {
      tester.view.devicePixelRatio = 1.0;
      tester.view.physicalSize = const Size(1280, 900);
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final task = _buildFixtureTask();
      final notasCompleter = Completer<List<NotaSAP>>();
      final pdfCompleter = Completer<Uint8List>();
      TaskPdfVinculos? capturedVinculos;
      String? capturedFilename;
      String? capturedMime;

      final fakeService = _FakeTaskPdfExportService(
        onExport: ({
          required tarefa,
          required vinculos,
          required nomePdf,
          required zip,
        }) {
          capturedVinculos = vinculos;
          return pdfCompleter.future;
        },
      );

      await tester.pumpWidget(
        MaterialApp(
          theme: TaskFlowTheme.light(),
          home: Scaffold(
            body: TaskViewDialog(
              task: task,
              apoioController: TaskApoioUiController(),
              notasLoader: (_) => notasCompleter.future,
              ordensLoader: (_) async => [
                Ordem(id: 'ord-1', ordem: '40001234', textoBreve: 'Ordem teste'),
              ],
              atsLoader: (_) async => const [],
              sisLoader: (_) async => const [],
              chatGrupoLoader: (_) async => null,
              editPermissionChecker: (_) async => false,
              pdfExportService: fakeService,
              exportBytesFn: ({
                required bytes,
                required filename,
                required mimeType,
                String? subject,
              }) async {
                capturedFilename = filename;
                capturedMime = mimeType;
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

      // Enquanto _loadingSAP está ativo, botões existem mas ficam desabilitados
      final pdfButtonFinder = find.text('Exportar PDF');
      final zipButtonFinder = find.text('Exportar ZIP');
      expect(pdfButtonFinder, findsOneWidget);
      expect(zipButtonFinder, findsOneWidget);
      await tester.tap(pdfButtonFinder);
      await tester.pump();
      expect(fakeService.calls, 0);

      // Conclui carga SAP
      notasCompleter.complete([
        NotaSAP(id: 'n1', nota: '11590001', descricao: 'Nota teste'),
      ]);
      await tester.pumpAndSettle();

      // Dispara Exportar PDF e valida bloqueio de duplo clique
      await tester.tap(pdfButtonFinder);
      await tester.pump();
      expect(find.text('Gerando PDF...'), findsOneWidget);
      await tester.tap(find.text('Gerando PDF...'));
      await tester.pump();
      expect(fakeService.calls, 1);
      expect(capturedVinculos?.notas.length, 1);
      expect(capturedVinculos?.ordens.length, 1);

      pdfCompleter.complete(Uint8List.fromList(utf8.encode('%PDF-1.4\n')));
      await tester.pumpAndSettle();

      expect(capturedFilename, endsWith('.pdf'));
      expect(capturedMime, 'application/pdf');
      expect(find.text('Download solicitado'), findsOneWidget);
    },
  );

  testWidgets(
    'TaskViewDialog: exibe banner de erro recuperável e permite tentar novamente',
    (tester) async {
      tester.view.devicePixelRatio = 1.0;
      tester.view.physicalSize = const Size(1280, 900);
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final task = _buildFixtureTask();
      var shouldFail = true;
      final fakeService = _FakeTaskPdfExportService(
        onExport: ({
          required tarefa,
          required vinculos,
          required nomePdf,
          required zip,
        }) async {
          if (shouldFail) throw StateError('falha simulada');
          return Uint8List.fromList(utf8.encode('%PDF-1.4\n'));
        },
      );

      await tester.pumpWidget(
        MaterialApp(
          theme: TaskFlowTheme.light(),
          home: Scaffold(
            body: TaskViewDialog(
              task: task,
              apoioController: TaskApoioUiController(),
              notasLoader: (_) async => const [],
              ordensLoader: (_) async => const [],
              atsLoader: (_) async => const [],
              sisLoader: (_) async => const [],
              chatGrupoLoader: (_) async => null,
              editPermissionChecker: (_) async => false,
              pdfExportService: fakeService,
              exportBytesFn: ({
                required bytes,
                required filename,
                required mimeType,
                String? subject,
              }) async =>
                  ExportResult(
                    success: true,
                    filename: filename,
                    pathOrLocation: 'Downloads do navegador',
                    browserDownloadRequested: true,
                  ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.text('Exportar PDF'));
      await tester.pumpAndSettle();

      expect(
        find.text('Não foi possível gerar o relatório da tarefa. Tente novamente.'),
        findsOneWidget,
      );
      expect(find.text('Tentar novamente'), findsOneWidget);

      shouldFail = false;
      await tester.tap(find.text('Tentar novamente'));
      await tester.pumpAndSettle();

      expect(fakeService.calls, 2);
      expect(find.text('Download solicitado'), findsOneWidget);
    },
  );
}
