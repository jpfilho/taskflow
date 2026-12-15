import 'dart:convert';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:task2026/design_system/taskflow_design_system.dart';
import 'package:task2026/models/task.dart';
import 'package:task2026/widgets/task_cards_view.dart';

class _OfflineHttpClient extends http.BaseClient {
  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) async {
    final body = utf8.encode('[]');
    return http.StreamedResponse(
      Stream<List<int>>.fromIterable([body]),
      200,
      contentLength: body.length,
      headers: const {'content-type': 'application/json; charset=utf-8'},
      request: request,
    );
  }
}

bool _isSupabaseInitialized() {
  try {
    final _ = Supabase.instance.client;
    return true;
  } catch (_) {
    return false;
  }
}

Future<void> _ensureOfflineSupabaseInitialized() async {
  TestWidgetsFlutterBinding.ensureInitialized();
  SharedPreferences.setMockInitialValues(<String, Object>{});
  if (_isSupabaseInitialized()) return;

  await Supabase.initialize(
    url: 'http://localhost:54321',
    anonKey: 'offline-test-anon-key',
    httpClient: _OfflineHttpClient(),
    debug: false,
    authOptions: const FlutterAuthClientOptions(
      autoRefreshToken: false,
      detectSessionInUri: false,
      localStorage: EmptyLocalStorage(),
    ),
  );
}

class _ViewportCase {
  final String label;
  final Size size;
  final double textScale;

  const _ViewportCase({
    required this.label,
    required this.size,
    required this.textScale,
  });
}

const _viewportCases = <_ViewportCase>[
  _ViewportCase(
    label: '320x640 @ 200%',
    size: Size(320, 640),
    textScale: 2.0,
  ),
  _ViewportCase(
    label: '390x844 @ 160%',
    size: Size(390, 844),
    textScale: 1.6,
  ),
  _ViewportCase(
    label: '768x900 @ 160%',
    size: Size(768, 900),
    textScale: 1.6,
  ),
  _ViewportCase(
    label: '1440x900 @ 100%',
    size: Size(1440, 900),
    textScale: 1.0,
  ),
];

double _contrastRatio(Color foreground, Color background) {
  final l1 = foreground.computeLuminance();
  final l2 = background.computeLuminance();
  final lighter = math.max(l1, l2);
  final darker = math.min(l1, l2);
  return (lighter + 0.05) / (darker + 0.05);
}

Widget _fixtureImageBuilder(BuildContext context, String imageUrl, BoxFit fit) {
  return Container(
    key: ValueKey('feed_img_${fit.name}_$imageUrl'),
    color: const Color(0xFFE2E8F0),
    alignment: Alignment.center,
    child: Text(
      'Mídia fictícia: $imageUrl',
      textAlign: TextAlign.center,
      style: const TextStyle(fontSize: 12, color: Color(0xFF0F172A)),
    ),
  );
}

