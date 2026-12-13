import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:task2026/design_system/foundations/tf_breakpoints.dart';
import 'package:task2026/models/nota_sap.dart';
import 'package:task2026/models/nota_sap_grupo.dart';
import 'package:task2026/models/nota_sap_similaridade.dart';
import 'package:task2026/services/nota_sap_grupo_service.dart';
import 'package:task2026/services/theme_service.dart';
import 'package:task2026/widgets/nota_workspace/nota_workspace_grupos_tab.dart';

const String _kNomeGrupo =
    'Intervenção Conjunta Barramento Principal 138kV Subestação Fictícia Norte';
const String _kTituloGrupoRenderizado =
    'GRUPO: INTERVENÇÃO CONJUNTA BARRAMENTO PRINCIPAL 138KV SUBESTAÇÃO FICTÍCIA NORTE';
const String _kDescricaoGrupo =
    'Planejamento unificado de manutenção preventiva e corretiva em equipamentos do vão fictício 12T2.';
const String _kMotivoGrupo =
    'Aproveitar a mesma janela de desligamento programado do setor 138kV sem impacto operacional.';
const String _kMotivoPrevisao =
    'Aguardando liberação de janela operativa conjunta entre equipes de manutenção e operação regional.';

const String _kDescricaoNotaProgramada =
    'Baixa pressão no compartimento SF6 do disjuntor principal com necessidade de inspeção completa de vedações';
const String _kEquipamentoNotaProgramada = 'DISJ-138KV-VAO12T2-FICTICIO-01';
const String _kLocalNotaProgramada =
    'BR-NE-SE-FICTICIA-NORTE-138KV-BARRAMENTO-PRINCIPAL-VAO-12T2';

const String _kDescricaoNotaNaoProgramada =
    'Vazamento contínuo de óleo isolante no transformador de corrente fase B com inspeção termográfica pendente';
const String _kEquipamentoNotaNaoProgramada = 'TC-138KV-FASEB-VAO12T2-FICTICIO-02';
const String _kLocalNotaNaoProgramada =
    'BR-NE-SE-FICTICIA-NORTE-138KV-SECCIONADORA-SAIDA-LINHA-02';

class _FakeNotaSapGrupoService extends Fake implements NotaSapGrupoService {
  _FakeNotaSapGrupoService({
    required this.grupoAtivo,
    required this.itens,
    this.historico = const [],
  });

  final NotaSapGrupo? grupoAtivo;
  final List<NotaSapGrupoItem> itens;
  final List<NotaSapGrupoPrevisaoHist> historico;

  int buscarGrupoCalls = 0;
  int buscarNotasCalls = 0;
  int buscarHistoricoCalls = 0;
  int writeCalls = 0;

  @override
  Future<NotaSapGrupo?> buscarGrupoAtivoDaNota(String notaSapId) async {
    buscarGrupoCalls++;
    return grupoAtivo;
  }

  @override
  Future<List<NotaSapGrupoItem>> buscarNotasDoGrupo(String grupoId) async {
    buscarNotasCalls++;
    return List<NotaSapGrupoItem>.from(itens);
  }

  @override
  Future<List<NotaSapGrupoPrevisaoHist>> buscarHistoricoPrevisao(
    String grupoId,
  ) async {
    buscarHistoricoCalls++;
    return List<NotaSapGrupoPrevisaoHist>.from(historico);
  }

  @override
  Future<NotaSapGrupo> criarGrupo({
    required String nome,
    String? descricao,
    String? motivo,
    String? localInstalacao,
    String? equipamento,
    String? centroTrabalhoResponsavel,
    int? mesProgramacaoPrevisto,
    int? anoProgramacaoPrevisto,
    String? motivoPrevisao,
    String? usuarioId,
    String? usuarioNome,
  }) async {
    writeCalls++;
    throw StateError('criarGrupo não deve ser chamado neste teste');
  }

  @override
  Future<NotaSapGrupo> editarGrupo(NotaSapGrupo grupo) async {
    writeCalls++;
    throw StateError('editarGrupo não deve ser chamado neste teste');
  }

  @override
  Future<void> encerrarGrupo(String grupoId) async {
    writeCalls++;
    throw StateError('encerrarGrupo não deve ser chamado neste teste');
  }

