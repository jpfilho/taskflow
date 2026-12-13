import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:task2026/models/nota_sap_analise.dart';
import 'package:task2026/services/nota_sap_analise_service.dart';
import 'package:task2026/services/theme_service.dart';
import 'package:task2026/widgets/nota_workspace/nota_workspace_discussion_tab.dart';

class _FakeRealtimeChannel extends Fake implements RealtimeChannel {}

class _FakeNotaSapAnaliseService extends Fake implements NotaSapAnaliseService {
  _FakeNotaSapAnaliseService(this.comentarios);

  final List<NotaSapComentario> comentarios;
  int listarCalls = 0;
  int assinarCalls = 0;
  int cancelarCalls = 0;
  int adicionarCalls = 0;

  @override
  Future<List<NotaSapComentario>> listarComentarios(String notaSapId) async {
    listarCalls++;
    return List<NotaSapComentario>.from(comentarios);
  }

  @override
  RealtimeChannel assinarComentarios({
    required String notaSapId,
    required void Function(NotaSapComentario) onNovoComentario,
    void Function(NotaSapComentario)? onAtualizacao,
    void Function(String id)? onExclusao,
  }) {
    assinarCalls++;
    return _FakeRealtimeChannel();
  }

  @override
  void cancelarAssinaturaComentarios(String notaSapId) {
    cancelarCalls++;
  }

  @override
  Future<NotaSapComentario> adicionarComentario({
    required String notaSapId,
    required String usuarioId,
    String? usuarioNome,
    required String mensagem,
    NotaComentarioTipo tipo = NotaComentarioTipo.texto,
    String? replyToId,
  }) async {
    adicionarCalls++;
    throw StateError('adicionarComentario não deve ser chamado neste teste');
  }
}

const _notaSapId = 'nota-sap-ficticia-00605';
const _autorInicial = 'Técnico João Pedro Nogueira';
const _mensagemInicial =
    'Registro fictício inicial: aguardando inspeção de campo no equipamento.';
const _autorLongo = 'Engenheira Mariana Vasconcelos de Albuquerque';
const _mensagemEditada =
    'Inspeção visual concluída no barramento fictício; manter bloqueio preventivo até liberação.';
const _dataEditadaFormatada = '12/12/2026 14:35';

List<NotaSapComentario> _comentariosFicticios() {
  final criadoEmInicial = DateTime(2026, 12, 12, 14, 10);
  final criadoEmEditado = DateTime(2026, 12, 12, 14, 35);
  return [
    NotaSapComentario(
      id: 'com-1',
      notaSapId: _notaSapId,
      usuarioId: 'usr-ficticio-1',
      usuarioNome: _autorInicial,
      mensagem: _mensagemInicial,
      createdAt: criadoEmInicial,
      updatedAt: criadoEmInicial,
    ),
    NotaSapComentario(
      id: 'com-2',
      notaSapId: _notaSapId,
      usuarioId: 'usr-ficticio-2',
      usuarioNome: _autorLongo,
      mensagem: _mensagemEditada,
      replyToId: 'com-1',
      createdAt: criadoEmEditado,
      updatedAt: criadoEmEditado.add(const Duration(minutes: 12)),
    ),
  ];
}

List<NotaSapComentario> _comentarioCurtoFicticio() {
  return [
    NotaSapComentario(
      id: 'com-curto-1',
      notaSapId: _notaSapId,
      usuarioId: 'usr-ficticio-3',
      usuarioNome: 'Ana',
      mensagem: 'Verificação técnica fictícia concluída.',
      createdAt: DateTime(2026, 12, 12, 14, 35),
    ),
  ];
}

