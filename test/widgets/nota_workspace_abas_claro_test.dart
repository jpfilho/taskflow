import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:task2026/design_system/theme/taskflow_theme_extension.dart';
import 'package:task2026/models/nota_sap.dart';
import 'package:task2026/models/nota_sap_analise.dart';
import 'package:task2026/models/nota_sap_tag.dart';
import 'package:task2026/services/theme_service.dart';
import 'package:task2026/widgets/nota_analise_workspace.dart';

const List<({String label, IconData icon})> _kAbasEsperadas = [
  (label: 'Visão Geral', icon: Icons.description_outlined),
  (label: 'Análise Técnica', icon: Icons.psychology_outlined),
  (label: 'Materiais', icon: Icons.inventory_2_outlined),
  (label: 'Anexos', icon: Icons.attach_file_outlined),
  (label: 'Discussão Técnica', icon: Icons.forum_outlined),
  (label: 'Similaridade & Histórico', icon: Icons.history_edu_outlined),
  (label: 'Vínculo & Previsão', icon: Icons.hub_outlined),
];

List<NotaSAP> _criarNotasFicticias() {
  return [
    NotaSAP(
      id: 'nota-fict-001',
      nota: '9000123456',
      ordem: '4000987654',
      tipo: 'NM',
      textPrioridade: 'Alta',
      descricao:
          'Inspeção preventiva em disjuntor fictício de 230 kV com verificação de comando local',
      localInstalacao: 'BR-FICT-SE01-230KV-PATIO-DJ04',
      local: 'Subestação Fictícia Norte',
      sala: 'Sala de Relés 02',
      equipamento: 'EQP-FICT-230-004',
      statusSistema: 'MSPR ORDA',
      statusUsuario: 'ANLS',
      criadoEm: DateTime(2026, 12, 1, 9, 30),
      detalhes:
          'Observação fictícia offline da nota 9000123456 para validar cabeçalho e abas no Modo Claro.',
    ),
    NotaSAP(
      id: 'nota-fict-002',
      nota: '9000123457',
      ordem: '4000987655',
      tipo: 'NP',
      textPrioridade: 'Média',
      descricao: 'Verificação fictícia de chave seccionadora 138 kV',
      localInstalacao: 'BR-FICT-SE02-138KV-CS01',
      local: 'Subestação Fictícia Sul',
      sala: 'Sala de Controle 01',
      equipamento: 'EQP-FICT-138-009',
      statusSistema: 'MSPN',
      statusUsuario: 'REGI',
      criadoEm: DateTime(2026, 12, 2, 10, 0),
      detalhes: 'Observação fictícia da segunda nota para navegação.',
    ),
    NotaSAP(
      id: 'nota-fict-003',
      nota: '9000123458',
      tipo: 'NM',
      textPrioridade: 'Baixa',
      descricao: 'Inspeção visual fictícia em transformador auxiliar',
      localInstalacao: 'BR-FICT-SE03-013KV-TR02',
      local: 'Subestação Fictícia Leste',
      equipamento: 'EQP-FICT-013-002',
      statusSistema: 'MSEN',
      statusUsuario: 'CONC',
      encerramento: DateTime(2026, 12, 5, 16, 0),
      detalhes: 'Observação fictícia da terceira nota encerrada.',
    ),
  ];
}

NotaSAP _criarNotaCurta() {
  return NotaSAP(
    id: 'nota-curta-001',
    nota: '90001234',
    tipo: 'NM',
    textPrioridade: 'Alta',
    descricao: 'Nota curta',
    localInstalacao: 'SE-01',
    local: 'Patio 01',
    sala: 'S1',
    equipamento: 'EQ-01',
    statusSistema: 'MSPR',
    statusUsuario: 'ANLS',
    criadoEm: DateTime(2026, 12, 1),
    detalhes: 'Obs curta offline.',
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
  ];
}

List<Widget> _criarAbasFicticias(String numeroNota) {
  return List<Widget>.generate(
    _kAbasEsperadas.length,
    (index) => SingleChildScrollView(
      padding: const EdgeInsets.all(8.0),
      child: Center(
        child: Text(
          'Conteúdo fictício $index: ${_kAbasEsperadas[index].label} ($numeroNota)',
        ),
      ),
    ),
  );
}