  @override
  Future<void> cancelarGrupo(String grupoId) async {
    writeCalls++;
    throw StateError('cancelarGrupo não deve ser chamado neste teste');
  }

  @override
  Future<NotaSapGrupoItem> adicionarNotaAoGrupo({
    required String grupoId,
    required String notaSapId,
    String? motivoVinculo,
    String? usuarioId,
    String? usuarioNome,
  }) async {
    writeCalls++;
    throw StateError('adicionarNotaAoGrupo não deve ser chamado neste teste');
  }

  @override
  Future<void> removerNotaDoGrupo({
    required String grupoId,
    required String notaSapId,
  }) async {
    writeCalls++;
    throw StateError('removerNotaDoGrupo não deve ser chamado neste teste');
  }

  @override
  Future<NotaSapGrupo> alterarPrevisao({
    required String grupoId,
    int? mes,
    int? ano,
    String? motivo,
    String? usuarioId,
    String? usuarioNome,
  }) async {
    writeCalls++;
    throw StateError('alterarPrevisao não deve ser chamado neste teste');
  }
}

NotaSAP _criarNotaAtualProgramada() {
  return NotaSAP(
    id: 'nota-ficticia-01',
    nota: '900120261',
    descricao: _kDescricaoNotaProgramada,
    equipamento: _kEquipamentoNotaProgramada,
    localInstalacao: _kLocalNotaProgramada,
    centroTrabalhoResponsavel: 'MEC-SUB',
    statusSistema: 'MSPN',
  );
}

NotaSAP _criarNotaVinculadaNaoProgramada() {
  return NotaSAP(
    id: 'nota-ficticia-02',
    nota: '900120262',
    descricao: _kDescricaoNotaNaoProgramada,
    equipamento: _kEquipamentoNotaNaoProgramada,
    localInstalacao: _kLocalNotaNaoProgramada,
    centroTrabalhoResponsavel: 'ELE-SUB',
    statusSistema: 'MSPR',
  );
}

NotaSapGrupo _criarGrupoAtivoFicticio() {
  return const NotaSapGrupo(
    id: 'grp-ficticio-00607',
    nome: _kNomeGrupo,
    descricao: _kDescricaoGrupo,
    motivo: _kMotivoGrupo,
    mesProgramacaoPrevisto: 1,
    anoProgramacaoPrevisto: 2025,
    motivoPrevisao: _kMotivoPrevisao,
    statusGrupo: StatusGrupo.ativo,
  );
}

_FakeNotaSapGrupoService _criarFakeService({
  required NotaSAP notaAtual,
  required NotaSAP notaNaoProgramada,
}) {
  return _FakeNotaSapGrupoService(
    grupoAtivo: _criarGrupoAtivoFicticio(),
    itens: [
      NotaSapGrupoItem(
        id: 'item-ficticio-01',
        grupoId: 'grp-ficticio-00607',
        notaSapId: notaAtual.id,
        nota: notaAtual,
        tarefasVinculadas: const [
          TarefaHistoricaResumo(
            id: '8421',
            tarefaNome: 'Manutenção Conjunta Vão 12T2',
            status: 'Programada',
          ),
        ],
      ),
      NotaSapGrupoItem(
        id: 'item-ficticio-02',
        grupoId: 'grp-ficticio-00607',
        notaSapId: notaNaoProgramada.id,
        nota: notaNaoProgramada,
        tarefasVinculadas: const [],
      ),
    ],
    historico: [
      NotaSapGrupoPrevisaoHist(
        id: 'hist-ficticio-01',
        grupoId: 'grp-ficticio-00607',
        mesAnterior: 11,
        anoAnterior: 2024,
        mesNovo: 1,
        anoNovo: 2025,
        motivo: 'Readequação de janela fictícia',
        alteradoEm: DateTime(2024, 10, 15),
      ),
    ],
  );
}

