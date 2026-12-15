import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:task2026/design_system/taskflow_design_system.dart';
import 'package:task2026/models/confirmacao.dart';
import 'package:task2026/models/confirmacao_sap.dart';
import 'package:task2026/services/confirmacao_sap_service.dart';
import 'package:task2026/services/confirmacao_service.dart';
import 'package:task2026/widgets/confirmacao_form_dialog.dart';
import 'package:task2026/widgets/confirmacao_ordens_view.dart';

import '../helpers/real_font_loader.dart';

const _ordemDuplicada = '4000000101';
const _ordemAlternativa = '4000000202';
const _ordemSemOperacao = '4000000303';
const _ordemVazia = '4000000404';

ConfirmacaoSap _sapPrimeiraConfirmacao() => ConfirmacaoSap(
  confirmacao: 'CONF-$_ordemDuplicada',
  tipo: 'PM01',
  ordem: _ordemDuplicada,
  operacao: '0010',
  subOperacao: '0020',
  textoBreve: 'Manutenção preventiva sintética',
  textoBreveOperacao: 'Inspeção de proteção primária',
  centroTrabalho: 'CT-NORTE-01',
  centroCusto: 'CC-1001',
  criadoPor: 'Operador Sintético Um',
  statusUsuario: 'PREP',
  statusSistema: 'CONF',
  trabalhoReal: 7.5,
  dataConfirmacao: DateTime(2026, 12, 11),
  restricaoInicio: DateTime(2026, 12, 11),
  resHorIn: '07:30:00',
  fimRestricao: DateTime(2026, 12, 11),
  resHoraF: '15:00:00',
);

ConfirmacaoSap _sapSegundaConfirmacao() => ConfirmacaoSap(
  confirmacao: 'CONF-$_ordemDuplicada-2',
  tipo: 'PM01',
  ordem: _ordemDuplicada,
  operacao: '0010',
  subOperacao: '0020',
  textoBreve: 'Manutenção preventiva sintética',
  textoBreveOperacao: 'Ajuste complementar da proteção',
  centroTrabalho: 'CT-SUL-02',
  centroCusto: 'CC-2002',
  criadoPor: 'Operador Sintético Dois',
  statusUsuario: 'PREP',
  statusSistema: 'CONF',
  trabalhoReal: 4.25,
  dataConfirmacao: DateTime(2026, 12, 12),
  restricaoInicio: DateTime(2026, 12, 12),
  resHorIn: '13:15:00',
  fimRestricao: DateTime(2026, 12, 12),
  resHoraF: '17:30:00',
);

ConfirmacaoSap _sapMesmaOperacaoSubDiferente() => ConfirmacaoSap(
  confirmacao: 'CONF-$_ordemDuplicada-3',
  tipo: 'PM01',
  ordem: _ordemDuplicada,
  operacao: '0010',
  subOperacao: '0030',
  textoBreve: 'Manutenção preventiva sintética',
  textoBreveOperacao: 'Ensaio dielétrico em suboperação distinta',
  centroTrabalho: 'CT-LESTE-03',
  centroCusto: 'CC-3003',
  criadoPor: 'Operador Sintético Três',
  statusUsuario: 'PREP',
  statusSistema: 'CONF',
  trabalhoReal: 3.0,
  dataConfirmacao: DateTime(2026, 12, 13),
  restricaoInicio: DateTime(2026, 12, 13),
  resHorIn: '08:00:00',
  fimRestricao: DateTime(2026, 12, 13),
  resHoraF: '11:00:00',
);

ConfirmacaoSap _sapOrdemAlternativa() => ConfirmacaoSap(
  confirmacao: 'CONF-$_ordemAlternativa',
  tipo: 'PM02',
  ordem: _ordemAlternativa,
  operacao: '0020',
  subOperacao: '0010',
  textoBreve: 'Revisão de comando sintética',
  textoBreveOperacao: 'Verificação de painel secundário',
  centroTrabalho: 'CT-OESTE-04',
  centroCusto: 'CC-4004',
  criadoPor: 'Operador Sintético Quatro',
  statusUsuario: 'PREP',
  statusSistema: 'CONF',
  trabalhoReal: 6.0,
  dataConfirmacao: DateTime(2026, 12, 14),
  restricaoInicio: DateTime(2026, 12, 14),
  resHorIn: '09:00:00',
  fimRestricao: DateTime(2026, 12, 14),
  resHoraF: '15:00:00',
);

ConfirmacaoSap _sapSemOperacao({String sufixo = ''}) => ConfirmacaoSap(
  confirmacao: 'CONF-$_ordemSemOperacao$sufixo',
  tipo: 'PM03',
  ordem: _ordemSemOperacao,
  operacao: null,
  subOperacao: null,
  textoBreve: 'Registro SAP sem código de operação',
  textoBreveOperacao: null,
  centroTrabalho: 'CT-SEM-OP',
  centroCusto: 'CC-9000',
  criadoPor: 'Operador Sem Operação',
  statusUsuario: 'PREP',
  statusSistema: 'CONF',
  trabalhoReal: 2.5,
  dataConfirmacao: DateTime(2026, 12, 15),
  restricaoInicio: DateTime(2026, 12, 15),
  resHorIn: '10:00:00',
  fimRestricao: DateTime(2026, 12, 15),
  resHoraF: '12:30:00',
);

