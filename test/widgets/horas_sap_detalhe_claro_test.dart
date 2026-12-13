import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:task2026/config/supabase_config.dart';
import 'package:task2026/design_system/taskflow_design_system.dart';
import 'package:task2026/models/hora_sap.dart';
import 'package:task2026/services/hora_sap_service.dart';
import 'package:task2026/widgets/confirmacao_form_dialog.dart';
import 'package:task2026/widgets/horas_sap_view.dart';

class _FakeHoraSAPService implements HoraSAPService {
  final List<HoraSAP> _dados;
  int getAllHorasCalls = 0;
  int contarHorasCalls = 0;
  int? ultimoLimit;
  int? ultimoOffset;

  _FakeHoraSAPService(this._dados);

  @override
  Future<List<HoraSAP>> getAllHoras({
    String? filtroTipoOrdem,
    List<String>? filtroOrdens,
    List<String>? filtroOperacoes,
    List<String>? filtroTipoAtividade,
    List<String>? filtroNumeroPessoa,
    List<String>? filtroNomeEmpregado,
    List<String>? filtroStatusSistema,
    List<String>? filtroCentroTrabalho,
    DateTime? dataLancamentoInicio,
    DateTime? dataLancamentoFim,
    int? limit,
    int? offset,
    String? searchQuery,
  }) async {
    getAllHorasCalls++;
    ultimoLimit = limit;
    ultimoOffset = offset;
    final start = offset ?? 0;
    if (start >= _dados.length) return const [];
    final end = limit != null
        ? (start + limit > _dados.length ? _dados.length : start + limit)
        : _dados.length;
    return _dados.sublist(start, end);
  }