Future<void> _rolarWorkspaceParaTopo(WidgetTester tester) async {
  final nestedState = tester.state<NestedScrollViewState>(
    find.byType(NestedScrollView),
  );
  if (nestedState.outerController.hasClients) {
    nestedState.outerController.jumpTo(0.0);
  }
  await tester.pumpAndSettle();
}

Future<BuildContext> _montarWorkspace(
  WidgetTester tester, {
  required Size viewportSize,
  required List<NotaSAP> notas,
  int indiceInicial = 0,
  int initialTab = 0,
  NotaAnaliseStatus currentStatus = NotaAnaliseStatus.naoIniciada,
  bool readOnly = false,
  bool hasUnsavedChanges = false,
  List<NotaSapTag> tags = const [],
  AppTheme appTheme = AppTheme.light,
  double textScale = 1.0,
  Future<bool> Function()? onTentarFechar,
  VoidCallback? onSalvarAnalise,
  VoidCallback? onProgramar,
  VoidCallback? onAdicionarTag,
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
  var indiceAtual = indiceInicial;
  var selecionadas = <String>{};

  await tester.pumpWidget(
    MaterialApp(
      theme: ThemeService.getThemeData(appTheme),
      home: Builder(
        builder: (context) {
          return MediaQuery(
            data: MediaQuery.of(context).copyWith(
              textScaler: TextScaler.linear(textScale),
            ),
            child: StatefulBuilder(
              builder: (innerContext, setLocalState) {
                capturedContext = innerContext;
                final notaAtual = notas[indiceAtual];
                final workspace = NotaAnaliseWorkspacePresentation(
                  notaAtual: notaAtual,
                  indiceAtual: indiceAtual,
                  totalNotas: notas.length,
                  currentStatus: currentStatus,
                  readOnly: readOnly,
                  hasUnsavedChanges: hasUnsavedChanges,
                  tagsDaNota: tags,
                  notasSelecionadas: selecionadas,
                  initialTab: initialTab,
                  onNavegarAnterior: () {
                    if (indiceAtual > 0) {
                      setLocalState(() => indiceAtual--);
                    }
                  },
                  onNavegarProxima: () {
                    if (indiceAtual < notas.length - 1) {
                      setLocalState(() => indiceAtual++);
                    }
                  },
                  onTentarFechar: onTentarFechar,
                  onSalvarAnalise: onSalvarAnalise,
                  onAlternarSelecaoNotaAtual: () {
                    setLocalState(() {
                      if (selecionadas.contains(notaAtual.id)) {
                        selecionadas = Set<String>.from(selecionadas)
                          ..remove(notaAtual.id);
                      } else {
                        selecionadas = Set<String>.from(selecionadas)
                          ..add(notaAtual.id);
                      }
                    });
                  },
                  onLimparSelecaoNotas: () {
                    setLocalState(() => selecionadas = <String>{});
                  },
                  onProgramar: onProgramar,
                  onAdicionarTag: onAdicionarTag,
                  tabViews: _criarAbasFicticias(notaAtual.nota),
                );
                return workspace;
              },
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
  for (final width in [390.0, 1440.0]) {
    testWidgets(
      'Cabeçalho mostra o notificador da nota atual em ${width.toInt()} px',
      (tester) async {
        final notas = _criarNotasFicticias();
        notas[0] = notas[0].copyWith(notificacao: '  Operadora fictícia  ');
        notas[1] = notas[1].copyWith(notificacao: '   ');

        await _montarWorkspace(
          tester,
          viewportSize: Size(width, 900),
          notas: notas,
          textScale: width < 600 ? 1.6 : 1,
        );
        final notificador = find.text('Notificador: Operadora fictícia');
        final abas = find.byType(TabBar);
        expect(notificador, findsOneWidget);
        expect(
          tester.getRect(notificador).bottom,
          lessThanOrEqualTo(tester.getRect(abas).top),
        );
        expect(tester.getRect(notificador).right, lessThanOrEqualTo(width));

        await tester.tap(find.byTooltip('Próxima Nota (Alt+→)'));
        await tester.pumpAndSettle();

        expect(notificador, findsNothing);
        expect(find.text('Notificador não informado'), findsOneWidget);
        expect(tester.takeException(), isNull);
      },
    );
  }

  group('UI-SAP-006#abas Navegação do Workspace de Notas SAP — Modo Claro', () {
    for (final width in [360.0, 390.0]) {
      testWidgets(
        'mantém cabeçalho, rótulos e correspondência das 7 abas acessíveis a 1,6× em ${width.toInt()} px sem overflow',
        (tester) async {
          final notas = _criarNotasFicticias();
          final ctx = await _montarWorkspace(
            tester,
            viewportSize: Size(width, 844),
            notas: notas,
            currentStatus: NotaAnaliseStatus.aguardandoInformacao,
            tags: _criarTagsFicticias(),
            textScale: 1.6,
          );

          expect(tester.takeException(), isNull);
          expect(Theme.of(ctx).brightness, Brightness.light);
          expect(ctx.tfColors.surface, Colors.white);

          // Verifica cabeçalho e indicadores sem overflow ou sobreposição
          final tituloFinder = find.text('Nota SAP: ${notas.first.nota}');
          final statusFinder = find.text('Aguardando informação');
          final sisFinder = find.text('Sis: MSPR ORDA');
          final usuFinder = find.text('Usu: ANLS');
          final closeFinder = find.byTooltip('Fechar');
          final obsTitleFinder =
              find.text('Descrição Detalhada / Observações SAP');

          expect(find.text('NM'), findsOneWidget);
          expect(tituloFinder, findsOneWidget);
          expect(statusFinder, findsOneWidget);
          expect(sisFinder, findsOneWidget);
          expect(usuFinder, findsOneWidget);
          expect(closeFinder, findsOneWidget);
          expect(obsTitleFinder, findsOneWidget);
          expect(find.byTooltip('Copiar número da nota'), findsOneWidget);
          expect(find.byTooltip('Primeira nota da lista'), findsOneWidget);
          expect(find.byTooltip('Próxima Nota (Alt+→)'), findsOneWidget);
          expect(find.text('1'), findsOneWidget);
          expect(find.text(' / 3'), findsOneWidget);

          final tituloRect = tester.getRect(tituloFinder);
          final statusRect = tester.getRect(statusFinder);
          final closeRect = tester.getRect(closeFinder);
          final proxRect = tester.getRect(find.byTooltip('Próxima Nota (Alt+→)'));

          expect(tituloRect.left, greaterThanOrEqualTo(0));
          expect(tituloRect.right, lessThanOrEqualTo(width));
          expect(closeRect.right, lessThanOrEqualTo(width));
          expect(tituloRect.overlaps(closeRect), isFalse);
          expect(statusRect.right, lessThanOrEqualTo(width));
          expect(proxRect.top, greaterThanOrEqualTo(tituloRect.bottom - 1));
          expect(proxRect.right, lessThanOrEqualTo(width));

          // Verifica TabBar: alinhamento à esquerda sem recuo morto e indicadores preservados
          final tabBar = tester.widget<TabBar>(find.byType(TabBar));
          expect(tabBar.isScrollable, isTrue);
          expect(tabBar.tabAlignment, TabAlignment.start);
          expect(tabBar.indicatorColor, ctx.tfColors.primary);
          expect(tabBar.indicatorWeight, 3);
          expect(tabBar.labelColor, ctx.tfColors.primary);
          expect(tabBar.unselectedLabelColor, ctx.tfColors.textSecondary);
          expect(tabBar.tabs.length, 7);

          // Confirma ordem, nomes, ícones, rolagem e correspondência das 7 abas
          for (var i = 0; i < _kAbasEsperadas.length; i++) {
            final spec = _kAbasEsperadas[i];
            final tabFinder = find.byType(Tab).at(i);

            await tester.ensureVisible(tabFinder);
            await tester.pumpAndSettle();

            expect(
              find.descendant(of: tabFinder, matching: find.byIcon(spec.icon)),
              findsOneWidget,
            );
            expect(
              find.descendant(of: tabFinder, matching: find.text(spec.label)),
              findsOneWidget,
            );

            final tabRect = tester.getRect(tabFinder);
            expect(tabRect.left, greaterThanOrEqualTo(-1));
            expect(tabRect.right, lessThanOrEqualTo(width + 1));

            await tester.tap(tabFinder);
            await tester.pumpAndSettle();

            expect(tester.takeException(), isNull);
            expect(
              find.text(
                'Conteúdo fictício $i: ${spec.label} (${notas.first.nota})',
              ),
              findsOneWidget,
            );

            if (i == 1) {
              expect(find.text('Salvar Análise'), findsOneWidget);
            }
          }
        },
      );
    }

    testWidgets(
      'responde à largura local estreita (360 px) mesmo em janela larga (1280 px) com escala 1,6×',
      (tester) async {
        SharedPreferences.setMockInitialValues({});
        await ThemeService.saveTheme(AppTheme.light);
        tester.view.physicalSize = const Size(1280, 844);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(() async {
          tester.view.reset();
          SharedPreferences.setMockInitialValues({});
          await ThemeService.saveTheme(AppTheme.light);
        });

        final notas = _criarNotasFicticias();
        await tester.pumpWidget(
          MaterialApp(
            theme: ThemeService.getThemeData(AppTheme.light),
            home: Builder(
              builder: (rootContext) {
                return Scaffold(
                  body: Center(
                    child: ElevatedButton(
                      onPressed: () {
                        Navigator.of(rootContext).push(
                          MaterialPageRoute(
                            fullscreenDialog: true,
                            builder: (routeContext) => MediaQuery(
                              data: MediaQuery.of(routeContext).copyWith(
                                textScaler: const TextScaler.linear(1.6),
                              ),
                              child: Align(
                                alignment: Alignment.topLeft,
                                child: SizedBox(
                                  width: 360,
                                  height: 844,
                                  child: NotaAnaliseWorkspacePresentation(
                                    notaAtual: notas.first,
                                    indiceAtual: 0,
                                    totalNotas: notas.length,
                                    currentStatus:
                                        NotaAnaliseStatus.aguardandoInformacao,
                                    readOnly: true,
                                    tagsDaNota: _criarTagsFicticias(),
                                    tabViews:
                                        _criarAbasFicticias(notas.first.nota),
                                  ),
                                ),
                              ),
                            ),
                          ),
                        );
                      },
                      child: const Text('Abrir Consulta'),
                    ),
                  ),
                );
              },
            ),
          ),
        );

        await tester.tap(find.text('Abrir Consulta'));
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);

        // Deve ativar layout compacto pela largura local (360 < 480), não pela janela (1280)
        expect(find.byType(NestedScrollView), findsOneWidget);
        final tabBar = tester.widget<TabBar>(find.byType(TabBar));
        expect(tabBar.tabAlignment, TabAlignment.start);
        expect(find.text('Anterior'), findsNothing);
        expect(find.text('Próxima'), findsNothing);
        expect(find.text('Modo Consulta'), findsOneWidget);

        final modoConsultaRect = tester.getRect(find.text('Modo Consulta'));
        expect(modoConsultaRect.left, greaterThanOrEqualTo(0));
        expect(modoConsultaRect.right, lessThanOrEqualTo(360));

        // Abas longas no fim da barra continuam roláveis e inteiramente dentro de 360 px
        for (final idx in [5, 6]) {
          final tabFinder = find.byType(Tab).at(idx);
          await tester.ensureVisible(tabFinder);
          await tester.pumpAndSettle();

          final rect = tester.getRect(tabFinder);
          expect(rect.left, greaterThanOrEqualTo(-1));
          expect(rect.right, lessThanOrEqualTo(361));

          await tester.tap(tabFinder);
          await tester.pumpAndSettle();
          expect(
            find.text(
              'Conteúdo fictício $idx: ${_kAbasEsperadas[idx].label} (${notas.first.nota})',
            ),
            findsOneWidget,
          );
        }

        // Composição externa rolável mantém conteúdo, rodapé, cabeçalho e navegação alcançáveis
        final tab6ContentFinder = find.text(
          'Conteúdo fictício 6: ${_kAbasEsperadas[6].label} (${notas.first.nota})',
        );
        await tester.ensureVisible(tab6ContentFinder);
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        expect(tab6ContentFinder.hitTestable(), findsOneWidget);

        final fecharFooterFinder = find.text('Fechar');
        expect(fecharFooterFinder.hitTestable(), findsOneWidget);
        final fecharFooterRect = tester.getRect(fecharFooterFinder);
        expect(fecharFooterRect.right, lessThanOrEqualTo(360));
        expect(fecharFooterRect.bottom, lessThanOrEqualTo(844));

        // Recupera o topo pelo outerController do NestedScrollView antes de validar ações do cabeçalho
        await _rolarWorkspaceParaTopo(tester);
        expect(tester.takeException(), isNull);

        final tituloFinder = find.text('Nota SAP: ${notas.first.nota}');
        final proxFinder = find.byTooltip('Próxima Nota (Alt+→)');
        final fecharHeaderFinder = find.byTooltip('Fechar');
        expect(tituloFinder.hitTestable(), findsOneWidget);
        expect(proxFinder.hitTestable(), findsOneWidget);
        expect(fecharHeaderFinder.hitTestable(), findsOneWidget);

        final tituloRect = tester.getRect(tituloFinder);
        final proxRect = tester.getRect(proxFinder);
        expect(tituloRect.top, greaterThanOrEqualTo(0));
        expect(tituloRect.right, lessThanOrEqualTo(360));
        expect(proxRect.right, lessThanOrEqualTo(360));

        // Ao voltar ao topo o conteúdo da aba pode sair da árvore dos slivers.
        // Revele-o pelo controlador externo antes de fechar pelo rodapé.
        final workspaceScroll = tester.state<NestedScrollViewState>(
          find.byType(NestedScrollView),
        );
        final outerController = workspaceScroll.outerController;
        outerController.jumpTo(outerController.position.maxScrollExtent);
        await tester.pumpAndSettle();
        expect(tab6ContentFinder.hitTestable(), findsOneWidget);
        expect(fecharFooterFinder.hitTestable(), findsOneWidget);
        await tester.tap(fecharFooterFinder);
        await tester.pumpAndSettle();
        expect(find.text('Abrir Consulta'), findsOneWidget);
      },
    );

    testWidgets(
      'preserva initialTab, atalhos de teclado, ações incorporadas e retorno via Navigator',
      (tester) async {
        SharedPreferences.setMockInitialValues({});
        await ThemeService.saveTheme(AppTheme.light);
        tester.view.physicalSize = const Size(390, 844);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(() async {
          tester.view.reset();
          SharedPreferences.setMockInitialValues({});
          await ThemeService.saveTheme(AppTheme.light);
        });

        String? ultimoTextoCopiado;
        final messenger =
            TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
        messenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
          if (call.method == 'Clipboard.setData') {
            final args = call.arguments as Map<dynamic, dynamic>?;
            ultimoTextoCopiado = args?['text'] as String?;
          }
          return null;
        });
        addTearDown(
          () => messenger.setMockMethodCallHandler(SystemChannels.platform, null),
        );

        final notas = _criarNotasFicticias();
        var salvarChamado = 0;
        var programarChamado = 0;
        var adicionarTagChamado = 0;
        var tentarFecharChamado = 0;

        await tester.pumpWidget(
          MaterialApp(
            theme: ThemeService.getThemeData(AppTheme.light),
            home: Builder(
              builder: (rootContext) {
                return Scaffold(
                  body: Center(
                    child: ElevatedButton(
                      onPressed: () {
                        var indiceAtual = 0;
                        var selecionadas = <String>{};
                        Navigator.of(rootContext).push(
                          MaterialPageRoute(
                            fullscreenDialog: true,
                            builder: (_) => StatefulBuilder(
                              builder: (ctx, setRouteState) {
                                final notaAtual = notas[indiceAtual];
                                return NotaAnaliseWorkspacePresentation(
                                  notaAtual: notaAtual,
                                  indiceAtual: indiceAtual,
                                  totalNotas: notas.length,
                                  initialTab: 5,
                                  hasUnsavedChanges: true,
                                  tagsDaNota: _criarTagsFicticias(),
                                  notasSelecionadas: selecionadas,
                                  onNavegarAnterior: () {
                                    if (indiceAtual > 0) {
                                      setRouteState(() => indiceAtual--);
                                    }
                                  },
                                  onNavegarProxima: () {
                                    if (indiceAtual < notas.length - 1) {
                                      setRouteState(() => indiceAtual++);
                                    }
                                  },
                                  onSalvarAnalise: () => salvarChamado++,
                                  onProgramar: () => programarChamado++,
                                  onAdicionarTag: () => adicionarTagChamado++,
                                  onAlternarSelecaoNotaAtual: () {
                                    setRouteState(() {
                                      if (selecionadas.contains(notaAtual.id)) {
                                        selecionadas = Set<String>.from(selecionadas)
                                          ..remove(notaAtual.id);
                                      } else {
                                        selecionadas = Set<String>.from(selecionadas)
                                          ..add(notaAtual.id);
                                      }
                                    });
                                  },
                                  onTentarFechar: () async {
                                    tentarFecharChamado++;
                                    return true;
                                  },
                                  tabViews: _criarAbasFicticias(notaAtual.nota),
                                );
                              },
                            ),
                          ),
                        );
                      },
                      child: const Text('Abrir Workspace'),
                    ),
                  ),
                );
              },
            ),
          ),
        );

        // Abre o workspace pela rota real
        await tester.tap(find.text('Abrir Workspace'));
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);

        // initialTab: 5 abre diretamente em Similaridade & Histórico
        expect(
          find.text(
            'Conteúdo fictício 5: Similaridade & Histórico (${notas[0].nota})',
          ),
          findsOneWidget,
        );

        // Atalho Alt+→ navega para a segunda nota
        await tester.sendKeyDownEvent(LogicalKeyboardKey.altLeft);
        await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
        await tester.sendKeyUpEvent(LogicalKeyboardKey.altLeft);
        await tester.pumpAndSettle();

        expect(find.text('Nota SAP: ${notas[1].nota}'), findsOneWidget);
        expect(find.text('2'), findsOneWidget);
        expect(find.text(' / 3'), findsOneWidget);

        // Atalho Alt+← retorna para a primeira nota
        await tester.sendKeyDownEvent(LogicalKeyboardKey.altLeft);
        await tester.sendKeyEvent(LogicalKeyboardKey.arrowLeft);
        await tester.sendKeyUpEvent(LogicalKeyboardKey.altLeft);
        await tester.pumpAndSettle();

        expect(find.text('Nota SAP: ${notas[0].nota}'), findsOneWidget);
        expect(find.text('1'), findsOneWidget);

        // Atalho Ctrl+S dispara salvamento quando há alterações não salvas
        await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
        await tester.sendKeyEvent(LogicalKeyboardKey.keyS);
        await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
        await tester.pumpAndSettle();
        expect(salvarChamado, 1);

        // Ações incorporadas no rodapé e na barra de tags
        await tester.ensureVisible(find.text('Selecionar'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Selecionar'));
        await tester.pumpAndSettle();
        expect(find.text('Selecionada'), findsOneWidget);
        expect(find.text('1 selecionada'), findsOneWidget);

        await tester.ensureVisible(find.text('Programar Tarefa'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Programar Tarefa'));
        await tester.pumpAndSettle();
        expect(programarChamado, 1);

        await tester.ensureVisible(find.text('Adicionar Tag'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Adicionar Tag'));
        await tester.pumpAndSettle();
        expect(adicionarTagChamado, 1);

        // Recupera o topo do NestedScrollView antes de acionar botões do cabeçalho
        await _rolarWorkspaceParaTopo(tester);

        // Ações incorporadas de cópia no cabeçalho e observações
        final copiarNotaFinder = find.byTooltip('Copiar número da nota');
        expect(copiarNotaFinder.hitTestable(), findsOneWidget);
        await tester.tap(copiarNotaFinder);
        await tester.pump();
        expect(ultimoTextoCopiado, notas[0].nota);

        final copiarObsFinder = find.byTooltip('Copiar texto das observações');
        expect(copiarObsFinder.hitTestable(), findsOneWidget);
        await tester.tap(copiarObsFinder);
        await tester.pump();
        expect(ultimoTextoCopiado, notas[0].detalhes);

        // Retorno via botão Fechar do cabeçalho aciona onTentarFechar e fecha a rota
        await _rolarWorkspaceParaTopo(tester);
        final fecharHeaderFinder = find.byTooltip('Fechar');
        expect(fecharHeaderFinder.hitTestable(), findsOneWidget);
        await tester.tap(fecharHeaderFinder);
        await tester.pumpAndSettle();
        expect(tentarFecharChamado, 1);
        expect(find.text('Abrir Workspace'), findsOneWidget);

        // Reabre e valida retorno via tecla Escape quando há alterações não salvas
        await tester.tap(find.text('Abrir Workspace'));
        await tester.pumpAndSettle();
        await tester.sendKeyEvent(LogicalKeyboardKey.escape);
        await tester.pumpAndSettle();
        expect(tentarFecharChamado, 2);
        expect(find.text('Abrir Workspace'), findsOneWidget);
      },
    );

    testWidgets(
      'preserva layout horizontal acima do breakpoint (600 px) e no desktop (1280 px)',
      (tester) async {
        final notas = _criarNotasFicticias();

        // 600 px: acima de TFBreakpoints.xs (480), mantém cabeçalho horizontal e TabBar padrão
        await _montarWorkspace(
          tester,
          viewportSize: const Size(600, 900),
          notas: notas,
          tags: _criarTagsFicticias(),
        );
        expect(tester.takeException(), isNull);

        final tabBar600 = tester.widget<TabBar>(find.byType(TabBar));
        expect(tabBar600.tabAlignment, isNull);
        expect(find.text('Anterior'), findsNothing);
        expect(find.text('Próxima'), findsNothing);

        final titleRect600 = tester.getRect(find.text('Nota SAP: ${notas.first.nota}'));
        final closeRect600 = tester.getRect(find.byTooltip('Fechar'));
        expect(closeRect600.left, greaterThan(titleRect600.right));

        // 1280 px: desktop exibe rótulos Anterior/Próxima e texto de status do rodapé
        await _montarWorkspace(
          tester,
          viewportSize: const Size(1280, 900),
          notas: notas,
          tags: _criarTagsFicticias(),
        );
        expect(tester.takeException(), isNull);

        final tabBar1280 = tester.widget<TabBar>(find.byType(TabBar));
        expect(tabBar1280.tabAlignment, isNull);
        expect(find.text('Anterior'), findsOneWidget);
        expect(find.text('Próxima'), findsOneWidget);
        expect(find.text('TaskFlow • Análise Prévia SAP'), findsOneWidget);

        final firstTab1280 = tester.widget<Tab>(find.byType(Tab).first);
        expect(firstTab1280.text, 'Visão Geral');
      },
    );

    testWidgets(
      'preserva layout legado em AXIA e Escuro em 390 px via guarda ThemeService',
      (tester) async {
        final notaCurta = _criarNotaCurta();

        // AXIA em 390 px: mantém TabBar legada (sem TabAlignment.start e com Tab.text)
        final axiaCtx = await _montarWorkspace(
          tester,
          viewportSize: const Size(390, 844),
          notas: [notaCurta],
          tags: _criarTagsFicticias(),
          appTheme: AppTheme.axia,
        );
        expect(tester.takeException(), isNull);
        expect(axiaCtx.tfColors.background, ThemeService.axiaOffWhite);

        final axiaTabBar = tester.widget<TabBar>(find.byType(TabBar));
        expect(axiaTabBar.tabAlignment, isNull);
        final axiaFirstTab = tester.widget<Tab>(find.byType(Tab).first);
        expect(axiaFirstTab.text, 'Visão Geral');
        expect(axiaFirstTab.child, isNull);

        // Escuro em 390 px: mantém TabBar legada (sem TabAlignment.start e com Tab.text)
        final darkCtx = await _montarWorkspace(
          tester,
          viewportSize: const Size(390, 844),
          notas: [notaCurta],
          tags: _criarTagsFicticias(),
          appTheme: AppTheme.dark,
        );
        expect(tester.takeException(), isNull);
        expect(Theme.of(darkCtx).brightness, Brightness.dark);

        final darkTabBar = tester.widget<TabBar>(find.byType(TabBar));
        expect(darkTabBar.tabAlignment, isNull);
        final darkFirstTab = tester.widget<Tab>(find.byType(Tab).first);
        expect(darkFirstTab.text, 'Visão Geral');
        expect(darkFirstTab.child, isNull);
      },
    );
  });
}