class _FakeConfirmacaoSapService implements ConfirmacaoSapService {
  final List<ConfirmacaoSap> items;
  final Map<String, Completer<List<ConfirmacaoSap>>> pendingByOrdem;
  final List<({String? search, Map<String, dynamic>? filters})> calls = [];

  _FakeConfirmacaoSapService(
    this.items, {
    Map<String, Completer<List<ConfirmacaoSap>>>? pendingByOrdem,
  }) : pendingByOrdem = pendingByOrdem ?? {};

  List<ConfirmacaoSap> _filter(String? search, Map<String, dynamic>? filters) {
    final ordemFilter = filters?['ordem'];
    return items.where((item) {
      final matchesSearch =
          search == null ||
          search.isEmpty ||
          (item.ordem ?? '').contains(search) ||
          item.confirmacao.contains(search);
      final matchesOrdem =
          ordemFilter == null ||
          (ordemFilter is String &&
              (ordemFilter.isEmpty || item.ordem == ordemFilter)) ||
          (ordemFilter is Iterable &&
              (ordemFilter.isEmpty || ordemFilter.contains(item.ordem)));
      return matchesSearch && matchesOrdem;
    }).toList();
  }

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
    calls.add((search: search, filters: filters));
    final ordemFilter = filters?['ordem'];
    if (ordemFilter is String && pendingByOrdem.containsKey(ordemFilter)) {
      return pendingByOrdem[ordemFilter]!.future;
    }
    return _filter(search, filters).skip(page * pageSize).take(pageSize).toList();
  }

  @override
  Future<int> count({
    String? search,
    Map<String, dynamic>? filters,
  }) async => _filter(search, filters).length;

  @override
  Future<List<String>> getDistinctValues(String column) async => switch (column) {
    'tipo' => items.map((e) => e.tipo).whereType<String>().toSet().toList()..sort(),
    'ordem' => items.map((e) => e.ordem).whereType<String>().toSet().toList()..sort(),
    'operacao' => items.map((e) => e.operacao).whereType<String>().toSet().toList()..sort(),
    'status_usuario' =>
      items.map((e) => e.statusUsuario).whereType<String>().toSet().toList()..sort(),
    'centro_trabalho' =>
      items.map((e) => e.centroTrabalho).whereType<String>().toSet().toList()..sort(),
    _ => const [],
  };
}

class _FakeConfirmacaoService implements ConfirmacaoService {
  final List<Map<String, dynamic>> createdPayloads = [];
  final List<({String id, Map<String, dynamic> payload})> updatedPayloads = [];

  @override
  Future<Map<String, dynamic>> listWithCount({
    String? search,
    Map<String, dynamic>? filters,
    int page = 0,
    int pageSize = 50,
  }) async => {'items': <Confirmacao>[], 'total': 0};

  @override
  dynamic noSuchMethod(Invocation invocation) {
    if (invocation.memberName == #create) {
      final payload = Map<String, dynamic>.from(
        invocation.positionalArguments.first as Map,
      );
      createdPayloads.add(payload);
      return Future<Confirmacao>.value(
        Confirmacao.fromMap({'id': 'fake-created-${createdPayloads.length}', ...payload}),
      );
    }
    if (invocation.memberName == #update) {
      final id = invocation.positionalArguments[0] as String;
      final payload = Map<String, dynamic>.from(
        invocation.positionalArguments[1] as Map,
      );
      updatedPayloads.add((id: id, payload: payload));
      return Future<Confirmacao>.value(
        Confirmacao.fromMap({'id': id, ...payload}),
      );
    }
    return super.noSuchMethod(invocation);
  }
}

Future<void> _mountClaroApp(
  WidgetTester tester, {
  required Widget home,
  required Size viewport,
  required double textScale,
}) async {
  tester.view.physicalSize = viewport;
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);

  final temaClaro = TaskFlowTheme.light();
  await tester.pumpWidget(
    MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: temaClaro.copyWith(
        textTheme: temaClaro.textTheme.apply(fontFamily: 'Roboto'),
      ),
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(context).copyWith(
          textScaler: TextScaler.linear(textScale),
        ),
        child: child!,
      ),
      home: home,
    ),
  );
  await tester.pumpAndSettle();
}

Future<void> _openDialogInClaroHost(
  WidgetTester tester, {
  required Widget dialog,
  required Size viewport,
  required double textScale,
}) async {
  late BuildContext hostContext;
  await _mountClaroApp(
    tester,
    viewport: viewport,
    textScale: textScale,
    home: Scaffold(
      body: Builder(
        builder: (context) {
          hostContext = context;
          return const SizedBox.expand();
        },
      ),
    ),
  );
  showDialog<bool>(
    context: hostContext,
    builder: (_) => dialog,
  );
  await tester.pump();
}

Future<void> _observeNoOverflowOrAssertion(
  Future<void> Function() body,
) async {
  final overflows = <String>[];
  final previousOnError = FlutterError.onError;
  FlutterError.onError = (details) {
    final firstLine = details.exceptionAsString().split('\n').first;
    if (firstLine.contains('RenderFlex overflowed')) {
      overflows.add(firstLine);
      return;
    }
    previousOnError?.call(details);
  };
  try {
    await body();
  } finally {
    FlutterError.onError = previousOnError;
  }
  expect(overflows, isEmpty, reason: overflows.join('\n'));
}

Finder _dialogFinder() => find.byType(ConfirmacaoFormDialog);

