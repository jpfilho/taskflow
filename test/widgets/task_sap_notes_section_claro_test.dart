import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:task2026/models/nota_sap.dart';
import 'package:task2026/models/nota_sap_analise.dart';
import 'package:task2026/models/task.dart';
import 'package:task2026/services/nota_sap_analise_service.dart';
import 'package:task2026/services/theme_service.dart';
import 'package:task2026/widgets/nota_workspace/nota_analise_badge.dart';
import 'package:task2026/widgets/task/task_sap_notes_section.dart';

class _FakeNotaSapAnaliseService implements NotaSapAnaliseService {
  _FakeNotaSapAnaliseService({
    required this.resumos,
    required this.analises,
    required this.materiais,
    required this.comentarios,
  });

  final Map<String, NotaSapResumoAnalise> resumos;
  final Map<String, NotaSapAnalise?> analises;
  final Map<String, List<NotaSapMaterial>> materiais;
  final Map<String, List<NotaSapComentario>> comentarios;

  final List<List<String>> resumoRequests = [];
  int forceRefreshCount = 0;
  final List<String> detalheRequests = [];

  @override
  Future<Map<String, NotaSapResumoAnalise>> buscarResumoAnalises(
    List<String> notaSapIds, {
    bool forceRefresh = false,
  }) async {
    resumoRequests.add(List<String>.from(notaSapIds));
    if (forceRefresh) {
      forceRefreshCount++;
    }
    return {
      for (final id in notaSapIds)
        if (resumos.containsKey(id)) id: resumos[id]!,
    };
  }

  @override
  Future<NotaSapAnalise?> buscarAnalise(String notaSapId) async {
    detalheRequests.add(notaSapId);
    return analises[notaSapId];
  }

  @override
  Future<List<NotaSapMaterial>> listarMateriais(String notaSapId) async {
    return materiais[notaSapId] ?? const [];
  }

  @override
  Future<List<NotaSapAnexo>> listarAnexos(String notaSapId) async {
    // Sem interação com anexos ou rede nos testes.
    return const [];
  }