Future<void> _pumpGruposTab(
  WidgetTester tester, {
  required NotaSAP nota,
  required _FakeNotaSapGrupoService service,
  required AppTheme theme,
  required Size viewportSize,
  double? localWidth,
  double textScaleFactor = 1.0,
}) async {
  SharedPreferences.setMockInitialValues(<String, Object>{});
  await ThemeService.saveTheme(theme);
  expect(ThemeService.getCurrentTheme(), theme);

  tester.view.devicePixelRatio = 1.0;
  tester.view.physicalSize = viewportSize;
  addTearDown(() {
    tester.view.resetPhysicalSize();
    tester.view.resetDevicePixelRatio();
  });

  Widget tab = NotaWorkspaceGruposTab(
    key: UniqueKey(),
    nota: nota,
    service: service,
  );

  if (localWidth != null) {
    tab = Align(
      alignment: Alignment.topLeft,
      child: SizedBox(width: localWidth, child: tab),
    );
  }

  await tester.pumpWidget(
    MaterialApp(
      theme: ThemeService.getThemeData(theme),
      builder: (context, child) {
        return MediaQuery(
          data: MediaQuery.of(context).copyWith(
            textScaler: TextScaler.linear(textScaleFactor),
          ),
          child: child!,
        );
      },
      home: Scaffold(body: tab),
    ),
  );
  await tester.pumpAndSettle();
}

Finder _findAlterarPrevisaoButton() {
  return find.ancestor(
    of: find.text('Alterar Previsão'),
    matching: find.byWidgetPredicate((widget) => widget is OutlinedButton),
  );
}

Finder _findEncerrarGrupoButton() {
  return find.ancestor(
    of: find.text('Encerrar Grupo'),
    matching: find.byWidgetPredicate((widget) => widget is TextButton),
  );
}

Finder _findAdicionarNotaButton() {
  return find.ancestor(
    of: find.text('Adicionar Nota'),
    matching: find.byWidgetPredicate((widget) => widget is ElevatedButton),
  );
}

Finder _findAbrirNotaButton() {
  return find.ancestor(
    of: find.text('Abrir Nota'),
    matching: find.byWidgetPredicate((widget) => widget is TextButton),
  );
}

void _expectNoFlexOverflow(WidgetTester tester) {
  final flexDescendants = find.descendant(
    of: find.byType(NotaWorkspaceGruposTab),
    matching: find.byWidgetPredicate((widget) => widget is Flex),
  );
  expect(flexDescendants, findsAtLeastNWidgets(1));

  for (final element in flexDescendants.evaluate()) {
    expect(
      element.renderObject?.toStringShort(),
      isNot(contains('OVERFLOWING')),
      reason: 'Nenhum Flex da aba Grupo de Notas SAP pode sofrer overflow.',
    );
  }
}

void _expectTextSemCorte(
  WidgetTester tester,
  Finder finder, {
  required Rect bounds,
}) {
  expect(finder, findsOneWidget);
  final textWidget = tester.widget<Text>(finder);
  expect(textWidget.maxLines, isNull);
  expect(textWidget.overflow, isNull);

  final richTextFinder = find.descendant(
    of: finder,
    matching: find.byType(RichText),
  );
  expect(richTextFinder, findsOneWidget);
  final paragraph = tester.renderObject<RenderParagraph>(richTextFinder);
  expect(paragraph.didExceedMaxLines, isFalse);

  final rect = tester.getRect(finder);
  expect(rect.width, greaterThan(0));
  expect(rect.height, greaterThan(0));
  expect(rect.left, greaterThanOrEqualTo(bounds.left - 0.5));
  expect(rect.right, lessThanOrEqualTo(bounds.right + 0.5));
}

Future<void> _runIgnoringLegacyOverflow(
  Future<void> Function() body,
) async {
  final previousOnError = FlutterError.onError;
  FlutterError.onError = (FlutterErrorDetails details) {
    final isRenderFlexOverflow = details.exceptionAsString().contains(
      'A RenderFlex overflowed',
    );
    if (!isRenderFlexOverflow) {
      previousOnError?.call(details);
    }
  };
  try {
    await body();
  } finally {
    FlutterError.onError = previousOnError;
  }
}