Finder _textFieldByLabel(String label) => find.descendant(
  of: _dialogFinder(),
  matching: find.ancestor(
    of: find.text(label),
    matching: find.byType(TextFormField),
  ),
);

String _readFieldText(WidgetTester tester, String label) {
  final field = _textFieldByLabel(label);
  expect(field, findsOneWidget);
  final editable = find.descendant(
    of: field,
    matching: find.byType(EditableText),
  );
  return tester.widget<EditableText>(editable).controller.text;
}

DropdownButton<String> _operacaoDropdownButton(WidgetTester tester) {
  final field = find.byKey(const ValueKey('confirmacao_form_operacao_dropdown'));
  expect(field, findsOneWidget);
  final button = find.descendant(
    of: field,
    matching: find.byType(DropdownButton<String>),
  );
  expect(button, findsOneWidget);
  return tester.widget<DropdownButton<String>>(button);
}

Future<void> _selectDropdownByLabel(
  WidgetTester tester, {
  required String label,
  required String optionText,
}) async {
  final field = find.descendant(
    of: _dialogFinder(),
    matching: find.ancestor(
      of: find.text(label),
      matching: find.byType(DropdownButtonFormField<String>),
    ),
  );
  expect(field, findsOneWidget);
  await tester.ensureVisible(field);
  await tester.pumpAndSettle();
  await tester.tap(field);
  await tester.pumpAndSettle();
  final option = find.text(optionText).hitTestable().last;
  expect(option, findsOneWidget);
  await tester.tap(option);
  await tester.pumpAndSettle();
}

Future<void> _preencherCamposObrigatoriosComplementares(
  WidgetTester tester, {
  String matricula = '123456',
  String? trabalhoReal,
}) async {
  final matriculaField = _textFieldByLabel('Nº Pessoal (Matrícula) *');
  await tester.ensureVisible(matriculaField);
  await tester.pumpAndSettle();
  await tester.enterText(matriculaField, matricula);
  await tester.pumpAndSettle();

  if (trabalhoReal != null) {
    final trabField = _textFieldByLabel('Trabalho Real *');
    await tester.ensureVisible(trabField);
    await tester.pumpAndSettle();
    await tester.enterText(trabField, trabalhoReal);
    await tester.pumpAndSettle();
  }

  await _selectDropdownByLabel(
    tester,
    label: 'Confirmação Final (S/N)',
    optionText: 'SIM',
  );
  await _selectDropdownByLabel(
    tester,
    label: 'S Trab Restante',
    optionText: 'NAO',
  );
}

void _expectFooterReachable(WidgetTester tester, Size viewport) {
  final footer = find.byKey(const ValueKey('confirmacao_form_action_footer'));
  expect(footer, findsOneWidget);
  final rect = tester.getRect(footer);
  expect(rect.left, greaterThanOrEqualTo(0));
  expect(rect.right, lessThanOrEqualTo(viewport.width + 0.5));
  expect(rect.bottom, lessThanOrEqualTo(viewport.height + 0.5));
  expect(
    find.descendant(of: footer, matching: find.text('Salvar')).hitTestable(),
    findsOneWidget,
  );
  expect(
    find.descendant(of: footer, matching: find.text('Cancelar')).hitTestable(),
    findsOneWidget,
  );
}