Future<void> _montarDiscussao(
  WidgetTester tester, {
  required _FakeNotaSapAnaliseService service,
  required AppTheme theme,
  required Size viewportSize,
  double textScale = 1.0,
  ValueNotifier<double>? keyboardInset,
  double? localWidth,
}) async {
  SharedPreferences.setMockInitialValues({});
  await ThemeService.saveTheme(theme);

  tester.view.physicalSize = viewportSize;
  tester.view.devicePixelRatio = 1.0;
  addTearDown(() {
    tester.view.resetPhysicalSize();
    tester.view.resetDevicePixelRatio();
  });

  Widget body = NotaWorkspaceDiscussionTab(
    notaSapId: _notaSapId,
    service: service,
  );
  if (localWidth != null) {
    body = Align(
      alignment: Alignment.topLeft,
      child: SizedBox(width: localWidth, child: body),
    );
  }

  await tester.pumpWidget(
    MaterialApp(
      theme: ThemeService.getThemeData(theme),
      builder: (context, child) {
        if (keyboardInset == null) {
          final mq = MediaQuery.of(context);
          return MediaQuery(
            data: mq.copyWith(textScaler: TextScaler.linear(textScale)),
            child: child!,
          );
        }
        return ValueListenableBuilder<double>(
          valueListenable: keyboardInset,
          builder: (context, insetBottom, _) {
            final mq = MediaQuery.of(context);
            return MediaQuery(
              data: mq.copyWith(
                textScaler: TextScaler.linear(textScale),
                viewInsets: EdgeInsets.only(bottom: insetBottom),
              ),
              child: child!,
            );
          },
        );
      },
      home: Scaffold(body: body),
    ),
  );
  await tester.pump();
  await tester.pumpAndSettle();
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await ThemeService.saveTheme(AppTheme.light);
  });

  tearDown(() async {
    SharedPreferences.setMockInitialValues({});
    await ThemeService.saveTheme(AppTheme.light);
  });

  group('UI-SAP-006.05 — Discussão Técnica no Claro estreito', () {
    testWidgets(
      '360 px exibe autor por extenso, data e (editado) abaixo, Responder acessível e dispose sem rede',
      (tester) async {
        final service = _FakeNotaSapAnaliseService(_comentariosFicticios());

        await _montarDiscussao(
          tester,
          service: service,
          theme: AppTheme.light,
          viewportSize: const Size(360, 800),
        );

        expect(tester.takeException(), isNull);
        expect(service.listarCalls, 1);
        expect(service.assinarCalls, 1);

        final autorFinder = find.text(_autorLongo);
        final dataFinder = find.text(_dataEditadaFormatada);
        final editadoFinder = find.text('(editado)');
        final responderFinder = find.byTooltip('Responder').last;

        expect(autorFinder, findsOneWidget);
        expect(dataFinder, findsOneWidget);
        expect(editadoFinder, findsOneWidget);
        expect(responderFinder, findsOneWidget);

        final autorWidget = tester.widget<Text>(autorFinder);
        expect(autorWidget.maxLines, isNull);
        expect(autorWidget.overflow, isNull);

        final autorRect = tester.getRect(autorFinder);
        final dataRect = tester.getRect(dataFinder);
        final editadoRect = tester.getRect(editadoFinder);
        final responderRect = tester.getRect(responderFinder);

        expect(dataRect.top, greaterThanOrEqualTo(autorRect.bottom - 1));
        expect(editadoRect.top, greaterThanOrEqualTo(autorRect.bottom - 1));
        expect(responderRect.width, greaterThanOrEqualTo(44));
        expect(responderRect.height, greaterThanOrEqualTo(44));
        expect(responderRect.left, greaterThanOrEqualTo(0));
        expect(responderRect.right, lessThanOrEqualTo(360));

        await tester.pumpWidget(const SizedBox.shrink());
        await tester.pump();
        expect(service.cancelarCalls, 1);
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      '360 px com texto 1,6x e teclado preserva barra de resposta, Cancelar tocável e input sem enviar',
      (tester) async {
        final service = _FakeNotaSapAnaliseService(_comentariosFicticios());
        final keyboardInset = ValueNotifier<double>(0);
        addTearDown(keyboardInset.dispose);

        await _montarDiscussao(
          tester,
          service: service,
          theme: AppTheme.light,
          viewportSize: const Size(360, 800),
          textScale: 1.6,
          keyboardInset: keyboardInset,
        );

        expect(tester.takeException(), isNull);

        final responderFinder = find.byTooltip('Responder').last;
        await tester.ensureVisible(responderFinder);
        await tester.pumpAndSettle();
        await tester.tap(responderFinder);
        await tester.pumpAndSettle();

        keyboardInset.value = 260;
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);

        final contextoFinder = find.text('Respondendo a $_autorLongo');
        final previaFinder = find.text('"$_mensagemEditada"');
        final cancelarFinder = find.byTooltip('Cancelar');

        expect(contextoFinder, findsOneWidget);
        expect(previaFinder, findsOneWidget);
        expect(cancelarFinder, findsOneWidget);

        final previaWidget = tester.widget<Text>(previaFinder);
        expect(previaWidget.maxLines, 1);
        expect(previaWidget.overflow, TextOverflow.ellipsis);

        final contextoRect = tester.getRect(contextoFinder);
        final previaRect = tester.getRect(previaFinder);
        final cancelarRect = tester.getRect(cancelarFinder);

        expect(previaRect.top, greaterThanOrEqualTo(contextoRect.bottom - 1));
        expect(cancelarRect.width, greaterThanOrEqualTo(44));
        expect(cancelarRect.height, greaterThanOrEqualTo(44));
        expect(cancelarRect.left, greaterThanOrEqualTo(0));
        expect(cancelarRect.right, lessThanOrEqualTo(360));

        await tester.enterText(
          find.byType(TextField),
          'Rascunho técnico fictício sem envio',
        );
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        expect(
          find.text('Rascunho técnico fictício sem envio'),
          findsOneWidget,
        );
        expect(service.adicionarCalls, 0);

        await tester.tap(cancelarFinder);
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        expect(find.byTooltip('Cancelar'), findsNothing);
        expect(contextoFinder, findsNothing);
        expect(service.adicionarCalls, 0);
      },
    );

    testWidgets(
      '390 px com texto 1,6x e teclado mantém cabeçalho, barra de resposta/cancelar e input sem enviar',
      (tester) async {
        final service = _FakeNotaSapAnaliseService(_comentariosFicticios());
        final keyboardInset = ValueNotifier<double>(0);
        addTearDown(keyboardInset.dispose);

        await _montarDiscussao(
          tester,
          service: service,
          theme: AppTheme.light,
          viewportSize: const Size(390, 844),
          textScale: 1.6,
          keyboardInset: keyboardInset,
        );

        expect(tester.takeException(), isNull);

        final autorRect = tester.getRect(find.text(_autorLongo));
        final dataRect = tester.getRect(find.text(_dataEditadaFormatada));
        expect(dataRect.top, greaterThanOrEqualTo(autorRect.bottom - 1));

        final responderFinder = find.byTooltip('Responder').last;
        await tester.ensureVisible(responderFinder);
        await tester.pumpAndSettle();
        await tester.tap(responderFinder);
        await tester.pumpAndSettle();

        keyboardInset.value = 260;
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);

        final cancelarFinder = find.byTooltip('Cancelar');
        expect(find.text('Respondendo a $_autorLongo'), findsOneWidget);
        expect(find.text('"$_mensagemEditada"'), findsOneWidget);
        expect(cancelarFinder, findsOneWidget);

        final cancelarRect = tester.getRect(cancelarFinder);
        expect(cancelarRect.width, greaterThanOrEqualTo(44));
        expect(cancelarRect.height, greaterThanOrEqualTo(44));
        expect(cancelarRect.right, lessThanOrEqualTo(390));

        await tester.enterText(
          find.byType(TextField),
          'Texto de teste em 390 px sem envio',
        );
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        expect(service.adicionarCalls, 0);

        await tester.tap(cancelarFinder);
        await tester.pumpAndSettle();
        expect(find.byTooltip('Cancelar'), findsNothing);
        expect(service.adicionarCalls, 0);
      },
    );

    testWidgets(
      'usa largura local < TFBreakpoints.xs no Claro mesmo em viewport desktop',
      (tester) async {
        final service = _FakeNotaSapAnaliseService(_comentariosFicticios());

        await _montarDiscussao(
          tester,
          service: service,
          theme: AppTheme.light,
          viewportSize: const Size(1280, 800),
          localWidth: 360,
        );

        expect(tester.takeException(), isNull);

        final autorRect = tester.getRect(find.text(_autorLongo));
        final dataRect = tester.getRect(find.text(_dataEditadaFormatada));
        expect(dataRect.top, greaterThanOrEqualTo(autorRect.bottom - 1));
      },
    );
  });

  group('UI-SAP-006.05 — Preservação fora do Claro estreito', () {
    testWidgets(
      'Desktop no tema Claro (>= TFBreakpoints.xs) preserva Row de cabeçalho e barra de resposta existente',
      (tester) async {
        final service = _FakeNotaSapAnaliseService(_comentariosFicticios());

        await _montarDiscussao(
          tester,
          service: service,
          theme: AppTheme.light,
          viewportSize: const Size(1024, 800),
        );

        expect(tester.takeException(), isNull);

        final autorRect = tester.getRect(find.text(_autorLongo));
        final dataRect = tester.getRect(find.text(_dataEditadaFormatada));
        expect((dataRect.center.dy - autorRect.center.dy).abs(), lessThan(8));
        expect(dataRect.left, greaterThanOrEqualTo(autorRect.right - 1));

        await tester.tap(find.byTooltip('Responder').last);
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);

        expect(
          find.text('Respondendo a $_autorLongo: "$_mensagemEditada"'),
          findsOneWidget,
        );

        await tester.tap(find.byTooltip('Cancelar'));
        await tester.pumpAndSettle();
        expect(find.byTooltip('Cancelar'), findsNothing);
      },
    );

    testWidgets(
      'Tema Dark em 360 px preserva composição existente (não ativa Claro estreito)',
      (tester) async {
        final service = _FakeNotaSapAnaliseService(_comentarioCurtoFicticio());

        await _montarDiscussao(
          tester,
          service: service,
          theme: AppTheme.dark,
          viewportSize: const Size(360, 800),
        );

        expect(tester.takeException(), isNull);

        final autorRect = tester.getRect(find.text('Ana'));
        final dataRect = tester.getRect(find.text(_dataEditadaFormatada));
        expect((dataRect.center.dy - autorRect.center.dy).abs(), lessThan(8));
        expect(dataRect.left, greaterThanOrEqualTo(autorRect.right - 1));

        await tester.tap(find.byTooltip('Responder'));
        await tester.pumpAndSettle();
        expect(
          find.text(
            'Respondendo a Ana: "Verificação técnica fictícia concluída."',
          ),
          findsOneWidget,
        );
      },
    );

    testWidgets(
      'Tema Axia em 360 px preserva composição existente mesmo com Brightness.light',
      (tester) async {
        final service = _FakeNotaSapAnaliseService(_comentarioCurtoFicticio());

        await _montarDiscussao(
          tester,
          service: service,
          theme: AppTheme.axia,
          viewportSize: const Size(360, 800),
        );

        expect(tester.takeException(), isNull);

        final autorRect = tester.getRect(find.text('Ana'));
        final dataRect = tester.getRect(find.text(_dataEditadaFormatada));
        expect((dataRect.center.dy - autorRect.center.dy).abs(), lessThan(8));
        expect(dataRect.left, greaterThanOrEqualTo(autorRect.right - 1));

        await tester.tap(find.byTooltip('Responder'));
        await tester.pumpAndSettle();
        expect(
          find.text(
            'Respondendo a Ana: "Verificação técnica fictícia concluída."',
          ),
          findsOneWidget,
        );
      },
    );
  });
}