void _expectClaroNarrowLayout(
  WidgetTester tester, {
  required double expectedMaxWidth,
}) {
  expect(tester.takeException(), isNull);
  expect(ThemeService.getCurrentTheme(), AppTheme.light);
  _expectNoFlexOverflow(tester);

  final tabBounds = tester.getRect(find.byType(NotaWorkspaceGruposTab));
  expect(tabBounds.width, closeTo(expectedMaxWidth, 0.5));

  // 1. Cabeçalho do grupo: título longo + selo Ativo empilhado abaixo
  final tituloGrupoFinder = find.text(_kTituloGrupoRenderizado);
  final statusGrupoFinder = find.text('Ativo');
  final descricaoGrupoFinder = find.text(_kDescricaoGrupo);
  final motivoGrupoFinder = find.text(_kMotivoGrupo);

  _expectTextSemCorte(tester, tituloGrupoFinder, bounds: tabBounds);
  _expectTextSemCorte(tester, statusGrupoFinder, bounds: tabBounds);
  _expectTextSemCorte(tester, descricaoGrupoFinder, bounds: tabBounds);
  _expectTextSemCorte(tester, motivoGrupoFinder, bounds: tabBounds);

  final tituloGrupoRect = tester.getRect(tituloGrupoFinder);
  final statusGrupoRect = tester.getRect(statusGrupoFinder);
  expect(statusGrupoRect.top, greaterThanOrEqualTo(tituloGrupoRect.bottom - 0.5));

  // 2. Bloco Previsão de Programação + controles sem overflow
  final previsaoLabelFinder = find.text('PREVISÃO DE PROGRAMAÇÃO');
  final previsaoValorFinder = find.text('JANEIRO/2025');
  final atrasoBadgeFinder = find.text('Previsão ultrapassada');
  final atrasoDetalheFinder = find.text(
    'Mês previsto já decorrido sem programação completa',
  );
  final motivoPrevisaoFinder = find.text('Motivo: $_kMotivoPrevisao');
  final alterarLabelFinder = find.text('Alterar Previsão');
  final alterarBtnFinder = _findAlterarPrevisaoButton();
  final historicoBtnFinder = find.byTooltip('Histórico de Previsões');

  _expectTextSemCorte(tester, previsaoLabelFinder, bounds: tabBounds);
  _expectTextSemCorte(tester, previsaoValorFinder, bounds: tabBounds);
  _expectTextSemCorte(tester, atrasoBadgeFinder, bounds: tabBounds);
  _expectTextSemCorte(tester, atrasoDetalheFinder, bounds: tabBounds);
  expect(
    tester.widget<Text>(atrasoBadgeFinder).style?.color,
    const Color(0xFF1E293B),
  );
  expect(
    tester.widget<Text>(atrasoDetalheFinder).style?.color,
    const Color(0xFF1E293B),
  );
  _expectTextSemCorte(tester, motivoPrevisaoFinder, bounds: tabBounds);
  _expectTextSemCorte(tester, alterarLabelFinder, bounds: tabBounds);
  expect(alterarBtnFinder, findsOneWidget);
  expect(historicoBtnFinder, findsOneWidget);

  final motivoPrevisaoRect = tester.getRect(motivoPrevisaoFinder);
  final alterarBtnRect = tester.getRect(alterarBtnFinder);
  final historicoBtnRect = tester.getRect(historicoBtnFinder);

  expect(alterarBtnRect.top, greaterThanOrEqualTo(motivoPrevisaoRect.bottom - 0.5));
  expect(alterarBtnRect.left, greaterThanOrEqualTo(tabBounds.left - 0.5));
  expect(alterarBtnRect.right, lessThanOrEqualTo(tabBounds.right + 0.5));
  expect(historicoBtnRect.width, greaterThanOrEqualTo(40));
  expect(historicoBtnRect.height, greaterThanOrEqualTo(40));
  expect(historicoBtnRect.right, lessThanOrEqualTo(tabBounds.right + 0.5));
  expect(alterarBtnRect.overlaps(historicoBtnRect), isFalse);

  // 3. Situação Derivada de Programação + Encerrar Grupo empilhado abaixo
  final resumoFinder = find.text('1 de 2 notas programadas (Parcial)');
  final encerrarLabelFinder = find.text('Encerrar Grupo');
  final encerrarBtnFinder = _findEncerrarGrupoButton();

  _expectTextSemCorte(tester, resumoFinder, bounds: tabBounds);
  _expectTextSemCorte(tester, encerrarLabelFinder, bounds: tabBounds);
  expect(encerrarBtnFinder, findsOneWidget);

  final resumoRect = tester.getRect(resumoFinder);
  final encerrarBtnRect = tester.getRect(encerrarBtnFinder);
  expect(encerrarBtnRect.top, greaterThanOrEqualTo(resumoRect.bottom - 0.5));
  expect(encerrarBtnRect.left, greaterThanOrEqualTo(tabBounds.left - 0.5));
  expect(encerrarBtnRect.right, lessThanOrEqualTo(tabBounds.right + 0.5));

  // 4. Seção NOTAS VINCULADAS PARA PROGRAMAÇÃO + contagem + Adicionar Nota abaixo
  final secaoTituloFinder = find.text('NOTAS VINCULADAS PARA PROGRAMAÇÃO');
  final contagemFinder = find.text('2');
  final adicionarLabelFinder = find.text('Adicionar Nota');
  final adicionarBtnFinder = _findAdicionarNotaButton();

  _expectTextSemCorte(tester, secaoTituloFinder, bounds: tabBounds);
  _expectTextSemCorte(tester, contagemFinder, bounds: tabBounds);
  _expectTextSemCorte(tester, adicionarLabelFinder, bounds: tabBounds);
  expect(adicionarBtnFinder, findsOneWidget);

  final secaoTituloRect = tester.getRect(secaoTituloFinder);
  final adicionarBtnRect = tester.getRect(adicionarBtnFinder);
  expect(adicionarBtnRect.top, greaterThanOrEqualTo(secaoTituloRect.bottom - 0.5));
  expect(adicionarBtnRect.left, greaterThanOrEqualTo(tabBounds.left - 0.5));
  expect(adicionarBtnRect.right, lessThanOrEqualTo(tabBounds.right + 0.5));

  // 5. Card Nota 1 (Atual e Programada) + Card Nota 2 (Vinculada e Ainda não programada)
  final nota1TituloFinder = find.text('Nota 900120261');
  final notaAtualBadgeFinder = find.text('Nota Atual');
  final tarefaBadgeFinder = find.text('Tarefa #8421');
  final programadaBadgeFinder = find.text('Programada');
  final nota1DescFinder = find.text(_kDescricaoNotaProgramada);
  final nota1AtivoFinder = find.text('Ativo: $_kEquipamentoNotaProgramada');
  final nota1LocalFinder = find.text(_kLocalNotaProgramada);

  final nota2TituloFinder = find.text('Nota 900120262');
  final naoProgramadaBadgeFinder = find.text('Ainda não programada');
  final nota2DescFinder = find.text(_kDescricaoNotaNaoProgramada);
  final nota2AtivoFinder = find.text('Ativo: $_kEquipamentoNotaNaoProgramada');
  final nota2LocalFinder = find.text(_kLocalNotaNaoProgramada);
  final abrirNotaLabelFinder = find.text('Abrir Nota');
  final abrirNotaBtnFinder = _findAbrirNotaButton();
  final removerBtnsFinder = find.byTooltip('Remover esta Nota do grupo');

  _expectTextSemCorte(tester, nota1TituloFinder, bounds: tabBounds);
  _expectTextSemCorte(tester, notaAtualBadgeFinder, bounds: tabBounds);
  _expectTextSemCorte(tester, tarefaBadgeFinder, bounds: tabBounds);
  _expectTextSemCorte(tester, programadaBadgeFinder, bounds: tabBounds);
  _expectTextSemCorte(tester, nota1DescFinder, bounds: tabBounds);
  _expectTextSemCorte(tester, nota1AtivoFinder, bounds: tabBounds);
  _expectTextSemCorte(tester, nota1LocalFinder, bounds: tabBounds);

  _expectTextSemCorte(tester, nota2TituloFinder, bounds: tabBounds);
  _expectTextSemCorte(tester, naoProgramadaBadgeFinder, bounds: tabBounds);
  expect(
    tester.widget<Text>(naoProgramadaBadgeFinder).style?.color,
    const Color(0xFF1E293B),
  );
  expect(
    tester.widget<Text>(naoProgramadaBadgeFinder).style?.color,
    isNot(Colors.amber.shade900),
  );
  _expectTextSemCorte(tester, nota2DescFinder, bounds: tabBounds);
  _expectTextSemCorte(tester, nota2AtivoFinder, bounds: tabBounds);
  _expectTextSemCorte(tester, nota2LocalFinder, bounds: tabBounds);
  _expectTextSemCorte(tester, abrirNotaLabelFinder, bounds: tabBounds);
  expect(abrirNotaBtnFinder, findsOneWidget);
  expect(removerBtnsFinder, findsNWidgets(2));

  // Ordem preservada: nota 1 antes da nota 2
  final nota1TituloRect = tester.getRect(nota1TituloFinder);
  final nota2TituloRect = tester.getRect(nota2TituloFinder);
  expect(nota2TituloRect.top, greaterThan(nota1TituloRect.bottom));

  // Selos abaixo do título da nota em Claro estreito
  expect(
    tester.getRect(programadaBadgeFinder).top,
    greaterThanOrEqualTo(nota1TituloRect.bottom - 0.5),
  );
  expect(
    tester.getRect(naoProgramadaBadgeFinder).top,
    greaterThanOrEqualTo(nota2TituloRect.bottom - 0.5),
  );

  // Comandos do card acessíveis e sem sobreposição
  final abrirNotaRect = tester.getRect(abrirNotaBtnFinder);
  final remover1Rect = tester.getRect(removerBtnsFinder.at(0));
  final remover2Rect = tester.getRect(removerBtnsFinder.at(1));

  expect(abrirNotaRect.left, greaterThanOrEqualTo(tabBounds.left - 0.5));
  expect(abrirNotaRect.right, lessThanOrEqualTo(tabBounds.right + 0.5));
  expect(remover1Rect.width, greaterThanOrEqualTo(40));
  expect(remover1Rect.height, greaterThanOrEqualTo(40));
  expect(remover1Rect.right, lessThanOrEqualTo(tabBounds.right + 0.5));
  expect(remover2Rect.width, greaterThanOrEqualTo(40));
  expect(remover2Rect.height, greaterThanOrEqualTo(40));
  expect(remover2Rect.right, lessThanOrEqualTo(tabBounds.right + 0.5));
  expect(abrirNotaRect.overlaps(remover2Rect), isFalse);
}

