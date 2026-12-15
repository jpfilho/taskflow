import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:task2026/design_system/taskflow_design_system.dart';
import 'package:task2026/models/confirmacao.dart';
import 'package:task2026/models/confirmacao_sap.dart';
import 'package:task2026/services/confirmacao_sap_service.dart';
import 'package:task2026/services/confirmacao_service.dart';
import 'package:task2026/widgets/confirmacao_form_dialog.dart';

import '../integracao_local/captura_r3.dart';

class _FakeConfirmacaoService implements ConfirmacaoService {
  int createCalls = 0;
  int updateCalls = 0;
  Map<String, dynamic>? lastPayload;

  @override
  Future<Confirmacao> create(Map<String, dynamic> payload) async {
    createCalls++;
    lastPayload = payload;
    throw StateError('Gravação real bloqueada no teste');
  }

  @override
  Future<Confirmacao> update(String id, Map<String, dynamic> payload) async {
    updateCalls++;
    lastPayload = payload;
    throw StateError('Gravação real bloqueada no teste');
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _FakeConfirmacaoSapService implements ConfirmacaoSapService {
  final List<ConfirmacaoSap> items;
  int listCalls = 0;
  String? lastFilterOrdem;

  _FakeConfirmacaoSapService({this.items = const []});

  @override
  Future<({List<ConfirmacaoSap> itens, int total})> getPagina({
    String? search,
    Map<String, dynamic>? filters,
    int page = 0,
    int pageSize = 50,
  }) async {
    final itens = await list(
      search: search,
      filters: filters,
      page: page,
      pageSize: pageSize,
    );
    final total = await count(search: search, filters: filters);
    return (itens: itens, total: total);
  }

  @override
  Future<List<ConfirmacaoSap>> list({
    String? search,
    Map<String, dynamic>? filters,
    int page = 0,
    int pageSize = 50,
  }) async {
    listCalls++;
    if (filters != null && filters['ordem'] is String) {
      lastFilterOrdem = filters['ordem'] as String;
    }
    return items;
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

double _wcagContrastRatio(Color a, Color b) {
  final l1 = a.computeLuminance();
  final l2 = b.computeLuminance();
  final brightest = math.max(l1, l2);
  final darkest = math.min(l1, l2);
  return (brightest + 0.05) / (darkest + 0.05);
}

Future<void> _pumpDialogHost(
  WidgetTester tester, {
  required Size viewportSize,
  required WidgetBuilder dialogBuilder,
  ThemeData? theme,
  double textScale = 1.0,
  double keyboardHeight = 0.0,
}) async {
  tester.view.physicalSize = viewportSize;
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);

  await tester.pumpWidget(
    MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: theme ?? TaskFlowTheme.light(),
      themeMode: ThemeMode.light,
      locale: const Locale('pt', 'BR'),
      supportedLocales: const [Locale('pt', 'BR')],
      localizationsDelegates: const [
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      builder: (context, child) {
        final media = MediaQuery.of(context);
        return MediaQuery(
          data: media.copyWith(
            textScaler: TextScaler.linear(textScale),
            viewInsets: EdgeInsets.only(bottom: keyboardHeight),
          ),
          child: child!,
        );
      },
      home: Scaffold(
        body: Builder(
          builder: (ctx) => Center(
            child: ElevatedButton(
              onPressed: () {
                showDialog<bool>(
                  context: ctx,
                  builder: dialogBuilder,
                );
              },
              child: const Text('Abrir Confirmação'),
            ),
          ),
        ),
      ),
    ),
  );
  await tester.pump();
}

void main() {
  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    SharedPreferences.setMockInitialValues({});
    await Supabase.initialize(
      url: 'http://127.0.0.1:9',
      anonKey: 'formulario-iw41-fixture-local',
      authOptions: const FlutterAuthClientOptions(
        autoRefreshToken: false,
        detectSessionInUri: false,
        localStorage: EmptyLocalStorage(),
      ),
      httpClient: MockClient((_) async => throw StateError('Rede bloqueada no teste')),
    );
  });

  group('UI-HORAS-004 — ConfirmacaoFormDialog (Tema Claro)', () {
    testWidgets(
      '360x780 @ 1.6x com teclado aberto (widget real): Salvar/Cancelar alcançáveis, validação local e cancelamento',
      (tester) async {
        const keyboardHeight = 280.0;

        await prepararCapturaR3(tester);
        await _pumpDialogHost(
          tester,
          viewportSize: const Size(360, 780),
          textScale: 1.6,
          keyboardHeight: keyboardHeight,
          dialogBuilder: (_) => const ConfirmacaoFormDialog(),
        );

        await tester.tap(find.text('Abrir Confirmação'));
        await tester.pumpAndSettle();

        expect(find.byType(ConfirmacaoFormDialog), findsOneWidget);
        expect(find.text('Nova Confirmação'), findsOneWidget);
        expect(
          find.byKey(const ValueKey('confirmacao_form_action_footer')),
          findsOneWidget,
        );
        expect(tester.takeException(), isNull);

        // Identidade navy TFDS no AppBar do Tema Claro
        final appBar = tester.widget<AppBar>(find.byType(AppBar));
        expect(appBar.backgroundColor, TFPrimitiveColors.navy800);

        // Rótulos longos renderizados sem overflow
        expect(find.text('Ordem *'), findsOneWidget);
        expect(find.text('Nº Pessoal (Matrícula) *'), findsOneWidget);

        // Ações Salvar e Cancelar visíveis acima do teclado sem necessidade de rolar
        final saveRect = tester.getRect(find.text('Salvar'));
        final cancelRect = tester.getRect(find.text('Cancelar'));
        const visibleBottomAboveKeyboard = 780.0 - keyboardHeight;

        expect(saveRect.bottom, lessThanOrEqualTo(visibleBottomAboveKeyboard));
        expect(cancelRect.bottom, lessThanOrEqualTo(visibleBottomAboveKeyboard));
        expect(saveRect.right, lessThanOrEqualTo(360.0));
        expect(cancelRect.left, greaterThanOrEqualTo(0.0));
        await capturarR3(tester, 'iw41-form-acoes-com-teclado', pasta: 'r13');

        // Validação local impede envio quando obrigatórios estão vazios
        await tester.tap(find.text('Salvar'));
        await tester.pumpAndSettle();
        expect(find.text('Campo obrigatório'), findsAtLeastNWidgets(3));
        expect(find.byType(ConfirmacaoFormDialog), findsOneWidget);
        expect(tester.takeException(), isNull);

        // Cancelamento fecha o diálogo
        await tester.tap(find.text('Cancelar'));
        await tester.pumpAndSettle();
        expect(find.byType(ConfirmacaoFormDialog), findsNothing);
      },
    );

    testWidgets(
      '390x844 @ 1.6x com teclado aberto: validação local sem gravação real, rolagem completa e agrupamento empilhado de data/hora',
      (tester) async {
        final fakeService = _FakeConfirmacaoService();
        final fakeSapService = _FakeConfirmacaoSapService();
        const keyboardHeight = 280.0;

        await _pumpDialogHost(
          tester,
          viewportSize: const Size(390, 844),
          textScale: 1.6,
          keyboardHeight: keyboardHeight,
          dialogBuilder: (_) => ConfirmacaoFormDialog(
            service: fakeService,
            sapService: fakeSapService,
          ),
        );

        await tester.tap(find.text('Abrir Confirmação'));
        await tester.pumpAndSettle();

        // Trabalho Real e Unidade empilhados verticalmente em 390px @ 1.6x
        final trabRect = tester.getRect(
          find.widgetWithText(TextFormField, 'Trabalho Real *'),
        );
        final unidRect = tester.getRect(
          find.widgetWithText(TextFormField, 'Unidade *'),
        );
        expect(trabRect.bottom, lessThanOrEqualTo(unidRect.top));

        // Validação local ao acionar Salvar com obrigatórios vazios (nunca grava)
        await tester.tap(find.text('Salvar'));
        await tester.pumpAndSettle();

        expect(find.text('Campo obrigatório'), findsAtLeastNWidgets(3));
        expect(fakeService.createCalls, 0);
        expect(fakeService.updateCalls, 0);
        expect(tester.takeException(), isNull);

        // Rolagem até dropdowns obrigatórios confirma validação preservada fora da dobra
        await tester.ensureVisible(find.text('Confirmação Final (S/N)'));
        await tester.pumpAndSettle();
        expect(find.text('Obrigatório'), findsAtLeastNWidgets(2));

        // Rolagem até Datas e Horários e Texto Confirmação
        await tester.ensureVisible(find.text('Fim da Execução'));
        await tester.pumpAndSettle();

        expect(find.text('Datas e Horários'), findsOneWidget);
        expect(find.text('Início da Execução'), findsOneWidget);
        expect(find.text('Fim da Execução'), findsOneWidget);

        final dataInicioRect = tester.getRect(
          find.widgetWithText(OutlinedButton, 'Data de Início'),
        );
        final horaInicioRect = tester.getRect(
          find.widgetWithText(OutlinedButton, 'Hora de Início'),
        );
        expect(dataInicioRect.bottom, lessThanOrEqualTo(horaInicioRect.top));
        expect(dataInicioRect.right, lessThanOrEqualTo(390.0));
        expect(horaInicioRect.right, lessThanOrEqualTo(390.0));

        final dataFimRect = tester.getRect(
          find.widgetWithText(OutlinedButton, 'Data de Fim'),
        );
        final horaFimRect = tester.getRect(
          find.widgetWithText(OutlinedButton, 'Hora de Fim'),
        );
        expect(dataFimRect.bottom, lessThanOrEqualTo(horaFimRect.top));
        expect(dataFimRect.right, lessThanOrEqualTo(390.0));
        expect(horaFimRect.right, lessThanOrEqualTo(390.0));

        await tester.ensureVisible(find.text('Texto Confirmação'));
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);

        // Rodapé permanece fixo acima do teclado após rolagem
        final saveRectAfterScroll = tester.getRect(find.text('Salvar'));
        expect(
          saveRectAfterScroll.bottom,
          lessThanOrEqualTo(844.0 - keyboardHeight),
        );

        await tester.tap(find.text('Cancelar'));
        await tester.pumpAndSettle();
        expect(find.byType(ConfirmacaoFormDialog), findsNothing);
        expect(fakeService.createCalls, 0);
        expect(fakeService.updateCalls, 0);
      },
    );

    testWidgets(
      '360x780 @ 1.6x: preserva consulta SAP simulada e preenchimento com descrições longas sem overflow',
      (tester) async {
        final fakeService = _FakeConfirmacaoService();
        final fakeSapService = _FakeConfirmacaoSapService(
          items: [
            ConfirmacaoSap(
              confirmacao: 'CONF-SIM-001',
              ordem: '400099123',
              operacao: '0010',
              subOperacao: '',
              textoBreveOperacao:
                  'Inspeção termográfica preventiva em transformador de potência 230kV com registro fotográfico',
              centroTrabalho: 'MANUT-ELETRICA-SE01',
              centroCusto: 'CC-4010',
              criadoPor: 'Colaborador Fictício Teste',
              trabalhoReal: 4.5,
              dataConfirmacao: DateTime(2026, 12, 11),
              restricaoInicio: DateTime(2026, 12, 10),
              resHorIn: '08:30:00',
              fimRestricao: DateTime(2026, 12, 11),
              resHoraF: '13:00:00',
            ),
            ConfirmacaoSap(
              confirmacao: 'CONF-SIM-002',
              ordem: '400099123',
              operacao: '0020',
              subOperacao: '',
              textoBreveOperacao:
                  'Verificação complementar de relés e ensaios de proteção',
              centroTrabalho: 'MANUT-PROT-SE01',
              centroCusto: 'CC-4020',
              trabalhoReal: 2.0,
            ),
          ],
        );

        await _pumpDialogHost(
          tester,
          viewportSize: const Size(360, 780),
          textScale: 1.6,
          dialogBuilder: (_) => ConfirmacaoFormDialog(
            initialOrdem: '400099123',
            service: fakeService,
            sapService: fakeSapService,
          ),
        );

        await tester.tap(find.text('Abrir Confirmação'));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 800));
        await tester.pumpAndSettle();

        expect(fakeSapService.listCalls, greaterThanOrEqualTo(1));
        expect(fakeSapService.lastFilterOrdem, '400099123');
        expect(find.text('4.50'), findsOneWidget);
        expect(find.text('MANUT-ELETRICA-SE01'), findsOneWidget);
        expect(tester.takeException(), isNull);

        await tester.ensureVisible(find.text('Fim da Execução'));
        await tester.pumpAndSettle();
        expect(find.text('08:30'), findsOneWidget);
        expect(find.text('13:00'), findsOneWidget);
        expect(tester.takeException(), isNull);

        await tester.tap(find.text('Cancelar'));
        await tester.pumpAndSettle();
        expect(fakeService.createCalls, 0);
        expect(fakeService.updateCalls, 0);
      },
    );