  @override
  Future<List<NotaSapComentario>> listarComentarios(String notaSapId) async {
    return comentarios[notaSapId] ?? const [];
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

Task _buildTaskFixture() {
  return Task(
    id: 'task-fixture-013',
    status: 'PROG',
    statusNome: 'Programada',
    regional: 'Regional Norte',
    divisao: 'Manutenção Elétrica',
    tipo: 'MANUTENCAO',
    ordem: '4000123456',
    tarefa: 'Inspeção e manutenção preventiva de disjuntor 138kV',
    coordenador: 'Coord. Operação',
    dataInicio: DateTime(2026, 12, 14, 8, 0),
    dataFim: DateTime(2026, 12, 14, 17, 0),
  );
}

NotaSAP _buildNotaComAnalise() {
  return NotaSAP(
    id: 'nota-1',
    nota: '2026000987654321',
    ordem: '4000123456',
    descricao:
        'Substituição completa de conjunto isolador de alta tensão com inspeção termográfica detalhada na baía principal da subestação norte',
    statusSistema: 'MSPR',
  );
}

NotaSAP _buildNotaSemAnalise() {
  return NotaSAP(
    id: 'nota-2',
    nota: '2026000123456789',
    ordem: '4000123456',
    descricao: null,
    statusSistema: 'MSPN',
  );
}

_FakeNotaSapAnaliseService _buildServiceFixture() {
  return _FakeNotaSapAnaliseService(
    resumos: const {
      'nota-1': NotaSapResumoAnalise(
        notaSapId: 'nota-1',
        status: NotaAnaliseStatus.aguardandoInformacao,
        quantidadeAnexos: 2,
        quantidadeComentarios: 1,
        quantidadeMateriais: 2,
      ),
    },
    analises: const {
      'nota-1': NotaSapAnalise(
        id: 'analise-1',
        notaSapId: 'nota-1',
        numeroNota: '2026000987654321',
        statusAnalise: NotaAnaliseStatus.aguardandoInformacao,
        escopoDetalhado:
            'Realizar bloqueio da baía, substituir isoladores avariados e validar torque e resistência de contato.',
        diagnosticoPrevio:
            'Aquecimento anormal detectado em inspeção termográfica de rotina com necessidade de intervenção programada.',
        necessitaDesligamento: true,
        necessitaBloqueio: true,
        valorPv: 12450.50,
        estimativaHoras: 6.5,
        quantidadeTecnicos: 4,
        analistaNome: 'Eng. Maria Fernanda Oliveira Santos',
      ),
      'nota-2': null,
    },
    materiais: const {
      'nota-1': [
        NotaSapMaterial(
          id: 'mat-1',
          notaSapId: 'nota-1',
          codigoSap: '1000458923',
          descricao:
              'Isolador pedestal polimérico 138kV com ferragem galvanizada reforçada',
          quantidade: 3.5,
          unidade: 'UN',
        ),
        NotaSapMaterial(
          id: 'mat-2',
          notaSapId: 'nota-1',
          codigoSap: null,
          descricao: 'Kit de parafusos e arruelas em aço inox M16',
          quantidade: 12,
          unidade: 'PC',
        ),
      ],
      'nota-2': [],
    },
    comentarios: {
      'nota-1': [
        NotaSapComentario(
          id: 'com-1',
          notaSapId: 'nota-1',
          usuarioId: 'user-1',
          usuarioNome: 'Eng. Carlos Eduardo Mendonça',
          mensagem:
              'Confirmado ponto quente na fase B; equipe deve levar torquímetro calibrado.',
          createdAt: DateTime(2026, 12, 12, 14, 30),
        ),
      ],
      'nota-2': const [],
    },
  );
}

Future<void> _pumpInsideBoundedTaskDetail(
  WidgetTester tester, {
  required List<NotaSAP> notas,
  required NotaSapAnaliseService service,
  required AppTheme appTheme,
  required double viewportWidth,
  double viewportHeight = 640,
  double dialogMaxHeight = 560,
  double textScale = 1.6,
}) async {
  tester.view.physicalSize = Size(viewportWidth, viewportHeight);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);

  await tester.pumpWidget(
    MaterialApp(
      theme: ThemeService.getThemeData(appTheme),
      builder: (context, child) {
        final mq = MediaQuery.of(context);
        return MediaQuery(
          data: mq.copyWith(textScaler: TextScaler.linear(textScale)),
          child: child!,
        );
      },
      home: Scaffold(
        body: Center(
          child: Dialog(
            insetPadding:
                const EdgeInsets.symmetric(horizontal: 8, vertical: 12),
            child: ConstrainedBox(
              constraints: BoxConstraints(
                maxHeight: dialogMaxHeight,
                maxWidth: viewportWidth - 16,
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Padding(
                    padding: EdgeInsets.all(12),
                    child: Align(
                      alignment: Alignment.centerLeft,
                      child: Text('Detalhe da Tarefa'),
                    ),
                  ),
                  Flexible(
                    child: SingleChildScrollView(
                      padding: const EdgeInsets.all(12),
                      child: TaskSapNotesSection(
                        notasSAP: notas,
                        task: _buildTaskFixture(),
                        analiseService: service,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    ),
  );

  await tester.pumpAndSettle();
}

void main() {
  group('TaskSapNotesSection — Tema Claro (UI-ATIV-013)', () {
    testWidgets(
      '360px + texto 1.6 no detalhe com altura limitada: exibe identificador, título longo, estado de análise, ordem e expansão sem overflow',
      (tester) async {
        final service = _buildServiceFixture();
        final notas = [_buildNotaComAnalise(), _buildNotaSemAnalise()];

        await _pumpInsideBoundedTaskDetail(
          tester,
          notas: notas,
          service: service,
          appTheme: AppTheme.light,
          viewportWidth: 360,
          viewportHeight: 640,
          dialogMaxHeight: 560,
          textScale: 1.6,
        );

        expect(tester.takeException(), isNull);
        expect(find.text('NOTAS SAP VINCULADAS'), findsOneWidget);
        expect(find.text('2'), findsWidgets);

        final nota1Finder = find.text('Nota SAP 2026000987654321');
        final nota2Finder = find.text('Nota SAP 2026000123456789');
        expect(nota1Finder, findsOneWidget);
        expect(nota2Finder, findsOneWidget);
        expect(
          tester.getTopLeft(nota1Finder).dy,
          lessThan(tester.getTopLeft(nota2Finder).dy),
        );

        expect(find.text('Origem: Nota SAP 2026000987654321'), findsOneWidget);
        // No Claro compacto, usa composição local com Wrap (sem Row rígido do NotaAnaliseBadge)
        // preservando conteúdo, contadores e semântica de tooltips.
        expect(find.byType(NotaAnaliseBadge), findsNothing);
        expect(find.text('Aguardando info'), findsOneWidget);
        expect(
          find.byTooltip(
            'Status da análise técnica: Aguardando info. Clique para abrir.',
          ),
          findsOneWidget,
        );
        expect(
          find.byTooltip('2 anexo(s) cadastrado(s). Clique para ver.'),
          findsOneWidget,
        );
        expect(
          find.byTooltip(
            '1 comentário(s) técnico(s). Clique para ver discussão.',
          ),
          findsOneWidget,
        );
        expect(
          find.byTooltip('2 material(is) registrado(s). Clique para ver materiais.'),
          findsOneWidget,
        );
        expect(find.text('Análise técnica: Não iniciada'), findsOneWidget);
        expect(find.text('Sem descrição cadastrada'), findsOneWidget);

        // Valida que o layout compacto no Tema Claro remove o leading lateral fixo
        // e amplia leitura de título longo para 3 linhas.
        final firstTile =
            tester.widget<ExpansionTile>(find.byType(ExpansionTile).first);
        expect(firstTile.leading, isNull);
        final longTitleText = tester.widget<Text>(
          find.textContaining('Substituição completa de conjunto isolador'),
        );
        expect(longTitleText.maxLines, 3);

        // Expande a primeira nota (com análise) e valida blocos, rótulos e subseções.
        await tester.ensureVisible(nota1Finder);
        await tester.pumpAndSettle();
        await tester.tap(nota1Finder);
        await tester.pumpAndSettle();

        expect(tester.takeException(), isNull);
        expect(service.detalheRequests, contains('nota-1'));
        expect(
          find.text('ESCOPO SUGERIDO NA ANÁLISE DA NOTA'),
          findsOneWidget,
        );
        expect(find.text('Sugestão técnica'), findsOneWidget);
        expect(find.text('DIAGNÓSTICO PRÉVIO DA NOTA'), findsOneWidget);
        // Preserva rótulo e valor como widgets Text separados (compatível com regressão existente).
        expect(find.text('Analista: '), findsOneWidget);
        expect(
          find.text('Eng. Maria Fernanda Oliveira Santos'),
          findsOneWidget,
        );
        expect(find.text('Qtd. Técnicos: '), findsOneWidget);
        expect(find.text('4'), findsOneWidget);
        expect(find.text('Estimativa: '), findsOneWidget);
        expect(find.text('6.5h'), findsOneWidget);
        expect(find.text('Desligamento: '), findsOneWidget);
        expect(find.text('Sim'), findsOneWidget);
        expect(find.text('Parcela Variável (PV): '), findsOneWidget);
        expect(find.text('R\$ 12450.50'), findsOneWidget);
        expect(find.text('Materiais Levantados'), findsOneWidget);
        expect(find.text('Anexos da Nota SAP'), findsOneWidget);
        expect(find.text('Discussão Técnica da Nota SAP'), findsOneWidget);
        expect(find.text('Ver Nota e Análise'), findsOneWidget);

        // Expande Materiais Levantados (sem interagir com Anexos).
        final materiaisFinder = find.text('Materiais Levantados');
        await tester.ensureVisible(materiaisFinder);
        await tester.pumpAndSettle();
        await tester.tap(materiaisFinder);
        await tester.pumpAndSettle();

        expect(tester.takeException(), isNull);
        expect(find.text('1000458923'), findsOneWidget);
        expect(find.text('3.5 UN'), findsOneWidget);
        expect(
          find.textContaining('Isolador pedestal polimérico 138kV'),
          findsOneWidget,
        );

        // Expande Discussão Técnica da Nota SAP.
        final discussaoFinder = find.text('Discussão Técnica da Nota SAP');
        await tester.ensureVisible(discussaoFinder);
        await tester.pumpAndSettle();
        await tester.tap(discussaoFinder);
        await tester.pumpAndSettle();

        expect(tester.takeException(), isNull);
        expect(find.text('Eng. Carlos Eduardo Mendonça'), findsOneWidget);
        expect(find.text('12/12 14:30'), findsOneWidget);
        expect(
          find.textContaining('Confirmado ponto quente na fase B'),
          findsOneWidget,
        );
      },
    );

    testWidgets(
      '390px + texto 1.6 no detalhe com altura limitada: valida nota sem análise, estados vazios e refresh',
      (tester) async {
        final service = _buildServiceFixture();
        final notas = [_buildNotaSemAnalise()];

        await _pumpInsideBoundedTaskDetail(
          tester,
          notas: notas,
          service: service,
          appTheme: AppTheme.light,
          viewportWidth: 390,
          viewportHeight: 640,
          dialogMaxHeight: 560,
          textScale: 1.6,
        );

        expect(tester.takeException(), isNull);
        expect(find.text('Nota SAP 2026000123456789'), findsOneWidget);
        expect(find.text('Análise técnica: Não iniciada'), findsOneWidget);
        expect(find.text('Sem descrição cadastrada'), findsOneWidget);

        // Atualiza indicadores via botão refresh preservado.
        final refreshButton = find.byTooltip('Atualizar análise técnica');
        expect(refreshButton, findsOneWidget);
        await tester.tap(refreshButton);
        await tester.pumpAndSettle();
        expect(service.forceRefreshCount, 1);

        // Expande nota sem análise e valida mensagens de estado vazio.
        await tester.tap(find.text('Nota SAP 2026000123456789'));
        await tester.pumpAndSettle();

        expect(tester.takeException(), isNull);
        expect(service.detalheRequests, contains('nota-2'));
        expect(
          find.text(
            'Esta Nota SAP ainda não possui análise técnica prévia cadastrada.',
          ),
          findsOneWidget,
        );
        expect(find.text('Ver Nota SAP'), findsOneWidget);

        final materiaisFinder = find.text('Materiais Levantados');
        await tester.ensureVisible(materiaisFinder);
        await tester.pumpAndSettle();
        await tester.tap(materiaisFinder);
        await tester.pumpAndSettle();
        expect(
          find.text('Nenhum material levantado na análise técnica.'),
          findsOneWidget,
        );

        final discussaoFinder = find.text('Discussão Técnica da Nota SAP');
        await tester.ensureVisible(discussaoFinder);
        await tester.pumpAndSettle();
        await tester.tap(discussaoFinder);
        await tester.pumpAndSettle();
        expect(
          find.text('Nenhum comentário na análise técnica.'),
          findsOneWidget,
        );
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      '360px + texto 1.6 no Tema Claro: badge compacto local cobre todos os estados de análise sem overflow',
      (tester) async {
        final notasEstados = [
          NotaSAP(id: 'st-1', nota: '300001', descricao: 'Nota não iniciada'),
          NotaSAP(id: 'st-2', nota: '300002', descricao: 'Nota em análise'),
          NotaSAP(id: 'st-3', nota: '300003', descricao: 'Nota concluída'),
          NotaSAP(id: 'st-4', nota: '300004', descricao: 'Nota aguardando'),
          NotaSAP(id: 'st-5', nota: '300005', descricao: 'Nota cancelada'),
        ];
        final service = _FakeNotaSapAnaliseService(
          resumos: const {
            'st-1': NotaSapResumoAnalise(
              notaSapId: 'st-1',
              status: NotaAnaliseStatus.naoIniciada,
            ),
            'st-2': NotaSapResumoAnalise(
              notaSapId: 'st-2',
              status: NotaAnaliseStatus.emAnalise,
              quantidadeMateriais: 1,
            ),
            'st-3': NotaSapResumoAnalise(
              notaSapId: 'st-3',
              status: NotaAnaliseStatus.concluida,
              quantidadeAnexos: 3,
              quantidadeComentarios: 2,
              quantidadeMateriais: 4,
            ),
            'st-4': NotaSapResumoAnalise(
              notaSapId: 'st-4',
              status: NotaAnaliseStatus.aguardandoInformacao,
              quantidadeComentarios: 1,
            ),
            'st-5': NotaSapResumoAnalise(
              notaSapId: 'st-5',
              status: NotaAnaliseStatus.cancelada,
            ),
          },
          analises: const {},
          materiais: const {},
          comentarios: const {},
        );

        await _pumpInsideBoundedTaskDetail(
          tester,
          notas: notasEstados,
          service: service,
          appTheme: AppTheme.light,
          viewportWidth: 360,
          viewportHeight: 640,
          dialogMaxHeight: 560,
          textScale: 1.6,
        );

        expect(tester.takeException(), isNull);
        expect(find.byType(NotaAnaliseBadge), findsNothing);
        expect(find.text('Não iniciada'), findsOneWidget);
        expect(find.text('Em análise'), findsOneWidget);
        expect(find.text('Concluída'), findsOneWidget);
        expect(find.text('Aguardando info'), findsOneWidget);
        expect(find.text('Cancelada'), findsOneWidget);
        expect(
          find.byTooltip(
            'Status da análise técnica: Concluída. Clique para abrir.',
          ),
          findsOneWidget,
        );
      },
    );

    testWidgets(
      'Estado vazio sem notas vinculadas preserva SizedBox.shrink no Tema Claro (360px + texto 1.6)',
      (tester) async {
        final service = _buildServiceFixture();

        await _pumpInsideBoundedTaskDetail(
          tester,
          notas: const [],
          service: service,
          appTheme: AppTheme.light,
          viewportWidth: 360,
          viewportHeight: 640,
          dialogMaxHeight: 560,
          textScale: 1.6,
        );

        expect(tester.takeException(), isNull);
        expect(find.text('NOTAS SAP VINCULADAS'), findsNothing);
        expect(
          tester.getSize(find.byType(TaskSapNotesSection)),
          Size.zero,
        );
        expect(service.resumoRequests, isEmpty);
      },
    );

    testWidgets(
      'Guarda ajustes pelo ThemeService AppTheme.light e largura local preservando Escuro, AXIA e desktop',
      (tester) async {
        final notas = [_buildNotaComAnalise()];
        _FakeNotaSapAnaliseService buildSimpleService() =>
            _FakeNotaSapAnaliseService(
              resumos: const {
                'nota-1': NotaSapResumoAnalise(
                  notaSapId: 'nota-1',
                  status: NotaAnaliseStatus.emAnalise,
                ),
              },
              analises: const {},
              materiais: const {},
              comentarios: const {},
            );

        // Tema Escuro mantém estrutura original (leading e NotaAnaliseBadge preservados mesmo com largura local < 520px).
        await _pumpInsideBoundedTaskDetail(
          tester,
          notas: notas,
          service: buildSimpleService(),
          appTheme: AppTheme.dark,
          viewportWidth: 540,
          textScale: 1.0,
        );
        expect(tester.takeException(), isNull);
        expect(
          tester
              .widget<ExpansionTile>(find.byType(ExpansionTile).first)
              .leading,
          isNotNull,
        );
        expect(find.byType(NotaAnaliseBadge), findsOneWidget);

        // Tema AXIA mantém estrutura original (leading e NotaAnaliseBadge preservados mesmo com largura local < 520px).
        await _pumpInsideBoundedTaskDetail(
          tester,
          notas: notas,
          service: buildSimpleService(),
          appTheme: AppTheme.axia,
          viewportWidth: 540,
          textScale: 1.0,
        );
        expect(tester.takeException(), isNull);
        expect(
          tester
              .widget<ExpansionTile>(find.byType(ExpansionTile).first)
              .leading,
          isNotNull,
        );
        expect(find.byType(NotaAnaliseBadge), findsOneWidget);

        // Tema Claro em largura local ampla (>= 520px) mantém leading e NotaAnaliseBadge padrão.
        await _pumpInsideBoundedTaskDetail(
          tester,
          notas: notas,
          service: buildSimpleService(),
          appTheme: AppTheme.light,
          viewportWidth: 800,
          textScale: 1.0,
        );
        expect(tester.takeException(), isNull);
        expect(
          tester
              .widget<ExpansionTile>(find.byType(ExpansionTile).first)
              .leading,
          isNotNull,
        );
        expect(find.byType(NotaAnaliseBadge), findsOneWidget);
      },
    );
  });
}