void _expectLegacyHorizontalComposition(WidgetTester tester) {
  final tituloGrupoRect = tester.getRect(find.text(_kTituloGrupoRenderizado));
  final statusGrupoRect = tester.getRect(find.text('Ativo'));
  expect(statusGrupoRect.left, greaterThanOrEqualTo(tituloGrupoRect.right - 0.5));
  expect(statusGrupoRect.top, lessThan(tituloGrupoRect.bottom));

  final resumoRect = tester.getRect(
    find.text('1 de 2 notas programadas (Parcial)'),
  );
  final encerrarRect = tester.getRect(_findEncerrarGrupoButton());
  expect(encerrarRect.left, greaterThanOrEqualTo(resumoRect.right - 0.5));
  expect(encerrarRect.top, lessThan(resumoRect.bottom));

  final secaoRect = tester.getRect(
    find.text('NOTAS VINCULADAS PARA PROGRAMAÇÃO'),
  );
  final adicionarRect = tester.getRect(_findAdicionarNotaButton());
  expect(adicionarRect.left, greaterThanOrEqualTo(secaoRect.right - 0.5));
  expect(adicionarRect.top, lessThan(secaoRect.bottom));

  final localProgramadaText = tester.widget<Text>(
    find.text(_kLocalNotaProgramada),
  );
  expect(localProgramadaText.maxLines, 1);
  expect(localProgramadaText.overflow, TextOverflow.ellipsis);

  final localNaoProgramadaText = tester.widget<Text>(
    find.text(_kLocalNotaNaoProgramada),
  );
  expect(localNaoProgramadaText.maxLines, 1);
  expect(localNaoProgramadaText.overflow, TextOverflow.ellipsis);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    await ThemeService.saveTheme(AppTheme.light);
  });

  tearDown(() async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    await ThemeService.saveTheme(AppTheme.light);
  });

  group('UI-SAP-006.07 — Grupo de Notas SAP ativo em Claro estreito', () {
    testWidgets(
      '360 px (texto 1,0x): exibe grupo ativo, previsão, situação e cards programada/não programada legíveis sem overflow',
      (tester) async {
        final notaAtual = _criarNotaAtualProgramada();
        final notaNaoProgramada = _criarNotaVinculadaNaoProgramada();
        final service = _criarFakeService(
          notaAtual: notaAtual,
          notaNaoProgramada: notaNaoProgramada,
        );

        await _pumpGruposTab(
          tester,
          nota: notaAtual,
          service: service,
          theme: AppTheme.light,
          viewportSize: const Size(360, 800),
          textScaleFactor: 1.0,
        );

        expect(service.buscarGrupoCalls, 1);
        expect(service.buscarNotasCalls, 1);
        _expectClaroNarrowLayout(tester, expectedMaxWidth: 360);
        expect(service.writeCalls, 0);
      },
    );

    for (final width in const [360.0, 390.0]) {
      testWidgets(
        '${width.toInt()} px (texto 1,6x): título, previsão, estado, comandos e dados longos sem overflow',
        (tester) async {
          final notaAtual = _criarNotaAtualProgramada();
          final notaNaoProgramada = _criarNotaVinculadaNaoProgramada();
          final service = _criarFakeService(
            notaAtual: notaAtual,
            notaNaoProgramada: notaNaoProgramada,
          );

          await _pumpGruposTab(
            tester,
            nota: notaAtual,
            service: service,
            theme: AppTheme.light,
            viewportSize: Size(width, 844),
            textScaleFactor: 1.6,
          );

          expect(service.buscarGrupoCalls, 1);
          expect(service.buscarNotasCalls, 1);
          _expectClaroNarrowLayout(tester, expectedMaxWidth: width);
          expect(service.writeCalls, 0);
        },
      );
    }

    testWidgets(
      '360 px Claro: controles Encerrar Grupo e Remover Nota abrem e cancelam diálogos sem acionar gravação',
      (tester) async {
        final notaAtual = _criarNotaAtualProgramada();
        final notaNaoProgramada = _criarNotaVinculadaNaoProgramada();
        final service = _criarFakeService(
          notaAtual: notaAtual,
          notaNaoProgramada: notaNaoProgramada,
        );

        await _pumpGruposTab(
          tester,
          nota: notaAtual,
          service: service,
          theme: AppTheme.light,
          viewportSize: const Size(360, 800),
          textScaleFactor: 1.0,
        );

        expect(tester.takeException(), isNull);

        // 1. Encerrar Grupo -> abrir e cancelar
        final encerrarBtn = _findEncerrarGrupoButton();
        await tester.ensureVisible(encerrarBtn);
        await tester.pumpAndSettle();
        await tester.tap(encerrarBtn);
        await tester.pumpAndSettle();

        expect(tester.takeException(), isNull);
        expect(find.byType(AlertDialog), findsOneWidget);
        expect(
          find.descendant(
            of: find.byType(AlertDialog),
            matching: find.text('Encerrar Grupo'),
          ),
          findsOneWidget,
        );

        await tester.tap(
          find.descendant(
            of: find.byType(AlertDialog),
            matching: find.text('Cancelar'),
          ),
        );
        await tester.pumpAndSettle();
        expect(find.byType(AlertDialog), findsNothing);
        expect(service.writeCalls, 0);

        // 2. Remover Nota do Grupo -> abrir e cancelar
        final removerBtn = find.byTooltip('Remover esta Nota do grupo').first;
        await tester.ensureVisible(removerBtn);
        await tester.pumpAndSettle();
        await tester.tap(removerBtn);
        await tester.pumpAndSettle();

        expect(tester.takeException(), isNull);
        expect(find.byType(AlertDialog), findsOneWidget);
        expect(
          find.descendant(
            of: find.byType(AlertDialog),
            matching: find.text('Remover Nota do Grupo'),
          ),
          findsOneWidget,
        );

        await tester.tap(
          find.descendant(
            of: find.byType(AlertDialog),
            matching: find.text('Cancelar'),
          ),
        );
        await tester.pumpAndSettle();
        expect(find.byType(AlertDialog), findsNothing);
        expect(service.writeCalls, 0);
        expect(service.buscarGrupoCalls, 1);
        expect(service.buscarNotasCalls, 1);
      },
    );

    testWidgets(
      'usa largura local < TFBreakpoints.xs no Claro mesmo em viewport desktop',
      (tester) async {
        final notaAtual = _criarNotaAtualProgramada();
        final notaNaoProgramada = _criarNotaVinculadaNaoProgramada();
        final service = _criarFakeService(
          notaAtual: notaAtual,
          notaNaoProgramada: notaNaoProgramada,
        );

        await _pumpGruposTab(
          tester,
          nota: notaAtual,
          service: service,
          theme: AppTheme.light,
          viewportSize: const Size(1280, 800),
          localWidth: 360,
          textScaleFactor: 1.0,
        );

        _expectClaroNarrowLayout(tester, expectedMaxWidth: 360);
        expect(service.writeCalls, 0);
      },
    );
  });

  group('UI-SAP-006.07 — Preservação de Desktop, AXIA, Escuro e >= TFBreakpoints.xs', () {
    testWidgets(
      'Desktop Claro (1280 px) preserva composição horizontal original, dados e ordem sem erro',
      (tester) async {
        final notaAtual = _criarNotaAtualProgramada();
        final notaNaoProgramada = _criarNotaVinculadaNaoProgramada();
        final service = _criarFakeService(
          notaAtual: notaAtual,
          notaNaoProgramada: notaNaoProgramada,
        );

        await _pumpGruposTab(
          tester,
          nota: notaAtual,
          service: service,
          theme: AppTheme.light,
          viewportSize: const Size(1280, 900),
        );

        expect(tester.takeException(), isNull);
        _expectNoFlexOverflow(tester);
        _expectLegacyHorizontalComposition(tester);
        expect(service.writeCalls, 0);
      },
    );

    testWidgets(
      'Desktop AXIA (1280 px) e Desktop Escuro (1280 px) preservam composição original sem erro',
      (tester) async {
        for (final theme in const [AppTheme.axia, AppTheme.dark]) {
          final notaAtual = _criarNotaAtualProgramada();
          final notaNaoProgramada = _criarNotaVinculadaNaoProgramada();
          final service = _criarFakeService(
            notaAtual: notaAtual,
            notaNaoProgramada: notaNaoProgramada,
          );

          await _pumpGruposTab(
            tester,
            nota: notaAtual,
            service: service,
            theme: theme,
            viewportSize: const Size(1280, 900),
          );

          expect(tester.takeException(), isNull);
          expect(ThemeService.getCurrentTheme(), theme);
          _expectNoFlexOverflow(tester);
          _expectLegacyHorizontalComposition(tester);
          expect(service.writeCalls, 0);
        }
      },
    );

    testWidgets(
      'AXIA estreito (390 px), Escuro estreito (390 px) e Claro em TFBreakpoints.xs (480 px) não ativam recorte Claro estreito',
      (tester) async {
        final cenarios = <({AppTheme theme, double width})>[
          (theme: AppTheme.axia, width: 390),
          (theme: AppTheme.dark, width: 390),
          (theme: AppTheme.light, width: TFBreakpoints.xs),
        ];

        for (final cenario in cenarios) {
          await _runIgnoringLegacyOverflow(() async {
            final notaAtual = _criarNotaAtualProgramada();
            final notaNaoProgramada = _criarNotaVinculadaNaoProgramada();
            final service = _criarFakeService(
              notaAtual: notaAtual,
              notaNaoProgramada: notaNaoProgramada,
            );

            await _pumpGruposTab(
              tester,
              nota: notaAtual,
              service: service,
              theme: cenario.theme,
              viewportSize: Size(cenario.width, 900),
            );

            expect(ThemeService.getCurrentTheme(), cenario.theme);
            if (cenario.theme == AppTheme.axia) {
              expect(
                ThemeService.getThemeData(AppTheme.axia).brightness,
                Brightness.light,
              );
            }
            _expectLegacyHorizontalComposition(tester);
            expect(service.writeCalls, 0);
          });
        }
      },
    );
  });
}