({List<Task> tasks, TaskCardsFeedFixtureData fixture}) _buildBaseFixtures() {
  final now = DateTime.now();

  final longTask = Task(
    id: 'task-long-1',
    status: 'ANDA',
    statusNome: 'Em Andamento',
    regional: 'Norte',
    divisao: 'Transmissão',
    segmento: 'Subestações',
    locais: const [
      'Subestação Principal de Transmissão Norte 500kV — Setor de Transformadores de Potência, Pátio de Manobras e Casa de Relés Auxiliar',
    ],
    tipo: 'PMP',
    ordem: '40091827',
    tarefa:
        'Manutenção preventiva e inspeção termográfica completa em barramentos principais da subestação de transmissão 500kV com acompanhamento operacional',
    executores: const ['Ana Silva', 'Bruno Costa'],
    frota: 'VTR-402',
    coordenador: 'Coordenação Operacional Regional Norte',
    si: 'SI-2026-0881',
    dataInicio: now.subtract(const Duration(days: 2)),
    dataFim: now.add(const Duration(days: 2)),
    dataAtualizacao: now.subtract(const Duration(hours: 6)),
    observacoes:
        'Inspeção registrada com evidências fotográficas em campo e validação de equipe.',
  );

  final secondTask = Task(
    id: 'task-mid-2',
    status: 'CONC',
    statusNome: 'Concluído',
    regional: 'Sul',
    divisao: 'Manutenção',
    segmento: 'Linhas',
    locais: const ['Pátio Sul'],
    tipo: 'CORRECAO',
    tarefa: 'Substituição de seccionadora auxiliar no setor sul',
    executores: const ['Daniela Rocha'],
    coordenador: 'Carlos Lima',
    dataInicio: now.subtract(const Duration(days: 4)),
    dataFim: now.subtract(const Duration(days: 1)),
    dataAtualizacao: now.subtract(const Duration(hours: 5)),
    observacoes: 'Serviço finalizado sem pendências.',
  );

  final silentTask = Task(
    id: 'task-sem-interacao',
    status: 'PROG',
    statusNome: 'Programado',
    regional: 'Leste',
    divisao: 'Operação',
    locais: const ['Base Leste'],
    tipo: 'PMP',
    tarefa: 'Atividade silenciosa fora do Feed',
    executores: const ['Equipe Reserva'],
    coordenador: 'Coordenação Leste',
    dataInicio: now,
    dataFim: now.add(const Duration(days: 1)),
    dataAtualizacao: now,
  );

  final fixture = TaskCardsFeedFixtureData(
    tipoDescricoes: const {
      'PMP': 'Preventiva de Manutenção Programada Completa',
      'CORRECAO': 'Manutenção Corretiva',
    },
    imagensPorTarefa: const {
      'task-long-1': ['fixture://foto-1', 'fixture://foto-2'],
      'task-mid-2': ['fixture://foto-unica'],
    },
    comentariosPorTarefa: {
      'task-long-1': [
        TaskCardsFeedComment(
          usuarioNome: 'Bruno Costa',
          conteudo: 'Equipe posicionada no pátio para início.',
          createdAt: now.subtract(const Duration(hours: 2)),
        ),
        TaskCardsFeedComment(
          usuarioNome: 'Ana Silva',
          conteudo: 'Evidência fotográfica conferida no transformador T1.',
          createdAt: now.subtract(const Duration(minutes: 40)),
          tipo: 'imagem',
          arquivoUrl: 'fixture://chat-foto-3',
        ),
        TaskCardsFeedComment(
          usuarioNome: 'Marina Souza',
          conteudo: 'Leitura termográfica dentro dos limites normais.',
          createdAt: now.subtract(const Duration(minutes: 10)),
        ),
      ],
      'task-mid-2': [
        TaskCardsFeedComment(
          usuarioNome: 'Daniela Rocha',
          conteudo: 'Seccionadora testada e liberada para operação.',
          createdAt: now.subtract(const Duration(hours: 3)),
        ),
      ],
    },
    curtidasPorTarefa: const {
      'task-long-1': 12,
      'task-mid-2': 3,
    },
    curtidoPorTarefa: const {
      'task-long-1': false,
      'task-mid-2': true,
    },
    notasSAPCount: const {'task-long-1': 2},
    ordensCount: const {'task-long-1': 1},
    atsCount: const {'task-long-1': 1},
    sisCount: const {'task-long-1': 1},
  );

  // Entregamos fora de ordem para comprovar que o Feed ordena por interação mais recente.
  return (
    tasks: [secondTask, silentTask, longTask],
    fixture: fixture,
  );
}