    testWidgets(
      'Desktop 1440x900 @ 1.0x (Edição): exibe diálogo navy, campos e data/hora lado a lado, rola e cancela sem gravação',
      (tester) async {
        final fakeService = _FakeConfirmacaoService();
        final fakeSapService = _FakeConfirmacaoSapService();
        final confirmacaoFicticia = Confirmacao(
          id: 'conf-ficticia-01',
          ordem: '400088776',
          operacao2: '0010',
          centroDeTrabalho: 'MANUT-LT-NORTE',
          centro: 'CC-2100',
          nomes: 'Técnico Simulado',
          nPessoal: '990012',
          trabReal: 6.25,
          unid: 'H',
          datInicioExec: DateTime(2026, 12, 10),
          horaInicio: '08:15:00',
          datFimExec: DateTime(2026, 12, 11),
          horaFim: '12:45:00',
          dataLancamento: DateTime(2026, 12, 12),
          textoConfirmacao: 'Atividade simulada concluída dentro da janela.',
          confirmacaoFinal: 'NAO',
          sTrabRestante: 'SIM',
          tipoAtividade: 'HCOOM',
        );

        await _pumpDialogHost(
          tester,
          viewportSize: const Size(1440, 900),
          textScale: 1.0,
          dialogBuilder: (_) => ConfirmacaoFormDialog(
            confirmacao: confirmacaoFicticia,
            service: fakeService,
            sapService: fakeSapService,
          ),
        );

        await tester.tap(find.text('Abrir Confirmação'));
        await tester.pumpAndSettle();

        expect(find.byType(Dialog), findsOneWidget);
        expect(find.text('Editar Confirmação'), findsOneWidget);
        expect(tester.takeException(), isNull);

        final headerContainer = tester.widget<Container>(
          find.byKey(const ValueKey('confirmacao_form_desktop_header')),
        );
        final headerDecoration = headerContainer.decoration as BoxDecoration;
        expect(headerDecoration.color, TFPrimitiveColors.navy800);

        final trabRect = tester.getRect(
          find.widgetWithText(TextFormField, 'Trabalho Real *'),
        );
        final unidRect = tester.getRect(
          find.widgetWithText(TextFormField, 'Unidade *'),
        );
        expect(trabRect.right, lessThanOrEqualTo(unidRect.left));
        expect((trabRect.top - unidRect.top).abs(), lessThan(4.0));

        expect(
          tester.getRect(find.text('Salvar')).bottom,
          lessThanOrEqualTo(900.0),
        );
        expect(
          tester.getRect(find.text('Cancelar')).bottom,
          lessThanOrEqualTo(900.0),
        );

        await tester.ensureVisible(find.text('Fim da Execução'));
        await tester.pumpAndSettle();

        final dataInicioRect = tester.getRect(
          find.widgetWithText(OutlinedButton, 'Data de Início'),
        );
        final horaInicioRect = tester.getRect(
          find.widgetWithText(OutlinedButton, 'Hora de Início'),
        );
        expect(dataInicioRect.right, lessThanOrEqualTo(horaInicioRect.left));
        expect((dataInicioRect.top - horaInicioRect.top).abs(), lessThan(4.0));

        expect(find.text('10/12/2026'), findsOneWidget);
        expect(find.text('08:15'), findsOneWidget);
        expect(find.text('11/12/2026'), findsOneWidget);
        expect(find.text('12:45'), findsOneWidget);

        await tester.tap(find.text('Cancelar'));
        await tester.pumpAndSettle();

        expect(find.byType(ConfirmacaoFormDialog), findsNothing);
        expect(fakeService.createCalls, 0);
        expect(fakeService.updateCalls, 0);
      },
    );