  @override
  Future<int> contarHoras({
    String? filtroTipoOrdem,
    List<String>? filtroOrdens,
    List<String>? filtroOperacoes,
    List<String>? filtroTipoAtividade,
    List<String>? filtroNumeroPessoa,
    List<String>? filtroNomeEmpregado,
    List<String>? filtroStatusSistema,
    List<String>? filtroCentroTrabalho,
    DateTime? dataLancamentoInicio,
    DateTime? dataLancamentoFim,
    String? searchQuery,
  }) async {
    contarHorasCalls++;
    return _dados.length;
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

Future<void> _garantirSupabaseConfigOffline() async {
  TestWidgetsFlutterBinding.ensureInitialized();
  SharedPreferences.setMockInitialValues({});
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
  for (final channelName in const [
    'com.llfbandit.app_links/messages',
    'com.llfbandit.app_links/events',
  ]) {
    messenger.setMockMethodCallHandler(
      MethodChannel(channelName),
      (_) async => null,
    );
  }
  try {
    SupabaseConfig.client;
  } catch (_) {
    await SupabaseConfig.initialize();
  }
}

HoraSAP _buildFixtureLonga() {
  return HoraSAP(
    id: 'hora-sap-ui-horas-002',
    dataLancamento: DateTime(2026, 12, 10),
    inicioReal: DateTime(2026, 12, 9),
    dataFimReal: DateTime(2026, 12, 10),
    horaInicioReal: '07:35:00',
    tipoOrdem: 'ZPM2 - Manutenção Corretiva Prioritária de Subestação',
    ordem: '400099887766-SUBESTACAO-NORTE-EQUIPAMENTO-PRINCIPAL-2026',
    operacao: '0040 - Inspeção Termográfica e Reapertamento Completo',
    trabalhoReal: 14.75,
    trabalhoPlanejado: 12.50,
    trabalhoRestante: 2.25,
    tipoAtividadeReal: 'HHE100 - Hora Extra Especial de Campo',
    numeroPessoa: '000987654321',
    nomeEmpregado:
        'Carlos Eduardo Albuquerque Fernandes Nascimento da Silva Junior',
    statusSistema:
        'CONF PARC LIB - Confirmação Parcial Aguardando Revisão Técnica de Campo',
    textoConfirmacao:
        'Executada intervenção completa no transformador auxiliar T-04 com '
        'substituição de buchas de vedação, reaperto de barramentos, ensaio de '
        'isolação elétrica e validação operacional junto à equipe de operação '
        'regional sem pendências críticas de segurança.',
    confirmacao: '0000123456789012345',
    std: 'STD-MANUT-ELETRICA-2026-REV04',
    finalizado: 'SIM - Confirmado Final',
    campoS: 'S - Liberado para Faturamento e Auditoria',
    centroTrabalhoReal:
        'CT-MANUT-ELET-REGIONAL-NORDESTE-EQUIPE-ALTA-TENSAO-01',
  );
}

HoraSAP _buildFixtureMinimaSemOrdem() {
  return HoraSAP(
    id: 'hora-sap-minima',
    ordem: null,
    operacao: '0010',
    trabalhoReal: 3.5,
    statusSistema: 'CNF',
    textoConfirmacao: '',
    centroTrabalhoReal: '-',
  );
}

void _configurarViewport(WidgetTester tester, Size viewportSize) {
  tester.view.physicalSize = viewportSize;
  tester.view.devicePixelRatio = 1.0;
  addTearDown(() {
    tester.view.resetPhysicalSize();
    tester.view.resetDevicePixelRatio();
  });
}

Future<void> _pumpHorasView(
  WidgetTester tester, {
  required Size viewportSize,
  required ThemeData theme,
  required HoraSAPService service,
  double textScale = 1.0,
  VoidCallback? onRefresh,
}) async {
  _configurarViewport(tester, viewportSize);

  await tester.pumpWidget(
    MaterialApp(
      theme: theme,
      builder: (context, child) {
        return MediaQuery(
          data: MediaQuery.of(context).copyWith(
            textScaler: TextScaler.linear(textScale),
          ),
          child: child!,
        );
      },
      home: HorasSAPView(
        key: ObjectKey(service),
        modoVisualizacao: 'tabela',
        service: service,
        onRefresh: onRefresh,
      ),
    ),
  );
  await tester.pumpAndSettle();
}

Future<void> _pumpDetalheClaroDireto(
  WidgetTester tester, {
  required Size viewportSize,
  required HoraSAP hora,
  required double textScale,
  required VoidCallback onFechar,
  required VoidCallback onUsarNaConfirmacao,
}) async {
  _configurarViewport(tester, viewportSize);

  await tester.pumpWidget(
    MaterialApp(
      theme: TaskFlowTheme.light(),
      builder: (context, child) {
        return MediaQuery(
          data: MediaQuery.of(context).copyWith(
            textScaler: TextScaler.linear(textScale),
          ),
          child: child!,
        );
      },
      home: Scaffold(
        body: HoraSAPDetalheClaroDialog(
          hora: hora,
          onFechar: onFechar,
          onUsarNaConfirmacao: onUsarNaConfirmacao,
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  setUpAll(_garantirSupabaseConfigOffline);

  group('UI-HORAS-002 _mostrarDetalhesHora no Tema Claro', () {
    testWidgets(
      'desktop 1440 abre pelo ponto de entrada real da tabela, exibe valores longos, rótulos, status, rolagem e fluxo real de ConfirmacaoFormDialog',
      (tester) async {
        final fixture = _buildFixtureLonga();
        final fakeService = _FakeHoraSAPService([fixture]);
        int refreshCount = 0;

        await _pumpHorasView(
          tester,
          viewportSize: const Size(1440, 900),
          theme: TaskFlowTheme.light(),
          service: fakeService,
          onRefresh: () => refreshCount++,
        );

        // Caminho genuíno de paginação exercitado na carga inicial
        expect(fakeService.getAllHorasCalls, equals(1));
        expect(fakeService.contarHorasCalls, equals(1));
        expect(fakeService.ultimoLimit, equals(50));
        expect(fakeService.ultimoOffset, equals(0));

        final visualizarBtn = find.byTooltip('Visualizar');
        expect(visualizarBtn, findsOneWidget);
        await tester.tap(visualizarBtn);
        await tester.pumpAndSettle();

        expect(tester.takeException(), isNull);
        final dialogFinder =
            find.byKey(const ValueKey('horas_sap_detalhe_claro_dialog'));
        expect(dialogFinder, findsOneWidget);
        Finder inDialog(Finder matching) =>
            find.descendant(of: dialogFinder, matching: matching);

        final dialogRect = tester.getRect(dialogFinder);
        expect(dialogRect.left, greaterThanOrEqualTo(0));
        expect(dialogRect.right, lessThanOrEqualTo(1440));
        expect(dialogRect.top, greaterThanOrEqualTo(0));
        expect(dialogRect.bottom, lessThanOrEqualTo(900));

        // Cabeçalho e seções estruturais no Claro
        expect(
          inDialog(find.text('Detalhes da Hora: ${fixture.ordem}')),
          findsOneWidget,
        );
        expect(inDialog(find.text('Cronologia')), findsOneWidget);
        expect(inDialog(find.text('Ordem e Trabalho')), findsOneWidget);
        expect(inDialog(find.text('Execução e Status')), findsOneWidget);
        expect(
          inDialog(find.text('Confirmação e Encerramento')),
          findsOneWidget,
        );

        // Todos os 20 rótulos e valores preservados
        for (final label in const [
          'Data Lançamento:',
          'Início Real:',
          'Data Fim Real:',
          'Hora Início Real:',
          'Tipo Ordem:',
          'Ordem:',
          'Operação:',
          'Trabalho Real:',
          'Trabalho Planejado:',
          'Trabalho Restante:',
          'Tipo Atividade Real:',
          'Número Pessoa:',
          'Nome Empregado:',
          'Status Sistema:',
          'Texto Confirmação:',
          'Confirmação:',
          'STD:',
          'Finalizado:',
          'Campo S:',
          'Centro Trabalho Real:',
        ]) {
          expect(inDialog(find.text(label)), findsOneWidget);
        }

        expect(inDialog(find.text('10/12/2026')), findsNWidgets(2));
        expect(inDialog(find.text('09/12/2026')), findsOneWidget);
        expect(inDialog(find.text('07:35:00')), findsOneWidget);
        expect(inDialog(find.text('14.75')), findsOneWidget);
        expect(inDialog(find.text('12.50')), findsOneWidget);
        expect(inDialog(find.text('2.25')), findsOneWidget);
        expect(inDialog(find.text(fixture.nomeEmpregado!)), findsOneWidget);
        expect(inDialog(find.text(fixture.statusSistema!)), findsOneWidget);
        expect(inDialog(find.text(fixture.textoConfirmacao!)), findsOneWidget);
        expect(inDialog(find.text(fixture.finalizado!)), findsOneWidget);
        expect(
          inDialog(find.text(fixture.centroTrabalhoReal!)),
          findsOneWidget,
        );

        // Rolagem alcança o final e mantém etiqueta e conteúdo acessíveis
        final scrollableFinder = find.descendant(
          of: find.byKey(const ValueKey('horas_sap_detalhe_claro_scroll')),
          matching: find.byType(Scrollable),
        );
        expect(scrollableFinder, findsOneWidget);
        final scrollableState = tester.state<ScrollableState>(scrollableFinder);
        if (scrollableState.position.maxScrollExtent > 0) {
          scrollableState.position
              .jumpTo(scrollableState.position.maxScrollExtent);
          await tester.pumpAndSettle();
        }

        final scrollRect = tester.getRect(scrollableFinder);
        final ultimoCampoFinder = inDialog(find.text('Centro Trabalho Real:'));
        final ultimoValorFinder =
            inDialog(find.text(fixture.centroTrabalhoReal!));
        final ultimoValorRectFim = tester.getRect(ultimoValorFinder);
        expect(
          ultimoValorRectFim.bottom,
          lessThanOrEqualTo(scrollRect.bottom + 1),
        );
        expect(ultimoValorRectFim.overlaps(scrollRect), isTrue);

        await tester.ensureVisible(ultimoCampoFinder);
        await tester.pumpAndSettle();
        expect(
          tester.getRect(ultimoCampoFinder).overlaps(scrollRect),
          isTrue,
        );

        // Ações lado a lado no desktop
        final fecharFinder = inDialog(find.text('Fechar'));
        final usarFinder = inDialog(find.text('Usar na Confirmação'));
        expect(fecharFinder, findsOneWidget);
        expect(usarFinder, findsOneWidget);
        final fecharRect = tester.getRect(fecharFinder);
        final usarRect = tester.getRect(usarFinder);
        expect(fecharRect.right, lessThanOrEqualTo(usarRect.left));

        // Fluxo real: "Usar na Confirmação" fecha detalhe, abre ConfirmacaoFormDialog e ao fechar executa refresh()
        await tester.tap(usarFinder);
        await tester.pumpAndSettle();
        expect(dialogFinder, findsNothing);

        final confirmacaoFinder = find.byType(ConfirmacaoFormDialog);
        expect(confirmacaoFinder, findsOneWidget);
        final confirmacaoDialog =
            tester.widget<ConfirmacaoFormDialog>(confirmacaoFinder);
        expect(confirmacaoDialog.initialOrdem, equals(fixture.ordem));

        Navigator.of(tester.element(confirmacaoFinder)).pop();
        await tester.pumpAndSettle();
        expect(confirmacaoFinder, findsNothing);
        expect(refreshCount, equals(1));
        expect(fakeService.getAllHorasCalls, equals(2));
        expect(fakeService.contarHorasCalls, equals(2));
        expect(tester.takeException(), isNull);
      },
    );

    for (final width in const [360.0, 390.0]) {
      testWidgets(
        'celular ${width.toInt()}px com texto 1,6x preserva valores longos, ações empilhadas e acesso via rolagem até o final sem overflow',
        (tester) async {
          final fixture = _buildFixtureLonga();
          int fecharCalls = 0;
          int usarCalls = 0;

          await _pumpDetalheClaroDireto(
            tester,
            viewportSize: Size(width, 800),
            hora: fixture,
            textScale: 1.6,
            onFechar: () => fecharCalls++,
            onUsarNaConfirmacao: () => usarCalls++,
          );

          expect(tester.takeException(), isNull);
          final dialogFinder =
              find.byKey(const ValueKey('horas_sap_detalhe_claro_dialog'));
          expect(dialogFinder, findsOneWidget);
          Finder inDialog(Finder matching) =>
              find.descendant(of: dialogFinder, matching: matching);

          final dialogRect = tester.getRect(dialogFinder);
          expect(dialogRect.left, greaterThanOrEqualTo(0));
          expect(dialogRect.right, lessThanOrEqualTo(width));
          expect(dialogRect.top, greaterThanOrEqualTo(0));
          expect(dialogRect.bottom, lessThanOrEqualTo(800));

          expect(
            inDialog(find.text('Detalhes da Hora: ${fixture.ordem}')),
            findsOneWidget,
          );
          expect(inDialog(find.text(fixture.statusSistema!)), findsOneWidget);
          expect(
            inDialog(find.text(fixture.textoConfirmacao!)),
            findsOneWidget,
          );
          expect(inDialog(find.text(fixture.finalizado!)), findsOneWidget);

          // Ações empilhadas verticalmente sem colisão ou corte no rodapé
          final usarFinder = inDialog(find.text('Usar na Confirmação'));
          final fecharFinder = inDialog(find.text('Fechar'));
          expect(usarFinder, findsOneWidget);
          expect(fecharFinder, findsOneWidget);
          final usarRect = tester.getRect(usarFinder);
          final fecharRect = tester.getRect(fecharFinder);
          expect(usarRect.bottom, lessThanOrEqualTo(fecharRect.top));
          expect(usarRect.right, lessThanOrEqualTo(dialogRect.right));
          expect(fecharRect.right, lessThanOrEqualTo(dialogRect.right));
          expect(fecharRect.bottom, lessThanOrEqualTo(dialogRect.bottom));

          // Rolagem real por gesto e chegada ao limite inferior (maxScrollExtent)
          final scrollableFinder = find.descendant(
            of: find.byKey(const ValueKey('horas_sap_detalhe_claro_scroll')),
            matching: find.byType(Scrollable),
          );
          expect(scrollableFinder, findsOneWidget);

          final scrollableState =
              tester.state<ScrollableState>(scrollableFinder);
          expect(scrollableState.position.maxScrollExtent, greaterThan(0));

          await tester.drag(scrollableFinder, const Offset(0, -320));
          await tester.pumpAndSettle();
          expect(scrollableState.position.pixels, greaterThan(0));

          scrollableState.position
              .jumpTo(scrollableState.position.maxScrollExtent);
          await tester.pumpAndSettle();
          expect(
            scrollableState.position.pixels,
            closeTo(scrollableState.position.maxScrollExtent, 1.0),
          );

          final scrollRect = tester.getRect(scrollableFinder);
          final ultimoCampoFinder =
              inDialog(find.text('Centro Trabalho Real:'));
          final ultimoValorFinder =
              inDialog(find.text(fixture.centroTrabalhoReal!));

          // Parte inferior do último conteúdo alcançada e com interseção real no viewport
          final ultimoValorRectFim = tester.getRect(ultimoValorFinder);
          expect(
            ultimoValorRectFim.bottom,
            lessThanOrEqualTo(scrollRect.bottom + 1),
          );
          expect(ultimoValorRectFim.overlaps(scrollRect), isTrue);

          // Acesso à etiqueta do último campo via rolagem com interseção real no viewport
          await tester.ensureVisible(ultimoCampoFinder);
          await tester.pumpAndSettle();
          final ultimoCampoRect = tester.getRect(ultimoCampoFinder);
          expect(ultimoCampoRect.overlaps(scrollRect), isTrue);
          expect(ultimoCampoRect.top, lessThan(scrollRect.bottom));
          expect(ultimoCampoRect.bottom, greaterThan(scrollRect.top));

          final ultimoValorRectAposEtiqueta = tester.getRect(ultimoValorFinder);
          expect(
            ultimoValorRectAposEtiqueta.top,
            greaterThanOrEqualTo(ultimoCampoRect.bottom - 1),
          );

          // Callbacks preservados
          await tester.tap(fecharFinder);
          await tester.pumpAndSettle();
          expect(fecharCalls, equals(1));

          await tester.tap(usarFinder);
          await tester.pumpAndSettle();
          expect(usarCalls, equals(1));
          expect(tester.takeException(), isNull);
        },
      );
    }

    testWidgets(
      'preserva omissão de campos vazios/hífen, fallback N/A, fechamento pelo X e fluxo real com ordem vazia',
      (tester) async {
        final fixtureMinima = _buildFixtureMinimaSemOrdem();
        final fakeService = _FakeHoraSAPService([fixtureMinima]);
        int refreshCount = 0;

        await _pumpHorasView(
          tester,
          viewportSize: const Size(1440, 900),
          theme: TaskFlowTheme.light(),
          service: fakeService,
          onRefresh: () => refreshCount++,
        );

        await tester.tap(find.byTooltip('Visualizar'));
        await tester.pumpAndSettle();

        final dialogFinder =
            find.byKey(const ValueKey('horas_sap_detalhe_claro_dialog'));
        expect(dialogFinder, findsOneWidget);
        Finder inDialog(Finder matching) =>
            find.descendant(of: dialogFinder, matching: matching);

        expect(inDialog(find.text('Detalhes da Hora: N/A')), findsOneWidget);
        expect(inDialog(find.text('Operação:')), findsOneWidget);
        expect(inDialog(find.text('Trabalho Real:')), findsOneWidget);
        expect(inDialog(find.text('Status Sistema:')), findsOneWidget);
        // Campos vazios, nulos ou '-' continuam ocultos
        expect(inDialog(find.text('Texto Confirmação:')), findsNothing);
        expect(inDialog(find.text('Centro Trabalho Real:')), findsNothing);
        expect(inDialog(find.text('Data Lançamento:')), findsNothing);

        // Fecha pelo botão X
        await tester.tap(inDialog(find.byIcon(Icons.close)));
        await tester.pumpAndSettle();
        expect(dialogFinder, findsNothing);

        // Reabre e aciona Usar na Confirmação com ordem nula -> ''
        await tester.tap(find.byTooltip('Visualizar'));
        await tester.pumpAndSettle();
        await tester.tap(inDialog(find.text('Usar na Confirmação')));
        await tester.pumpAndSettle();

        final confirmacaoFinder = find.byType(ConfirmacaoFormDialog);
        expect(confirmacaoFinder, findsOneWidget);
        final confirmacaoDialog =
            tester.widget<ConfirmacaoFormDialog>(confirmacaoFinder);
        expect(confirmacaoDialog.initialOrdem, equals(''));

        Navigator.of(tester.element(confirmacaoFinder)).pop();
        await tester.pumpAndSettle();
        expect(refreshCount, equals(1));
        expect(fakeService.getAllHorasCalls, equals(2));
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'preserva visual legado intacto no Tema Escuro e no Tema AXIA',
      (tester) async {
        final fixture = _buildFixtureLonga();

        for (final theme in [TaskFlowTheme.dark(), TaskFlowTheme.axia()]) {
          final fakeService = _FakeHoraSAPService([fixture]);
          int refreshCount = 0;

          await _pumpHorasView(
            tester,
            viewportSize: const Size(1440, 900),
            theme: theme,
            service: fakeService,
            onRefresh: () => refreshCount++,
          );

          await tester.tap(find.byTooltip('Visualizar'));
          await tester.pumpAndSettle();

          // Não aplica o layout exclusivo do Tema Claro
          expect(
            find.byKey(const ValueKey('horas_sap_detalhe_claro_dialog')),
            findsNothing,
          );
          final legacyDialogFinder = find.byType(Dialog);
          expect(legacyDialogFinder, findsOneWidget);
          Finder inLegacyDialog(Finder matching) =>
              find.descendant(of: legacyDialogFinder, matching: matching);
          expect(inLegacyDialog(find.text('Cronologia')), findsNothing);

          // Mantém diálogo legado funcional com rótulos e ações
          expect(
            inLegacyDialog(find.text('Detalhes da Hora: ${fixture.ordem}')),
            findsOneWidget,
          );
          expect(inLegacyDialog(find.text('Status Sistema:')), findsOneWidget);
          expect(
            inLegacyDialog(find.text('Centro Trabalho Real:')),
            findsOneWidget,
          );
          expect(inLegacyDialog(find.text('Fechar')), findsOneWidget);
          expect(
            inLegacyDialog(find.text('Usar na Confirmação')),
            findsOneWidget,
          );

          await tester.tap(inLegacyDialog(find.text('Usar na Confirmação')));
          await tester.pumpAndSettle();

          final confirmacaoFinder = find.byType(ConfirmacaoFormDialog);
          expect(confirmacaoFinder, findsOneWidget);
          final confirmacaoDialog =
              tester.widget<ConfirmacaoFormDialog>(confirmacaoFinder);
          expect(confirmacaoDialog.initialOrdem, equals(fixture.ordem));

          Navigator.of(tester.element(confirmacaoFinder)).pop();
          await tester.pumpAndSettle();
          expect(refreshCount, equals(1));
          expect(fakeService.getAllHorasCalls, equals(2));
          expect(tester.takeException(), isNull);
        }
      },
    );
  });
}