Future<void> _pumpFeed(
  WidgetTester tester, {
  required _ViewportCase viewport,
  required List<Task> tasks,
  required TaskCardsFeedFixtureData fixture,
  Function(Task)? onEdit,
  Function(Task)? onDelete,
  Function(Task)? onDuplicate,
  Function(Task)? onCreateSubtask,
}) async {
  tester.view.devicePixelRatio = 1.0;
  tester.view.physicalSize = viewport.size;
  addTearDown(tester.view.reset);

  await tester.pumpWidget(
    MaterialApp(
      theme: TaskFlowTheme.light(),
      builder: (context, child) {
        return MediaQuery(
          data: MediaQuery.of(context).copyWith(
            textScaler: TextScaler.linear(viewport.textScale),
          ),
          child: child!,
        );
      },
      home: Scaffold(
        body: TaskCardsView(
          tasks: tasks,
          feedFixtureData: fixture,
          imageBuilder: _fixtureImageBuilder,
          onEdit: onEdit,
          onDelete: onDelete,
          onDuplicate: onDuplicate,
          onCreateSubtask: onCreateSubtask,
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

Finder _feedListScrollable() {
  return find
      .descendant(
        of: find.byType(ListView),
        matching: find.byType(Scrollable),
      )
      .first;
}

Finder _searchFieldFinder() {
  return find.byWidgetPredicate(
    (widget) =>
        widget is TextField &&
        (widget.decoration?.hintText?.contains('Filtrar no Feed') ?? false),
  );
}

Future<void> _scrollToTop(WidgetTester tester) async {
  final listFinder = _feedListScrollable();
  if (listFinder.evaluate().isEmpty) return;
  final scrollableState = tester.state<ScrollableState>(listFinder);
  scrollableState.position.jumpTo(0);
  await tester.pumpAndSettle();
}

Future<void> _scrollUntilFound(WidgetTester tester, Finder target) async {
  if (target.evaluate().isEmpty) {
    await tester.scrollUntilVisible(
      target,
      400,
      scrollable: _feedListScrollable(),
      maxScrolls: 60,
    );
    await tester.pumpAndSettle();
  }
  await tester.ensureVisible(target);
  await tester.pumpAndSettle();
}

void main() {
  setUpAll(() async {
    await _ensureOfflineSupabaseInitialized();
  });

  group('TaskCardsView — Feed no Claro (usuário comum sem edição)', () {
    for (final viewport in _viewportCases) {
      testWidgets(
        'exibe dados, ordem, mídia, comentários, busca, detalhes/overlays, rolagem e oculta controles de escrita (${viewport.label})',
        (tester) async {
          final data = _buildBaseFixtures();

          await _pumpFeed(
            tester,
            viewport: viewport,
            tasks: data.tasks,
            fixture: data.fixture,
          );

          // 1. Cabeçalho do Feed e filtragem apenas de atividades com mídia ou mensagens
          expect(find.text('Feed Operacional • 2 atividades'), findsOneWidget);
          expect(find.text('Atividade silenciosa fora do Feed'), findsNothing);

          // 2. Controles de escrita NÃO podem aparecer para usuário comum sem edição
          expect(find.byIcon(Icons.more_vert), findsNothing);
          expect(find.text('Editar'), findsNothing);
          expect(find.text('Duplicar'), findsNothing);
          expect(find.text('Inserir Subtarefa'), findsNothing);
          expect(find.text('Excluir'), findsNothing);

          // 3. Preservação de título longo, coordenador e contraste WCAG >= 4.5:1 no badge ANDA
          final longTitleFinder = find.textContaining(
            'Manutenção preventiva e inspeção termográfica completa',
          );
          expect(longTitleFinder, findsOneWidget);
          expect(
            find.text('Coordenação Operacional Regional Norte'),
            findsOneWidget,
          );

          final statusTextFinder = find.text('Em Andamento');
          expect(statusTextFinder, findsOneWidget);
          final statusTextWidget = tester.widget<Text>(statusTextFinder);
          final badgeContainer = tester.widget<Container>(
            find
                .ancestor(
                  of: statusTextFinder,
                  matching: find.byWidgetPredicate(
                    (w) =>
                        w is Container &&
                        w.decoration is BoxDecoration &&
                        (w.decoration as BoxDecoration).color != null,
                  ),
                )
                .first,
          );
          final badgeBg = (badgeContainer.decoration as BoxDecoration).color!;
          final badgeFg = statusTextWidget.style!.color!;
          expect(
            _contrastRatio(badgeFg, badgeBg),
            greaterThanOrEqualTo(4.5),
            reason:
                'Badge "Em Andamento" no Claro deve atingir contraste >= 4.5:1',
          );

          // 4. Mídia (carrossel combinando anexos + foto de chat) + detalhe em tela cheia e volta ao Feed
          final coverImageFinder = find.byKey(
            const ValueKey('feed_img_cover_fixture://foto-1'),
          );
          await _scrollUntilFound(tester, coverImageFinder);
          expect(
            find.byKey(const ValueKey('carousel_task-long-1_3')),
            findsOneWidget,
          );
          expect(coverImageFinder, findsOneWidget);

          await tester.tap(coverImageFinder);
          await tester.pumpAndSettle();

          expect(
            find.byKey(const ValueKey('feed_img_contain_fixture://foto-1')),
            findsOneWidget,
          );
          expect(find.byType(InteractiveViewer), findsOneWidget);
          final closeViewerFinder = find.byTooltip('Fechar visualização');
          expect(closeViewerFinder, findsOneWidget);

          await tester.tap(closeViewerFinder);
          await tester.pumpAndSettle();

          expect(
            find.byKey(const ValueKey('feed_img_contain_fixture://foto-1')),
            findsNothing,
          );
          expect(coverImageFinder, findsOneWidget);

          // 5. Comandos disponíveis: modal Compartilhar (sem overflow) e volta ao Feed
          final shareFinder = find.byTooltip('Compartilhar').first;
          await _scrollUntilFound(tester, shareFinder);
          await tester.tap(shareFinder);
          await tester.pumpAndSettle();

          expect(find.text('Compartilhar'), findsOneWidget);
          expect(find.text('Mensagem'), findsOneWidget);
          expect(find.text('Email'), findsOneWidget);
          expect(find.text('Copiar Link'), findsOneWidget);
          expect(find.text('Mais'), findsOneWidget);

          final maisShareOption = find.text('Mais');
          await tester.ensureVisible(maisShareOption);
          await tester.pumpAndSettle();
          await tester.tap(maisShareOption);
          await tester.pumpAndSettle();
          expect(find.text('Compartilhar'), findsNothing);

          // 6. Comando SAP disponível exibindo marcadores vinculados e volta ao Feed
          final sapButtonFinder = find.byTooltip('Itens SAP vinculados').first;
          await _scrollUntilFound(tester, sapButtonFinder);
          await tester.tap(sapButtonFinder);
          await tester.pumpAndSettle();

          expect(find.text('Notas SAP'), findsOneWidget);
          expect(find.text('Ordens'), findsOneWidget);
          expect(find.text('ATs'), findsOneWidget);
          expect(find.text('SIs'), findsOneWidget);

          final nav = tester.state<NavigatorState>(find.byType(Navigator));
          nav.pop();
          await tester.pumpAndSettle();
          expect(find.text('Notas SAP'), findsNothing);

          // 7. Preservação de curtidas, executores, observações, local longo, tipo, extras e comentários
          final localLongoFinder = find.textContaining(
            'Subestação Principal de Transmissão Norte 500kV',
          );
          await _scrollUntilFound(tester, localLongoFinder);
          expect(localLongoFinder, findsOneWidget);
          expect(find.text('12 curtidas'), findsOneWidget);
          expect(find.text('Ana Silva, Bruno Costa'), findsOneWidget);
          expect(
            find.text('Preventiva de Manutenção Programada Completa'),
            findsOneWidget,
          );
          expect(find.text('Frota: VTR-402'), findsOneWidget);
          expect(find.text('Ordem: 40091827'), findsOneWidget);
          expect(find.text('SI-2026-0881'), findsOneWidget);

          final verTodosFinder = find.text('Ver todos os 3 comentários');
          await _scrollUntilFound(tester, verTodosFinder);
          expect(verTodosFinder, findsOneWidget);

          final latestCommentFinder = find.textContaining(
            'Leitura termográfica dentro dos limites normais.',
            findRichText: true,
          );
          await _scrollUntilFound(tester, latestCommentFinder);
          expect(latestCommentFinder, findsOneWidget);
          final commentRichText = tester.widget<RichText>(
            find
                .descendant(
                  of: find.byType(Text),
                  matching: find.byWidgetPredicate(
                    (w) =>
                        w is RichText &&
                        w.text
                            .toPlainText()
                            .contains('Leitura termográfica dentro dos limites'),
                  ),
                )
                .first,
          );
          expect(
            commentRichText.textScaler.scale(14),
            closeTo(14 * viewport.textScale, 0.01),
            reason:
                'Comentários no Claro devem respeitar a escala de texto (${viewport.textScale}x)',
          );

          // 8. Ordem das atividades + rolagem até o segundo card
          final secondTitleFinder = find.text(
            'Substituição de seccionadora auxiliar no setor sul',
          );

          await _scrollToTop(tester);
          expect(
            find.descendant(
              of: find.byType(Card).first,
              matching: longTitleFinder,
            ),
            findsOneWidget,
            reason:
                'A atividade com interação mais recente deve aparecer no primeiro card',
          );
          expect(
            find.descendant(
              of: find.byType(Card).first,
              matching: secondTitleFinder,
            ),
            findsNothing,
          );

          await _scrollUntilFound(tester, secondTitleFinder);
          expect(secondTitleFinder, findsOneWidget);
          expect(find.text('Concluído'), findsOneWidget);
          expect(find.text('3 curtidas'), findsOneWidget);

          // 9. Busca por local, estado vazio por busca sem resultado e limpeza da busca
          await _scrollToTop(tester);
          final searchField = _searchFieldFinder();
          await tester.ensureVisible(searchField);
          await tester.pumpAndSettle();
          expect(searchField, findsOneWidget);

          await tester.enterText(searchField, 'Pátio Sul');
          await tester.pumpAndSettle();

          expect(find.text('Feed Operacional • 1 atividade'), findsOneWidget);
          expect(secondTitleFinder, findsOneWidget);
          expect(longTitleFinder, findsNothing);

          await tester.enterText(searchField, 'consulta-sem-correspondencia');
          await tester.pumpAndSettle();

          expect(
            find.text(
              'Nenhuma atividade encontrada para "consulta-sem-correspondencia".',
            ),
            findsOneWidget,
          );
          expect(find.text('Feed Operacional • 0 atividades'), findsOneWidget);

          final clearButton = find.byTooltip('Limpar busca');
          await tester.ensureVisible(clearButton);
          await tester.pumpAndSettle();
          expect(clearButton, findsOneWidget);
          await tester.tap(clearButton);
          await tester.pumpAndSettle();

          expect(find.text('Feed Operacional • 2 atividades'), findsOneWidget);
          expect(longTitleFinder, findsOneWidget);

          // Garantir ausência contínua de controles de escrita após todas as navegações
          expect(find.byIcon(Icons.more_vert), findsNothing);
          expect(find.text('Editar'), findsNothing);
          expect(find.text('Excluir'), findsNothing);
        },
      );
    }

    for (final viewport in _viewportCases) {
      testWidgets(
        'exibe estado vazio inicial sem overflow (${viewport.label})',
        (tester) async {
          final now = DateTime.now();
          await _pumpFeed(
            tester,
            viewport: viewport,
            tasks: [
              Task(
                id: 'task-sem-feed',
                status: 'PROG',
                regional: 'Sul',
                divisao: 'Operação',
                tipo: 'PMP',
                tarefa: 'Atividade sem mídia ou comentários',
                coordenador: 'Coordenação',
                dataInicio: now,
                dataFim: now,
              ),
            ],
            fixture: const TaskCardsFeedFixtureData(),
          );

          expect(
            find.text('Nenhuma atividade com interações no Feed.'),
            findsOneWidget,
          );
          expect(find.text('Feed Operacional • 0 atividades'), findsOneWidget);
          expect(find.byIcon(Icons.more_vert), findsNothing);
        },
      );
    }

    for (final viewport in [
      _viewportCases.first, // 320x640 @ 200%
      _viewportCases.last, // 1440x900 @ 100%
    ]) {
      testWidgets(
        'pagina corretamente com "Carregar mais atividades" e rolagem (${viewport.label})',
        (tester) async {
          final now = DateTime.now();
          final tasks = List.generate(18, (index) {
            final num = index + 1;
            return Task(
              id: 'task-page-$num',
              status: num.isEven ? 'CONC' : 'ANDA',
              regional: 'Norte',
              divisao: 'Operação',
              locais: ['Local Operacional $num'],
              tipo: 'PMP',
              tarefa: 'Atividade paginada número $num no Feed',
              executores: ['Executor $num'],
              coordenador: 'Coordenador $num',
              dataInicio: now.subtract(Duration(days: num)),
              dataFim: now.add(const Duration(days: 1)),
            );
          });

          final comentarios = <String, List<TaskCardsFeedComment>>{
            for (int i = 0; i < tasks.length; i++)
              tasks[i].id: [
                TaskCardsFeedComment(
                  usuarioNome: 'Operador ${i + 1}',
                  conteudo: 'Registro operacional #${i + 1}',
                  createdAt: now.subtract(Duration(minutes: i + 1)),
                ),
              ],
          };

          await _pumpFeed(
            tester,
            viewport: viewport,
            tasks: tasks,
            fixture: TaskCardsFeedFixtureData(comentariosPorTarefa: comentarios),
          );

          expect(find.text('Feed Operacional • 18 atividades'), findsOneWidget);
          expect(find.text('Exibindo 15 de 18'), findsOneWidget);
          expect(find.byIcon(Icons.more_vert), findsNothing);

          final loadMoreFinder = find.text('Carregar mais atividades (3 restantes)');
          final lastItemFinder = find.text('Atividade paginada número 18 no Feed');
          expect(lastItemFinder, findsNothing);

          await _scrollUntilFound(tester, loadMoreFinder);
          expect(loadMoreFinder, findsOneWidget);

          await tester.tap(loadMoreFinder);
          await tester.pumpAndSettle();

          await _scrollUntilFound(tester, lastItemFinder);
          expect(lastItemFinder, findsOneWidget);
        },
      );
    }

    for (final viewport in [
      _viewportCases.first, // 320x640 @ 200%
      _viewportCases.last, // 1440x900 @ 100%
    ]) {
      testWidgets(
        'preserva comentários com tipo nulo sem ocultar conteúdo e mantém filtro de imagens do chat (${viewport.label})',
        (tester) async {
          final now = DateTime.now();
          final taskSemTipo = Task(
            id: 'task-sem-tipo',
            status: 'ANDA',
            statusNome: 'Em Andamento',
            regional: 'Norte',
            divisao: 'Operação',
            locais: const ['Subestação Legada'],
            tipo: 'PMP',
            tarefa: 'Atividade com comentários sem tipo definido',
            executores: const ['Lucas Pereira'],
            coordenador: 'Coordenação Norte',
            dataInicio: now.subtract(const Duration(days: 1)),
            dataFim: now.add(const Duration(days: 1)),
          );
          final taskFiltroMidia = Task(
            id: 'task-filtro-midia',
            status: 'CONC',
            statusNome: 'Concluído',
            regional: 'Sul',
            divisao: 'Manutenção',
            locais: const ['Pátio de Filtros'],
            tipo: 'CORRECAO',
            tarefa: 'Atividade com filtro misto de comentários no chat',
            executores: const ['Carla Mendes'],
            coordenador: 'Coordenação Sul',
            dataInicio: now.subtract(const Duration(days: 2)),
            dataFim: now,
          );

          final fixture = TaskCardsFeedFixtureData(
            comentariosPorTarefa: {
              'task-sem-tipo': [
                TaskCardsFeedComment(
                  usuarioNome: 'Lucas Pereira',
                  conteudo:
                      'Comentário legado sem tipo definido e com anexo não-imagem.',
                  createdAt: now.subtract(const Duration(minutes: 5)),
                  tipo: null,
                  arquivoUrl: 'fixture://documento-sem-tipo.pdf',
                ),
                TaskCardsFeedComment(
                  usuarioNome: 'Carla Mendes',
                  conteudo: 'Registro textual legado com tipo nulo.',
                  createdAt: now.subtract(const Duration(minutes: 2)),
                  tipo: null,
                ),
              ],
              'task-filtro-midia': [
                TaskCardsFeedComment(
                  usuarioNome: 'Operador A',
                  conteudo: 'Foto enviada em português',
                  createdAt: now.subtract(const Duration(minutes: 30)),
                  tipo: 'imagem',
                  arquivoUrl: 'fixture://chat-imagem-pt',
                ),
                TaskCardsFeedComment(
                  usuarioNome: 'Operador B',
                  conteudo: 'Foto enviada em inglês',
                  createdAt: now.subtract(const Duration(minutes: 25)),
                  tipo: 'image',
                  arquivoUrl: 'fixture://chat-image-en',
                ),
                TaskCardsFeedComment(
                  usuarioNome: 'Operador C',
                  conteudo: 'Imagem com URL vazia ignorada no carrossel',
                  createdAt: now.subtract(const Duration(minutes: 20)),
                  tipo: 'imagem',
                  arquivoUrl: '   ',
                ),
                TaskCardsFeedComment(
                  usuarioNome: 'Operador D',
                  conteudo: 'Comentário sem tipo com URL ignorada no carrossel',
                  createdAt: now.subtract(const Duration(minutes: 15)),
                  tipo: null,
                  arquivoUrl: 'fixture://url-sem-tipo',
                ),
              ],
            },
          );

          await _pumpFeed(
            tester,
            viewport: viewport,
            tasks: [taskFiltroMidia, taskSemTipo],
            fixture: fixture,
          );

          expect(find.text('Feed Operacional • 2 atividades'), findsOneWidget);
          expect(find.byIcon(Icons.more_vert), findsNothing);

          // 1. Comentários com tipo == null aparecem normalmente e não viram mídia no carrossel
          expect(
            find.text('Atividade com comentários sem tipo definido'),
            findsOneWidget,
          );
          final comentarioSemTipo1 = find.textContaining(
            'Registro textual legado com tipo nulo.',
            findRichText: true,
          );
          final comentarioSemTipo2 = find.textContaining(
            'Comentário legado sem tipo definido e com anexo não-imagem.',
            findRichText: true,
          );
          await _scrollUntilFound(tester, comentarioSemTipo1);
          expect(comentarioSemTipo1, findsOneWidget);
          await _scrollUntilFound(tester, comentarioSemTipo2);
          expect(comentarioSemTipo2, findsOneWidget);
          expect(
            find.byKey(
              const ValueKey('feed_img_cover_fixture://documento-sem-tipo.pdf'),
            ),
            findsNothing,
          );

          // 2. Filtro de mídia inclui apenas tipo 'imagem' / 'image' com URL não vazia
          final filtroTitleFinder = find.text(
            'Atividade com filtro misto de comentários no chat',
          );
          await _scrollUntilFound(tester, filtroTitleFinder);
          expect(filtroTitleFinder, findsOneWidget);

          final carouselFinder = find.byKey(
            const ValueKey('carousel_task-filtro-midia_2'),
          );
          await _scrollUntilFound(tester, carouselFinder);
          expect(carouselFinder, findsOneWidget);
          expect(
            find.byKey(const ValueKey('feed_img_cover_fixture://chat-imagem-pt')),
            findsOneWidget,
          );
          expect(
            find.byKey(const ValueKey('feed_img_cover_fixture://url-sem-tipo')),
            findsNothing,
          );

          await tester.drag(carouselFinder, const Offset(-300, 0));
          await tester.pumpAndSettle();
          expect(
            find.byKey(const ValueKey('feed_img_cover_fixture://chat-image-en')),
            findsOneWidget,
          );

          final verTodosQuatroFinder = find.text('Ver todos os 4 comentários');
          await _scrollUntilFound(tester, verTodosQuatroFinder);
          expect(verTodosQuatroFinder, findsOneWidget);

          final comentarioSemTipoCard2 = find.textContaining(
            'Comentário sem tipo com URL ignorada no carrossel',
            findRichText: true,
          );
          await _scrollUntilFound(tester, comentarioSemTipoCard2);
          expect(comentarioSemTipoCard2, findsOneWidget);
        },
      );
    }

    testWidgets(
      'exibe apenas as ações de escrita explicitamente fornecidas quando o chamador autoriza',
      (tester) async {
        final data = _buildBaseFixtures();
        Task? editedTask;

        await _pumpFeed(
          tester,
          viewport: _viewportCases.last,
          tasks: data.tasks,
          fixture: data.fixture,
          onEdit: (task) => editedTask = task,
        );

        final menuFinder = find.byIcon(Icons.more_vert).first;
        expect(menuFinder, findsOneWidget);

        await tester.tap(menuFinder);
        await tester.pumpAndSettle();

        expect(find.text('Editar'), findsOneWidget);
        expect(find.text('Duplicar'), findsNothing);
        expect(find.text('Inserir Subtarefa'), findsNothing);
        expect(find.text('Excluir'), findsNothing);

        await tester.tap(find.text('Editar'));
        await tester.pumpAndSettle();

        expect(editedTask?.id, equals('task-long-1'));
      },
    );
  });
}