    testWidgets(
      'Desktop 1440x900 @ 1.6x: validação local sem gravação, rolagem e ações fixas sem overflow',
      (tester) async {
        final fakeService = _FakeConfirmacaoService();
        final fakeSapService = _FakeConfirmacaoSapService();

        await _pumpDialogHost(
          tester,
          viewportSize: const Size(1440, 900),
          textScale: 1.6,
          dialogBuilder: (_) => ConfirmacaoFormDialog(
            service: fakeService,
            sapService: fakeSapService,
          ),
        );

        await tester.tap(find.text('Abrir Confirmação'));
        await tester.pumpAndSettle();

        expect(find.byType(Dialog), findsOneWidget);
        expect(tester.takeException(), isNull);

        await tester.tap(find.text('Salvar'));
        await tester.pumpAndSettle();

        expect(find.text('Campo obrigatório'), findsAtLeastNWidgets(3));
        expect(fakeService.createCalls, 0);
        expect(fakeService.updateCalls, 0);

        await tester.ensureVisible(find.text('Texto Confirmação'));
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);

        await tester.tap(find.text('Cancelar'));
        await tester.pumpAndSettle();
        expect(find.byType(ConfirmacaoFormDialog), findsNothing);
      },
    );

    testWidgets(
      'Isolamento de tema: aplica nova apresentação somente no Claro e preserva caminho legado em Escuro e AXIA',
      (tester) async {
        for (final legacyTheme in [
          TaskFlowTheme.dark(),
          TaskFlowTheme.axia(),
        ]) {
          final fakeService = _FakeConfirmacaoService();
          final fakeSapService = _FakeConfirmacaoSapService();

          await _pumpDialogHost(
            tester,
            viewportSize: const Size(1440, 900),
            theme: legacyTheme,
            dialogBuilder: (_) => ConfirmacaoFormDialog(
              service: fakeService,
              sapService: fakeSapService,
            ),
          );

          await tester.tap(find.text('Abrir Confirmação'));
          await tester.pumpAndSettle();

          expect(find.byType(ConfirmacaoFormDialog), findsOneWidget);
          expect(
            find.byKey(const ValueKey('confirmacao_form_action_footer')),
            findsNothing,
          );
          expect(
            find.byKey(const ValueKey('confirmacao_form_desktop_header')),
            findsNothing,
          );
          expect(find.text('Início da Execução'), findsNothing);
          expect(find.byType(ListView), findsOneWidget);
          expect(tester.takeException(), isNull);

          await tester.scrollUntilVisible(
            find.text('Cancelar'),
            200,
            scrollable: find
                .descendant(
                  of: find.byType(ListView),
                  matching: find.byType(Scrollable),
                )
                .first,
          );
          await tester.tap(find.text('Cancelar'));
          await tester.pumpAndSettle();
          expect(find.byType(ConfirmacaoFormDialog), findsNothing);
        }
      },
    );

    testWidgets(
      'Tema Claro (widget real): texto vazio "Selecionar" habilitado em Data/Hora usa textSecondary com contraste >= 4,5:1',
      (tester) async {
        await _pumpDialogHost(
          tester,
          viewportSize: const Size(390, 844),
          textScale: 1.6,
          dialogBuilder: (_) => const ConfirmacaoFormDialog(),
        );

        await tester.tap(find.text('Abrir Confirmação'));
        await tester.pumpAndSettle();

        await tester.ensureVisible(find.text('Fim da Execução'));
        await tester.pumpAndSettle();

        final lightColors = TFSemanticColors.light();
        for (final pickerLabel in const [
          'Data de Início',
          'Hora de Início',
          'Data de Fim',
          'Hora de Fim',
        ]) {
          final buttonFinder = find.widgetWithText(OutlinedButton, pickerLabel);
          expect(buttonFinder, findsOneWidget);

          final button = tester.widget<OutlinedButton>(buttonFinder);
          expect(button.onPressed, isNotNull);

          final bgColor = button.style?.backgroundColor?.resolve(
            const <WidgetState>{},
          );
          expect(bgColor, isNotNull);
          expect(bgColor, lightColors.surface);

          final valueText = tester.widget<Text>(
            find.descendant(
              of: buttonFinder,
              matching: find.text('Selecionar'),
            ),
          );
          final appliedColor = valueText.style?.color;
          expect(appliedColor, lightColors.textSecondary);
          expect(appliedColor, isNot(lightColors.textMuted));
          expect(
            _wcagContrastRatio(appliedColor!, bgColor!),
            greaterThanOrEqualTo(4.5),
            reason: 'Contraste de "Selecionar" em $pickerLabel sobre surface',
          );
        }

        await tester.tap(find.text('Cancelar'));
        await tester.pumpAndSettle();
        expect(find.byType(ConfirmacaoFormDialog), findsNothing);
      },
    );
  });
}
