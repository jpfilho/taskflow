import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:task2026/design_system/theme/taskflow_theme_extension.dart';
import 'package:task2026/models/nota_sap.dart';
import 'package:task2026/models/nota_sap_tag.dart';
import 'package:task2026/services/nota_sap_tag_service.dart';
import 'package:task2026/services/theme_service.dart';
import 'package:task2026/widgets/nota_workspace/nota_workspace_overview_tab.dart';

class _FakeNotaSapTagService implements NotaSapTagService {
  final List<NotaSapTag> tags;

  _FakeNotaSapTagService(this.tags);

  @override
  Future<List<NotaSapTag>> listarTagsDaNota(String notaSapId) async => tags;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

NotaSAP _criarNotaFicticia({
  int? diasRestantes = 2,
  DateTime? dataVencimento,
}) {
  return NotaSAP(
    id: 'nota-ficticia-001',
    nota: '9000123456',
    ordem: '4000987654',
    tipo: 'NM',
    textPrioridade: 'Alta',
    descricao:
        'Inspeção preventiva em disjuntor fictício de 230 kV com verificação de vedação e comando local',
    localInstalacao: 'BR-FICT-SE01-230KV-PATIO-DJ04-MOD02',
    local: 'Subestação Fictícia Norte - Pátio 230 kV',
    sala: 'Sala de Relés 02',
    equipamento: 'EQP-FICT-230-004',
    centroTrabalhoResponsavel: 'MNT-ELE-01',
    denominacaoExecutor: 'Equipe Fictícia de Manutenção Elétrica',
    gpm: 'GPM-01',
    statusSistema: 'MSPR ORDA',
    statusUsuario: 'ANLS',
    centro: 'C001',
    tarefaId: 'tarefa-ficticia-01',
    tarefaNome: 'Plano Fictício de Manutenção Preventiva',
    tarefaStatus: 'Em andamento',
    criadoEm: DateTime(2026, 12, 1, 9, 30),
    inicioDesejado: DateTime(2026, 12, 5),
    conclusaoDesejada: DateTime(2026, 12, 20),
    dataVencimento: dataVencimento ?? DateTime(2026, 12, 15, 18, 30),
    diasRestantes: diasRestantes,
    detalhes:
        'Observação fictícia offline para validar leitura, seleção de texto e quebra de linha em celular.',
  );
}

NotaSAP _criarNotaFicticiaCurta({
  int? diasRestantes = -4,
  DateTime? dataVencimento,
}) {
  return NotaSAP(
    id: 'nota-ficticia-curta',
    nota: '90001234',
    ordem: '40009876',
    tipo: 'NM',
    textPrioridade: 'Alta',
    descricao: 'Nota curta',
    localInstalacao: 'SE-01',
    local: 'Patio 01',
    sala: 'S1',
    equipamento: 'EQ-01',
    centroTrabalhoResponsavel: 'MNT-01',
    denominacaoExecutor: 'Equipe 01',
    gpm: 'G01',
    statusSistema: 'MSPR',
    statusUsuario: 'ANLS',
    centro: 'C01',
    criadoEm: DateTime(2026, 12, 1),
    inicioDesejado: DateTime(2026, 12, 5),
    conclusaoDesejada: DateTime(2026, 12, 10),
    dataVencimento: dataVencimento ?? DateTime(2026, 12, 15),
    diasRestantes: diasRestantes,
  );
}

List<NotaSapTag> _criarTagsFicticias() {
  return [
    NotaSapTag(
      id: 'tag-fict-1',
      nome: 'Prioritária',
      cor: '#EF4444',
      ativo: true,
    ),
    NotaSapTag(
      id: 'tag-fict-2',
      nome: 'SF6',
      cor: '#1E88E5',
      ativo: true,
    ),
    NotaSapTag(
      id: 'tag-fict-3',
      nome: 'Civil',
      cor: '#10B981',
      ativo: false,
    ),
  ];
}

Finder _findAdicionarTagButton() {
  return find.ancestor(
    of: find.text('Adicionar Tag'),
    matching: find.byWidgetPredicate((widget) => widget is OutlinedButton),
  );
}

Future<BuildContext> _montarOverview(
  WidgetTester tester, {
  required Size viewportSize,
  required NotaSAP nota,
  required NotaSapTagService tagService,
  AppTheme appTheme = AppTheme.light,
  double textScale = 1.0,
}) async {
  SharedPreferences.setMockInitialValues({});
  await ThemeService.saveTheme(appTheme);
  tester.view.physicalSize = viewportSize;
  tester.view.devicePixelRatio = 1.0;
  addTearDown(() async {
    tester.view.reset();
    SharedPreferences.setMockInitialValues({});
    await ThemeService.saveTheme(AppTheme.light);
  });

  late BuildContext capturedContext;

  await tester.pumpWidget(
    MaterialApp(
      theme: ThemeService.getThemeData(appTheme),
      home: Builder(
        builder: (context) {
          return MediaQuery(
            data: MediaQuery.of(context).copyWith(
              textScaler: TextScaler.linear(textScale),
            ),
            child: Scaffold(
              body: Builder(
                builder: (innerContext) {
                  capturedContext = innerContext;
                  return NotaWorkspaceOverviewTab(
                    nota: nota,
                    tagService: tagService,
                  );
                },
              ),
            ),
          );
        },
      ),
    ),
  );

  await tester.pumpAndSettle();
  return capturedContext;
}

void main() {
  group('UI-SAP-006.01 Visão Geral da Nota SAP — Tema Claro mobile', () {
    testWidgets(
      'empilha rótulo/valor, quebra prazo, mantém local/descrição legíveis e ancora cópia e Adicionar Tag em 360 px',
      (tester) async {
        final nota = _criarNotaFicticia();
        final fakeService = _FakeNotaSapTagService(_criarTagsFicticias());

        String? textoCopiado;
        final messenger =
            TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
        messenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
          if (call.method == 'Clipboard.setData') {
            final args = call.arguments as Map<dynamic, dynamic>?;
            textoCopiado = args?['text'] as String?;
          }
          return null;
        });
        addTearDown(
          () => messenger.setMockMethodCallHandler(SystemChannels.platform, null),
        );

        final ctx = await _montarOverview(
          tester,
          viewportSize: const Size(360, 844),
          nota: nota,
          tagService: fakeService,
        );

        expect(tester.takeException(), isNull);
        expect(Theme.of(ctx).brightness, Brightness.light);
        expect(ctx.tfColors.surface, Colors.white);

        // Banner de prazo com quebra legível e cores semânticas preservadas
        final statusFinder = find.text('Vence em 2 dia(s)');
        final vencimentoFinder = find.text('Vencimento: 15/12/2026 18:30');
        expect(statusFinder, findsOneWidget);
        expect(vencimentoFinder, findsOneWidget);

        final statusRect = tester.getRect(statusFinder);
        final vencimentoRect = tester.getRect(vencimentoFinder);
        expect(statusRect.left, greaterThanOrEqualTo(0));
        expect(statusRect.right, lessThanOrEqualTo(360));
        expect(vencimentoRect.left, greaterThanOrEqualTo(0));
        expect(vencimentoRect.right, lessThanOrEqualTo(360));
        expect(vencimentoRect.top, greaterThanOrEqualTo(statusRect.bottom - 1));
        expect(statusRect.overlaps(vencimentoRect), isFalse);

        // Card de Tags: título, ação Adicionar Tag ancorada e tags fictícias renderizadas
        final tagsTitleFinder = find.text('Tags da Nota');
        final addTagButtonFinder = _findAdicionarTagButton();
        expect(tagsTitleFinder, findsOneWidget);
        expect(addTagButtonFinder, findsOneWidget);
        expect(find.text('Prioritária'), findsOneWidget);
        expect(find.text('SF6'), findsOneWidget);
        expect(find.text('Civil (inativa)'), findsOneWidget);

        final tagsTitleRect = tester.getRect(tagsTitleFinder);
        final addTagRect = tester.getRect(addTagButtonFinder);
        expect(addTagRect.left, greaterThanOrEqualTo(0));
        expect(addTagRect.right, lessThanOrEqualTo(360));
        expect(addTagRect.height, greaterThanOrEqualTo(40));
        expect(tagsTitleRect.overlaps(addTagRect), isFalse);

        // Hierarquia empilhada rótulo/valor e ancoragem do botão de cópia
        final notaLabelRect = tester.getRect(find.text('Número da Nota'));
        final notaValueRect = tester.getRect(find.text(nota.nota));
        final copyIcons = find.byIcon(Icons.copy);
        expect(copyIcons, findsNWidgets(2));
        expect(find.byTooltip('Copiar Número da Nota'), findsOneWidget);
        expect(find.byTooltip('Copiar Ordem Vinculada'), findsOneWidget);
        final firstCopyRect = tester.getRect(copyIcons.first);

        expect(notaValueRect.top, greaterThanOrEqualTo(notaLabelRect.bottom - 1));
        expect((notaValueRect.left - notaLabelRect.left).abs(), lessThanOrEqualTo(2));
        expect(firstCopyRect.left, greaterThanOrEqualTo(notaValueRect.right - 1));
        expect(firstCopyRect.right, lessThanOrEqualTo(360));
        expect(firstCopyRect.top, greaterThanOrEqualTo(notaLabelRect.top - 4));
        expect(firstCopyRect.bottom, lessThanOrEqualTo(notaValueRect.bottom + 4));
        expect(notaValueRect.overlaps(firstCopyRect), isFalse);

        // Descrição, Local de Instalação e Local com largura útil sem compressão por coluna de 140 px
        final descLabelRect = tester.getRect(find.text('Descrição'));
        final descValueRect = tester.getRect(find.text(nota.descricao!));
        expect(descValueRect.top, greaterThanOrEqualTo(descLabelRect.bottom - 1));
        expect(descValueRect.width, greaterThanOrEqualTo(290));
        expect(descValueRect.right, lessThanOrEqualTo(360));

        final localInstLabelRect =
            tester.getRect(find.text('Local de Instalação'));
        final localInstValueRect =
            tester.getRect(find.text(nota.localInstalacao!));
        expect(
          localInstValueRect.top,
          greaterThanOrEqualTo(localInstLabelRect.bottom - 1),
        );
        expect(localInstValueRect.width, greaterThanOrEqualTo(290));
        expect(localInstValueRect.right, lessThanOrEqualTo(360));

        final localLabelRect = tester.getRect(find.text('Local'));
        final localValueRect = tester.getRect(find.text(nota.local!));
        expect(
          localValueRect.top,
          greaterThanOrEqualTo(localLabelRect.bottom - 1),
        );
        expect(localValueRect.width, greaterThanOrEqualTo(290));
        expect(localValueRect.right, lessThanOrEqualTo(360));

        // Seleção de texto preservada
        expect(
          find.widgetWithText(SelectableText, nota.nota),
          findsOneWidget,
        );
        expect(
          find.widgetWithText(SelectableText, nota.descricao!),
          findsOneWidget,
        );
        expect(
          find.widgetWithText(SelectableText, nota.localInstalacao!),
          findsOneWidget,
        );

        // Ação de copiar (offline, sem sessão) funciona corretamente
        await tester.ensureVisible(copyIcons.first);
        await tester.tap(copyIcons.first);
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 300));

        expect(textoCopiado, equals(nota.nota));
        expect(
          find.text('Número da Nota copiado para a área de transferência'),
          findsOneWidget,
        );
      },
    );

    for (final width in [360.0, 390.0]) {
      testWidgets(
        'mantém legibilidade, quebra de prazo e ancoragem a 1,6× em ${width.toInt()} px sem overflow',
        (tester) async {
          final nota = _criarNotaFicticia();
          final fakeService = _FakeNotaSapTagService(_criarTagsFicticias());

          await _montarOverview(
            tester,
            viewportSize: Size(width, 844),
            nota: nota,
            tagService: fakeService,
            textScale: 1.6,
          );

          expect(tester.takeException(), isNull);

          // Prazo com quebra limpa a 1,6×
          final statusRect = tester.getRect(find.text('Vence em 2 dia(s)'));
          final vencimentoRect =
              tester.getRect(find.text('Vencimento: 15/12/2026 18:30'));
          expect(statusRect.right, lessThanOrEqualTo(width));
          expect(vencimentoRect.right, lessThanOrEqualTo(width));
          expect(vencimentoRect.top, greaterThanOrEqualTo(statusRect.bottom - 1));
          expect(statusRect.overlaps(vencimentoRect), isFalse);

          // Adicionar Tag desce para linha acessível quando o texto cresce a 1,6×
          final tagsTitleRect = tester.getRect(find.text('Tags da Nota'));
          final addTagButtonFinder = _findAdicionarTagButton();
          final addTagRect = tester.getRect(addTagButtonFinder);
          expect(addTagRect.top, greaterThanOrEqualTo(tagsTitleRect.bottom - 1));
          expect(addTagRect.left, greaterThanOrEqualTo(0));
          expect(addTagRect.right, lessThanOrEqualTo(width));
          expect(addTagRect.height, greaterThanOrEqualTo(40));
          expect(tagsTitleRect.overlaps(addTagRect), isFalse);

          // Cópia ancorada e sem sobreposição a 1,6×
          final notaLabelRect = tester.getRect(find.text('Número da Nota'));
          final notaValueRect = tester.getRect(find.text(nota.nota));
          final firstCopyRect = tester.getRect(find.byIcon(Icons.copy).first);
          expect(notaValueRect.top, greaterThanOrEqualTo(notaLabelRect.bottom - 1));
          expect(firstCopyRect.left, greaterThanOrEqualTo(notaValueRect.right - 1));
          expect(firstCopyRect.right, lessThanOrEqualTo(width));
          expect(firstCopyRect.top, greaterThanOrEqualTo(notaLabelRect.top - 4));
          expect(firstCopyRect.bottom, lessThanOrEqualTo(notaValueRect.bottom + 4));
          expect(notaValueRect.overlaps(firstCopyRect), isFalse);

          // Local e descrição legíveis ocupando a largura do card a 1,6×
          final descLabelRect = tester.getRect(find.text('Descrição'));
          final descValueRect = tester.getRect(find.text(nota.descricao!));
          expect(descValueRect.top, greaterThanOrEqualTo(descLabelRect.bottom - 1));
          expect(descValueRect.width, greaterThanOrEqualTo(width - 70));
          expect(descValueRect.right, lessThanOrEqualTo(width));

          final localInstLabelRect =
              tester.getRect(find.text('Local de Instalação'));
          final localInstValueRect =
              tester.getRect(find.text(nota.localInstalacao!));
          expect(
            localInstValueRect.top,
            greaterThanOrEqualTo(localInstLabelRect.bottom - 1),
          );
          expect(localInstValueRect.width, greaterThanOrEqualTo(width - 70));
          expect(localInstValueRect.right, lessThanOrEqualTo(width));

          final localLabelRect = tester.getRect(find.text('Local'));
          final localValueRect = tester.getRect(find.text(nota.local!));
          expect(
            localValueRect.top,
            greaterThanOrEqualTo(localLabelRect.bottom - 1),
          );
          expect(localValueRect.width, greaterThanOrEqualTo(width - 70));
          expect(localValueRect.right, lessThanOrEqualTo(width));

          // Rola até o final da página para garantir ausência de overflow em todos os cards
          await tester.ensureVisible(
            find.text('Descrição Detalhada / Observações SAP'),
          );
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull);
        },
      );
    }

    testWidgets(
      'preserva layout horizontal acima do breakpoint (600 px) e 2 colunas no desktop (1280 px)',
      (tester) async {
        final nota = _criarNotaFicticia();
        final fakeService = _FakeNotaSapTagService(_criarTagsFicticias());

        // Acima do breakpoint compacto (600 px): rótulo/valor lado a lado e cabeçalho de tags em linha única
        await _montarOverview(
          tester,
          viewportSize: const Size(600, 900),
          nota: nota,
          tagService: fakeService,
        );
        expect(tester.takeException(), isNull);

        final notaLabel600 = tester.getRect(find.text('Número da Nota'));
        final notaValue600 = tester.getRect(find.text(nota.nota));
        expect((notaValue600.top - notaLabel600.top).abs(), lessThan(12));
        expect(notaValue600.left, greaterThanOrEqualTo(notaLabel600.right - 1));
        expect(find.byTooltip('Copiar Número da Nota'), findsNothing);

        final tagsTitle600 = tester.getRect(find.text('Tags da Nota'));
        final addTag600 = tester.getRect(_findAdicionarTagButton());
        expect(addTag600.left, greaterThan(tagsTitle600.left));
        expect((addTag600.center.dy - tagsTitle600.center.dy).abs(), lessThan(20));

        // Desktop wide (1280 px): cards em 2 colunas lado a lado
        await _montarOverview(
          tester,
          viewportSize: const Size(1280, 900),
          nota: nota,
          tagService: fakeService,
        );
        expect(tester.takeException(), isNull);

        final idTitleRect = tester.getRect(find.text('Identificação SAP'));
        final locTitleRect = tester.getRect(find.text('Localização e Ativo'));
        expect((locTitleRect.top - idTitleRect.top).abs(), lessThan(4));
        expect(locTitleRect.left, greaterThan(idTitleRect.right));

        final notaLabel1280 = tester.getRect(find.text('Número da Nota'));
        final notaValue1280 = tester.getRect(find.text(nota.nota));
        expect((notaValue1280.top - notaLabel1280.top).abs(), lessThan(12));
        expect(notaValue1280.left, greaterThanOrEqualTo(notaLabel1280.right - 1));
        expect(find.byTooltip('Copiar Número da Nota'), findsNothing);
      },
    );

    testWidgets(
      'preserva linha legada sem tooltip novo em AXIA e Escuro em 390 px',
      (tester) async {
        final notaAxia = _criarNotaFicticiaCurta(diasRestantes: -4);
        final notaDark = _criarNotaFicticiaCurta(diasRestantes: 10);
        final fakeService = _FakeNotaSapTagService([
          NotaSapTag(
            id: 'tag-curta-1',
            nome: 'SF6',
            cor: '#1E88E5',
            ativo: true,
          ),
        ]);

        // AXIA em 390 px: mantém linha legada rótulo/valor e sem tooltip do botão novo
        final axiaCtx = await _montarOverview(
          tester,
          viewportSize: const Size(390, 844),
          nota: notaAxia,
          tagService: fakeService,
          appTheme: AppTheme.axia,
        );
        expect(tester.takeException(), isNull);
        expect(axiaCtx.tfColors.background, ThemeService.axiaOffWhite);
        final vencidaText = tester.widget<Text>(find.text('Vencida há 4 dia(s)'));
        expect(vencidaText.style?.color, Colors.red.shade700);

        final axiaNotaLabel = tester.getRect(find.text('Número da Nota'));
        final axiaNotaValue = tester.getRect(find.text(notaAxia.nota));
        expect((axiaNotaValue.top - axiaNotaLabel.top).abs(), lessThan(12));
        expect(axiaNotaValue.left, greaterThanOrEqualTo(axiaNotaLabel.right - 1));

        final axiaDescLabel = tester.getRect(find.text('Descrição'));
        final axiaDescValue = tester.getRect(find.text(notaAxia.descricao!));
        expect((axiaDescValue.top - axiaDescLabel.top).abs(), lessThan(12));
        expect(axiaDescValue.left, greaterThanOrEqualTo(axiaDescLabel.right - 1));

        expect(find.byIcon(Icons.copy), findsNWidgets(2));
        expect(find.byTooltip('Copiar Número da Nota'), findsNothing);
        expect(find.byTooltip('Copiar Ordem Vinculada'), findsNothing);

        // Escuro em 390 px: mantém linha legada rótulo/valor e sem tooltip do botão novo
        final darkCtx = await _montarOverview(
          tester,
          viewportSize: const Size(390, 844),
          nota: notaDark,
          tagService: fakeService,
          appTheme: AppTheme.dark,
        );
        expect(tester.takeException(), isNull);
        expect(Theme.of(darkCtx).brightness, Brightness.dark);
        final normalText =
            tester.widget<Text>(find.text('Prazo: 10 dia(s) restantes'));
        expect(normalText.style?.color, Colors.blue.shade700);

        final darkNotaLabel = tester.getRect(find.text('Número da Nota'));
        final darkNotaValue = tester.getRect(find.text(notaDark.nota));
        expect((darkNotaValue.top - darkNotaLabel.top).abs(), lessThan(12));
        expect(darkNotaValue.left, greaterThanOrEqualTo(darkNotaLabel.right - 1));

        final darkDescLabel = tester.getRect(find.text('Descrição'));
        final darkDescValue = tester.getRect(find.text(notaDark.descricao!));
        expect((darkDescValue.top - darkDescLabel.top).abs(), lessThan(12));
        expect(darkDescValue.left, greaterThanOrEqualTo(darkDescLabel.right - 1));

        expect(find.byIcon(Icons.copy), findsNWidgets(2));
        expect(find.byTooltip('Copiar Número da Nota'), findsNothing);
        expect(find.byTooltip('Copiar Ordem Vinculada'), findsNothing);
      },
    );
  });
}