void main() {
  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    await loadRealTestFonts();
  });

  group('ConfirmacaoFormDialog — operações repetidas e preservação de referência SAP', () {
    for (final (viewport, scale, label) in [
      (const Size(320, 640), 2.0, '320/200%'),
      (const Size(390, 844), 1.6, '390/160%'),
    ]) {
      testWidgets(
        'seleciona cada confirmação duplicada na tabela SAP, preserva centro/data/horas, verifica rodapé, cancelamento e payload em $label',
        (tester) async {
          await _observeNoOverflowOrAssertion(() async {
            final conf1 = _sapPrimeiraConfirmacao();
            final conf2 = _sapSegundaConfirmacao();
            final sapService = _FakeConfirmacaoSapService([conf1, conf2]);
            final confirmacaoService = _FakeConfirmacaoService();

            await _mountClaroApp(
              tester,
              viewport: viewport,
              textScale: scale,
              home: ConfirmacaoOrdensView(
                service: confirmacaoService,
                sapService: sapService,
              ),
            );

            await tester.tap(find.text('SAP (Tabela)').hitTestable());
            await tester.pumpAndSettle();

            // 1) Seleciona a primeira confirmação (CONF-4000000101), verifica rodapé e cancela sem gravar
            final row1 = find.text(conf1.confirmacao);
            await tester.ensureVisible(row1);
            await tester.pumpAndSettle();
            await tester.tap(row1.hitTestable());
            await tester.pumpAndSettle();
            await tester.tap(
              find.byKey(const ValueKey('confirmacao_ordens_nova_button')).hitTestable(),
            );
            await tester.pumpAndSettle();

            expect(tester.takeException(), isNull);
            expect(_dialogFinder(), findsOneWidget);
            _expectFooterReachable(tester, viewport);

            final dropdown1 = _operacaoDropdownButton(tester);
            expect(dropdown1.items, hasLength(1));
            expect(dropdown1.value, '0010|0020');
            expect(_readFieldText(tester, 'Ordem *'), _ordemDuplicada);
            expect(_readFieldText(tester, 'Centro de Trabalho'), 'CT-NORTE-01');
            expect(_readFieldText(tester, 'Centro'), 'CC-1001');
            expect(_readFieldText(tester, 'Trabalho Real *'), '7.50');
            expect(
              find.descendant(of: _dialogFinder(), matching: find.text('11/12/2026')),
              findsWidgets,
            );
            expect(
              find.descendant(of: _dialogFinder(), matching: find.text('07:30')),
              findsOneWidget,
            );
            expect(
              find.descendant(of: _dialogFinder(), matching: find.text('15:00')),
              findsOneWidget,
            );

            // Cancelamento fecha o formulário sem gravar
            await tester.tap(
              find
                  .descendant(
                    of: find.byKey(const ValueKey('confirmacao_form_action_footer')),
                    matching: find.text('Cancelar'),
                  )
                  .hitTestable(),
            );
            await tester.pumpAndSettle();
            expect(_dialogFinder(), findsNothing);
            expect(confirmacaoService.createdPayloads, isEmpty);

            // 2) Reabre com a primeira confirmação selecionada e salva para validar o payload
            await tester.tap(
              find.byKey(const ValueKey('confirmacao_ordens_nova_button')).hitTestable(),
            );
            await tester.pumpAndSettle();
            expect(tester.takeException(), isNull);
            await _preencherCamposObrigatoriosComplementares(
              tester,
              matricula: '10001',
            );
            await tester.tap(
              find
                  .descendant(
                    of: find.byKey(const ValueKey('confirmacao_form_action_footer')),
                    matching: find.text('Salvar'),
                  )
                  .hitTestable(),
            );
            await tester.pumpAndSettle();

            expect(_dialogFinder(), findsNothing);
            expect(confirmacaoService.createdPayloads, hasLength(1));
            final payload1 = confirmacaoService.createdPayloads.first;
            expect(payload1['ordem'], _ordemDuplicada);
            expect(payload1['operacao_2'], '0010');
            expect(payload1['sub_oper'], '0020');
            expect(payload1['centro_de_trab'], 'CT-NORTE-01');
            expect(payload1['centro'], 'CC-1001');
            expect(payload1['trab_real'], 7.5);
            expect(payload1['data_lancamento'], '2026-12-11');
            expect(payload1['dat_inicio_exec'], '2026-12-11');
            expect(payload1['hora_inicio'], '07:30:00');
            expect(payload1['dat_fim_exec'], '2026-12-11');
            expect(payload1['hora_fim'], '15:00:00');

            // Limpa SnackBar de sucesso antes de interagir novamente com a tabela SAP
            ScaffoldMessenger.of(
              tester.element(find.byType(ConfirmacaoOrdensView)),
            ).clearSnackBars();
            await tester.pumpAndSettle();

            // 3) Seleciona explicitamente a segunda confirmação (CONF-4000000101-2) com divergências em centro, data e horas
            final row2 = find.text(conf2.confirmacao);
            await tester.ensureVisible(row2);
            await tester.pumpAndSettle();
            await tester.tap(row2.hitTestable());
            await tester.pumpAndSettle();
            await tester.tap(
              find.byKey(const ValueKey('confirmacao_ordens_nova_button')).hitTestable(),
            );
            await tester.pumpAndSettle();

            expect(tester.takeException(), isNull);
            expect(_dialogFinder(), findsOneWidget);
            _expectFooterReachable(tester, viewport);

            final dropdown2 = _operacaoDropdownButton(tester);
            expect(dropdown2.items, hasLength(1));
            expect(dropdown2.value, '0010|0020');
            expect(_readFieldText(tester, 'Centro de Trabalho'), 'CT-SUL-02');
            expect(_readFieldText(tester, 'Centro'), 'CC-2002');
            expect(_readFieldText(tester, 'Trabalho Real *'), '4.25');
            expect(
              find.descendant(of: _dialogFinder(), matching: find.text('12/12/2026')),
              findsWidgets,
            );
            expect(
              find.descendant(of: _dialogFinder(), matching: find.text('13:15')),
              findsOneWidget,
            );
            expect(
              find.descendant(of: _dialogFinder(), matching: find.text('17:30')),
              findsOneWidget,
            );

            await _preencherCamposObrigatoriosComplementares(
              tester,
              matricula: '10002',
            );
            await tester.tap(
              find
                  .descendant(
                    of: find.byKey(const ValueKey('confirmacao_form_action_footer')),
                    matching: find.text('Salvar'),
                  )
                  .hitTestable(),
            );
            await tester.pumpAndSettle();

            expect(_dialogFinder(), findsNothing);
            expect(confirmacaoService.createdPayloads, hasLength(2));
            final payload2 = confirmacaoService.createdPayloads.last;
            expect(payload2['ordem'], _ordemDuplicada);
            expect(payload2['operacao_2'], '0010');
            expect(payload2['sub_oper'], '0020');
            expect(payload2['centro_de_trab'], 'CT-SUL-02');
            expect(payload2['centro'], 'CC-2002');
            expect(payload2['trab_real'], 4.25);
            expect(payload2['data_lancamento'], '2026-12-12');
            expect(payload2['dat_inicio_exec'], '2026-12-12');
            expect(payload2['hora_inicio'], '13:15:00');
            expect(payload2['dat_fim_exec'], '2026-12-12');
            expect(payload2['hora_fim'], '17:30:00');
          });
        },
      );
    }

    testWidgets(
      'mantém associação determinística independentemente da ordem retornada pelo serviço SAP',
      (tester) async {
        final conf1 = _sapPrimeiraConfirmacao();
        final conf2 = _sapSegundaConfirmacao();
        final sapServiceInvertido = _FakeConfirmacaoSapService([conf2, conf1]);
        final confirmacaoService = _FakeConfirmacaoService();

        await _openDialogInClaroHost(
          tester,
          viewport: const Size(390, 844),
          textScale: 1.6,
          dialog: ConfirmacaoFormDialog(
            initialOrdem: _ordemDuplicada,
            service: confirmacaoService,
            sapService: sapServiceInvertido,
          ),
        );
        await tester.pumpAndSettle();

        expect(tester.takeException(), isNull);
        final dropdown = _operacaoDropdownButton(tester);
        expect(dropdown.items, hasLength(1));
        expect(dropdown.value, '0010|0020');
        // Ordem determinística por código de confirmação escolhe CONF-4000000101 antes de CONF-4000000101-2
        expect(_readFieldText(tester, 'Centro de Trabalho'), 'CT-NORTE-01');
        expect(_readFieldText(tester, 'Trabalho Real *'), '7.50');
      },
    );

    testWidgets(
      'mantém opções distintas para mesma operação com suboperação diferente e preserva payload',
      (tester) async {
        final conf1 = _sapPrimeiraConfirmacao();
        final conf2 = _sapSegundaConfirmacao();
        final confSubDiferente = _sapMesmaOperacaoSubDiferente();
        final sapService = _FakeConfirmacaoSapService([
          conf1,
          conf2,
          confSubDiferente,
        ]);
        final confirmacaoService = _FakeConfirmacaoService();

        await _openDialogInClaroHost(
          tester,
          viewport: const Size(390, 844),
          textScale: 1.6,
          dialog: ConfirmacaoFormDialog(
            sapData: conf1,
            service: confirmacaoService,
            sapService: sapService,
          ),
        );
        await tester.pumpAndSettle();

        expect(tester.takeException(), isNull);
        final dropdownAntes = _operacaoDropdownButton(tester);
        expect(dropdownAntes.items, hasLength(2));
        expect(
          dropdownAntes.items!.map((e) => e.value).toList(),
          ['0010|0020', '0010|0030'],
        );
        expect(dropdownAntes.value, '0010|0020');

        // Troca para 0010/0030 no dropdown
        final dropdownFinder = find.byKey(
          const ValueKey('confirmacao_form_operacao_dropdown'),
        );
        await tester.ensureVisible(dropdownFinder);
        await tester.pumpAndSettle();
        await tester.tap(dropdownFinder);
        await tester.pumpAndSettle();
        final opcaoSub0030 = find
            .textContaining('0010/0030')
            .hitTestable()
            .last;
        expect(opcaoSub0030, findsOneWidget);
        await tester.tap(opcaoSub0030);
        await tester.pumpAndSettle();

        final dropdownDepois = _operacaoDropdownButton(tester);
        expect(dropdownDepois.value, '0010|0030');
        expect(_readFieldText(tester, 'Centro de Trabalho'), 'CT-LESTE-03');
        expect(_readFieldText(tester, 'Centro'), 'CC-3003');
        expect(_readFieldText(tester, 'Trabalho Real *'), '3.00');

        await _preencherCamposObrigatoriosComplementares(
          tester,
          matricula: '20003',
        );
        await tester.tap(
          find
              .descendant(
                of: find.byKey(const ValueKey('confirmacao_form_action_footer')),
                matching: find.text('Salvar'),
              )
              .hitTestable(),
        );
        await tester.pumpAndSettle();

        expect(confirmacaoService.createdPayloads, hasLength(1));
        final payload = confirmacaoService.createdPayloads.single;
        expect(payload['ordem'], _ordemDuplicada);
        expect(payload['operacao_2'], '0010');
        expect(payload['sub_oper'], '0030');
        expect(payload['centro_de_trab'], 'CT-LESTE-03');
        expect(payload['centro'], 'CC-3003');
        expect(payload['trab_real'], 3.0);
        expect(payload['data_lancamento'], '2026-12-13');
      },
    );

    testWidgets(
      'preserva dados salvos ao editar registro antigo cuja operação tem confirmações duplicadas no SAP',
      (tester) async {
        final sapService = _FakeConfirmacaoSapService([
          _sapPrimeiraConfirmacao(),
          _sapSegundaConfirmacao(),
        ]);
        final confirmacaoService = _FakeConfirmacaoService();
        final registroAntigo = Confirmacao(
          id: 'conf-edit-001',
          ordem: _ordemDuplicada,
          operacao2: '0010',
          subOper: '0020',
          centroDeTrabalho: 'CT-EDITADO-ANTIGO',
          centro: 'CC-EDITADO-99',
          nomes: 'Técnico Histórico',
          nPessoal: '77701',
          trabReal: 5.75,
          unid: 'H',
          datInicioExec: DateTime(2026, 10, 5),
          horaInicio: '08:15:00',
          datFimExec: DateTime(2026, 10, 5),
          horaFim: '14:00:00',
          dataLancamento: DateTime(2026, 10, 5),
          textoConfirmacao: 'Registro antigo em edição',
          confirmacaoFinal: 'NAO',
          sTrabRestante: 'SIM',
          tipoAtividade: 'HHE050',
        );

        await _openDialogInClaroHost(
          tester,
          viewport: const Size(390, 844),
          textScale: 1.6,
          dialog: ConfirmacaoFormDialog(
            confirmacao: registroAntigo,
            service: confirmacaoService,
            sapService: sapService,
          ),
        );
        await tester.pumpAndSettle();

        expect(tester.takeException(), isNull);
        final dropdown = _operacaoDropdownButton(tester);
        expect(dropdown.items, hasLength(1));
        expect(dropdown.value, '0010|0020');
        expect(_readFieldText(tester, 'Centro de Trabalho'), 'CT-EDITADO-ANTIGO');
        expect(_readFieldText(tester, 'Centro'), 'CC-EDITADO-99');
        expect(_readFieldText(tester, 'Trabalho Real *'), '5.75');
        expect(find.text('05/10/2026'), findsWidgets);

        await tester.tap(
          find
              .descendant(
                of: find.byKey(const ValueKey('confirmacao_form_action_footer')),
                matching: find.text('Salvar'),
              )
              .hitTestable(),
        );
        await tester.pumpAndSettle();

        expect(confirmacaoService.createdPayloads, isEmpty);
        expect(confirmacaoService.updatedPayloads, hasLength(1));
        final updated = confirmacaoService.updatedPayloads.single;
        expect(updated.id, 'conf-edit-001');
        expect(updated.payload['ordem'], _ordemDuplicada);
        expect(updated.payload['operacao_2'], '0010');
        expect(updated.payload['sub_oper'], '0020');
        expect(updated.payload['centro_de_trab'], 'CT-EDITADO-ANTIGO');
        expect(updated.payload['centro'], 'CC-EDITADO-99');
        expect(updated.payload['trab_real'], 5.75);
        expect(updated.payload['data_lancamento'], '2026-10-05');
        expect(updated.payload['hora_inicio'], '08:15:00');
        expect(updated.payload['hora_fim'], '14:00:00');
      },
    );

    testWidgets(
      'preserva operação histórica ao editar registro antigo fora da lista atual do SAP',
      (tester) async {
        final sapService = _FakeConfirmacaoSapService([
          _sapPrimeiraConfirmacao(),
          _sapSegundaConfirmacao(),
        ]);
        final confirmacaoService = _FakeConfirmacaoService();
        final registroOperacaoHistorica = Confirmacao(
          id: 'conf-edit-legacy-090',
          ordem: _ordemDuplicada,
          operacao2: '0090',
          subOper: '0015',
          centroDeTrabalho: 'CT-LEGADO',
          centro: 'CC-LEGADO',
          nomes: 'Técnico Legado',
          nPessoal: '88802',
          trabReal: 2.25,
          unid: 'H',
          dataLancamento: DateTime(2026, 9, 20),
          confirmacaoFinal: 'SIM',
          sTrabRestante: 'NAO',
          tipoAtividade: 'HCOOM',
        );

        await _openDialogInClaroHost(
          tester,
          viewport: const Size(390, 844),
          textScale: 1.6,
          dialog: ConfirmacaoFormDialog(
            confirmacao: registroOperacaoHistorica,
            service: confirmacaoService,
            sapService: sapService,
          ),
        );
        await tester.pumpAndSettle();

        expect(tester.takeException(), isNull);
        final dropdown = _operacaoDropdownButton(tester);
        expect(dropdown.value, '0090|0015');
        expect(
          dropdown.items!.map((e) => e.value).toSet(),
          {'0090|0015', '0010|0020'},
        );

        await tester.tap(
          find
              .descendant(
                of: find.byKey(const ValueKey('confirmacao_form_action_footer')),
                matching: find.text('Salvar'),
              )
              .hitTestable(),
        );
        await tester.pumpAndSettle();

        expect(confirmacaoService.updatedPayloads, hasLength(1));
        final updated = confirmacaoService.updatedPayloads.single;
        expect(updated.id, 'conf-edit-legacy-090');
        expect(updated.payload['operacao_2'], '0090');
        expect(updated.payload['sub_oper'], '0015');
        expect(updated.payload['centro_de_trab'], 'CT-LEGADO');
        expect(updated.payload['trab_real'], 2.25);
      },
    );

    testWidgets(
      'lida com ausência de operação quando SAP está vazio em 320/200% sem asserção',
      (tester) async {
        await _observeNoOverflowOrAssertion(() async {
          const viewport = Size(320, 640);
          final sapVazio = _FakeConfirmacaoSapService(const []);
          final confirmacaoServiceVazio = _FakeConfirmacaoService();

          await _openDialogInClaroHost(
            tester,
            viewport: viewport,
            textScale: 2.0,
            dialog: ConfirmacaoFormDialog(
              initialOrdem: _ordemVazia,
              service: confirmacaoServiceVazio,
              sapService: sapVazio,
            ),
          );
          await tester.pumpAndSettle();

          expect(tester.takeException(), isNull);
          _expectFooterReachable(tester, viewport);
          final dropdownVazio = _operacaoDropdownButton(tester);
          expect(dropdownVazio.items, isEmpty);
          expect(dropdownVazio.value, isNull);
          expect(dropdownVazio.onChanged, isNull);

          await _preencherCamposObrigatoriosComplementares(
            tester,
            matricula: '30001',
            trabalhoReal: '1.50',
          );
          _expectFooterReachable(tester, viewport);
          await tester.tap(
            find
                .descendant(
                  of: find.byKey(const ValueKey('confirmacao_form_action_footer')),
                  matching: find.text('Salvar'),
                )
                .hitTestable(),
          );
          await tester.pumpAndSettle();

          expect(_dialogFinder(), findsNothing);
          expect(confirmacaoServiceVazio.createdPayloads, hasLength(1));
          final payloadVazio = confirmacaoServiceVazio.createdPayloads.single;
          expect(payloadVazio['ordem'], _ordemVazia);
          expect(payloadVazio['operacao_2'], isNull);
          expect(payloadVazio['sub_oper'], isNull);
          expect(payloadVazio['n_pessoal'], '30001');
          expect(payloadVazio['trab_real'], 1.5);
          expect(payloadVazio['confirmacao_final'], 'SIM');
          expect(payloadVazio['s_trab_restante'], 'NAO');
        });
      },
    );

    testWidgets(
      'lida com referência SAP explícita sem código de operação em 390/160%, mantém Salvar acionável e valida payload completo',
      (tester) async {
        await _observeNoOverflowOrAssertion(() async {
          const viewport = Size(390, 844);
          final semOp1 = _sapSemOperacao();
          final semOp2 = _sapSemOperacao(sufixo: '-2');
          final sapSemOp = _FakeConfirmacaoSapService([semOp1, semOp2]);
          final confirmacaoServiceSemOp = _FakeConfirmacaoService();

          await _openDialogInClaroHost(
            tester,
            viewport: viewport,
            textScale: 1.6,
            dialog: ConfirmacaoFormDialog(
              sapData: semOp2,
              service: confirmacaoServiceSemOp,
              sapService: sapSemOp,
            ),
          );
          await tester.pumpAndSettle();

          expect(tester.takeException(), isNull);
          _expectFooterReachable(tester, viewport);
          final dropdownSemOp = _operacaoDropdownButton(tester);
          expect(dropdownSemOp.items, isEmpty);
          expect(dropdownSemOp.value, isNull);
          expect(dropdownSemOp.onChanged, isNull);
          expect(_readFieldText(tester, 'Centro de Trabalho'), 'CT-SEM-OP');
          expect(_readFieldText(tester, 'Centro'), 'CC-9000');
          expect(_readFieldText(tester, 'Trabalho Real *'), '2.50');

          await _preencherCamposObrigatoriosComplementares(
            tester,
            matricula: '30002',
          );
          _expectFooterReachable(tester, viewport);
          await tester.tap(
            find
                .descendant(
                  of: find.byKey(const ValueKey('confirmacao_form_action_footer')),
                  matching: find.text('Salvar'),
                )
                .hitTestable(),
          );
          await tester.pumpAndSettle();

          expect(_dialogFinder(), findsNothing);
          expect(confirmacaoServiceSemOp.createdPayloads, hasLength(1));
          final payloadSemOp = confirmacaoServiceSemOp.createdPayloads.single;
          expect(payloadSemOp['ordem'], _ordemSemOperacao);
          expect(payloadSemOp['operacao_2'], isNull);
          expect(payloadSemOp['sub_oper'], isNull);
          expect(payloadSemOp['centro_de_trab'], 'CT-SEM-OP');
          expect(payloadSemOp['centro'], 'CC-9000');
          expect(payloadSemOp['nomes'], 'Operador Sem Operação');
          expect(payloadSemOp['n_pessoal'], '30002');
          expect(payloadSemOp['trab_real'], 2.5);
          expect(payloadSemOp['unid'], 'H');
          expect(payloadSemOp['dat_inicio_exec'], '2026-12-15');
          expect(payloadSemOp['hora_inicio'], '10:00:00');
          expect(payloadSemOp['dat_fim_exec'], '2026-12-15');
          expect(payloadSemOp['hora_fim'], '12:30:00');
          expect(payloadSemOp['data_lancamento'], '2026-12-15');
          expect(payloadSemOp['confirmacao_final'], 'SIM');
          expect(payloadSemOp['s_trab_restante'], 'NAO');
          expect(payloadSemOp['tipo_atividade'], 'HCOOM');
        });
      },
    );

    testWidgets(
      'mantém rodapé Claro acionável ao abrir novo formulário com SnackBar anterior ainda visível em 390/160%',
      (tester) async {
        await _observeNoOverflowOrAssertion(() async {
          const viewport = Size(390, 844);
          final semOp = _sapSemOperacao();
          final sapService = _FakeConfirmacaoSapService([semOp]);
          final confirmacaoService = _FakeConfirmacaoService();

          late BuildContext hostContext;
          await _mountClaroApp(
            tester,
            viewport: viewport,
            textScale: 1.6,
            home: Scaffold(
              body: Builder(
                builder: (context) {
                  hostContext = context;
                  return const SizedBox.expand();
                },
              ),
            ),
          );

          showDialog<bool>(
            context: hostContext,
            builder: (_) => ConfirmacaoFormDialog(
              sapData: semOp,
              service: confirmacaoService,
              sapService: sapService,
            ),
          );
          await tester.pumpAndSettle();

          await _preencherCamposObrigatoriosComplementares(
            tester,
            matricula: '30001',
          );
          await tester.tap(
            find
                .descendant(
                  of: find.byKey(const ValueKey('confirmacao_form_action_footer')),
                  matching: find.text('Salvar'),
                )
                .hitTestable(),
          );
          await tester.pumpAndSettle();

          expect(confirmacaoService.createdPayloads, hasLength(1));
          expect(
            find.text('Confirmação criada com sucesso'),
            findsOneWidget,
          );

          final registroExistente = Confirmacao(
            id: 'conf-sem-op-002',
            ordem: _ordemSemOperacao,
            operacao2: null,
            subOper: null,
            centroDeTrabalho: 'CT-SEM-OP',
            centro: 'CC-9000',
            nomes: 'Operador Sem Operação',
            nPessoal: '30002',
            trabReal: 2.5,
            unid: 'H',
            datInicioExec: DateTime(2026, 12, 15),
            horaInicio: '10:00:00',
            datFimExec: DateTime(2026, 12, 15),
            horaFim: '12:30:00',
            dataLancamento: DateTime(2026, 12, 15),
            confirmacaoFinal: 'SIM',
            sTrabRestante: 'NAO',
            tipoAtividade: 'HCOOM',
          );

          showDialog<bool>(
            context: hostContext,
            builder: (_) => ConfirmacaoFormDialog(
              confirmacao: registroExistente,
              service: confirmacaoService,
              sapService: sapService,
            ),
          );
          await tester.pumpAndSettle();

          expect(tester.takeException(), isNull);
          expect(
            find
                .descendant(
                  of: _dialogFinder(),
                  matching: find.text('Confirmação criada com sucesso'),
                )
                .hitTestable(),
            findsOneWidget,
          );
          _expectFooterReachable(tester, viewport);

          await tester.tap(
            find
                .descendant(
                  of: find.byKey(const ValueKey('confirmacao_form_action_footer')),
                  matching: find.text('Salvar'),
                )
                .hitTestable(),
          );
          await tester.pumpAndSettle();

          expect(_dialogFinder(), findsNothing);
          expect(confirmacaoService.updatedPayloads, hasLength(1));
          final updated = confirmacaoService.updatedPayloads.single;
          expect(updated.id, 'conf-sem-op-002');
          expect(updated.payload['ordem'], _ordemSemOperacao);
          expect(updated.payload['operacao_2'], isNull);
          expect(updated.payload['sub_oper'], isNull);
          expect(updated.payload['centro_de_trab'], 'CT-SEM-OP');
          expect(updated.payload['trab_real'], 2.5);
        });
      },
    );

    testWidgets(
      'ignora resposta SAP atrasada ao trocar de ordem com respostas fora de sequência',
      (tester) async {
        final respostaAtrasadaOrdemAntiga = Completer<List<ConfirmacaoSap>>();
        final sapService = _FakeConfirmacaoSapService(
          [_sapOrdemAlternativa()],
          pendingByOrdem: {
            _ordemDuplicada: respostaAtrasadaOrdemAntiga,
          },
        );
        final confirmacaoService = _FakeConfirmacaoService();

        await _openDialogInClaroHost(
          tester,
          viewport: const Size(390, 844),
          textScale: 1.6,
          dialog: ConfirmacaoFormDialog(
            initialOrdem: _ordemDuplicada,
            service: confirmacaoService,
            sapService: sapService,
          ),
        );
        // Frame inicial dispara busca da primeira ordem, que permanece pendente
        await tester.pump();
        expect(
          sapService.calls.any((c) => c.filters?['ordem'] == _ordemDuplicada),
          isTrue,
        );

        // Usuário troca para uma segunda ordem cuja resposta chega primeiro
        final ordemField = _textFieldByLabel('Ordem *');
        await tester.enterText(ordemField, _ordemAlternativa);
        await tester.pump(const Duration(milliseconds: 750));
        await tester.pumpAndSettle();

        final dropdownOrdemAtual = _operacaoDropdownButton(tester);
        expect(dropdownOrdemAtual.value, '0020|0010');
        expect(_readFieldText(tester, 'Centro de Trabalho'), 'CT-OESTE-04');
        expect(_readFieldText(tester, 'Trabalho Real *'), '6.00');

        // Agora chega fora de sequência a resposta da ordem anterior (com operação duplicada)
        respostaAtrasadaOrdemAntiga.complete([
          _sapPrimeiraConfirmacao(),
          _sapSegundaConfirmacao(),
        ]);
        await tester.pumpAndSettle();

        // A resposta atrasada não pode sobrescrever a ordem mais recente
        expect(tester.takeException(), isNull);
        final dropdownAposAtraso = _operacaoDropdownButton(tester);
        expect(dropdownAposAtraso.value, '0020|0010');
        expect(dropdownAposAtraso.items, hasLength(1));
        expect(_readFieldText(tester, 'Ordem *'), _ordemAlternativa);
        expect(_readFieldText(tester, 'Centro de Trabalho'), 'CT-OESTE-04');
        expect(_readFieldText(tester, 'Centro'), 'CC-4004');
        expect(_readFieldText(tester, 'Trabalho Real *'), '6.00');

        await _preencherCamposObrigatoriosComplementares(
          tester,
          matricula: '40004',
        );
        await tester.tap(
          find
              .descendant(
                of: find.byKey(const ValueKey('confirmacao_form_action_footer')),
                matching: find.text('Salvar'),
              )
              .hitTestable(),
        );
        await tester.pumpAndSettle();

        expect(confirmacaoService.createdPayloads, hasLength(1));
        final payload = confirmacaoService.createdPayloads.single;
        expect(payload['ordem'], _ordemAlternativa);
        expect(payload['operacao_2'], '0020');
        expect(payload['sub_oper'], '0010');
        expect(payload['centro_de_trab'], 'CT-OESTE-04');
        expect(payload['centro'], 'CC-4004');
        expect(payload['trab_real'], 6.0);
        expect(payload['data_lancamento'], '2026-12-14');
      },
    );
  });
}
