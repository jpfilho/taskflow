import 'dart:convert';
import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:task2026/design_system/taskflow_design_system.dart';
import 'package:task2026/features/ai_assistants/data/repositories/local_ai_assistant_repository.dart';
import 'package:task2026/features/ai_assistants/data/services/taskflow_ai_gateway_service.dart';
import 'package:task2026/features/ai_assistants/domain/models/ai_assistant_config.dart';
import 'package:task2026/features/ai_assistants/presentation/screens/ai_assistant_editor_screen.dart';
import 'package:task2026/features/ai_assistants/presentation/screens/ai_assistant_test_screen.dart';
import 'package:task2026/features/ai_assistants/presentation/screens/ai_assistants_list_screen.dart';
import 'package:task2026/features/ai_assistants/presentation/widgets/ai_media_gallery_widget.dart';
import 'package:task2026/features/ai_assistants/presentation/widgets/model_selector.dart';

// 1x1 PNG transparente em memoria para testes deterministas sem rede
final Uint8List _kTransparentPng = base64Decode(
  'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mNkYAAAAAYAAjCB0C8AAAAASUVORK5CYII=',
);

const String _mockUserId = '3d037ec9-f72b-414a-9f0d-0be282a04d58';

TaskflowAiGatewayService _buildMockGateway({
  String provider = 'gemini',
  String providerLabel = 'Google Gemini API (DEV)',
  String defaultModel = 'gemini-3-flash-preview',
}) {
  final memoryFacts = <Map<String, dynamic>>[
    {
      'id': 'fact-1',
      'text': 'Acompanha prioritariamente a SE Teresina (TSD)',
      'category': 'operacional',
      'updatedAt': '2026-12-26T12:00:00Z',
    },
  ];

  final mockClient = MockClient.streaming((request, bodyStream) async {
    expect(request.headers['X-Taskflow-User-Id'], _mockUserId);
    final path = request.url.path;

    if (path.endsWith('/status')) {
      final jsonBody = jsonEncode({
        'status': 'ok',
        'environment': 'dev',
        'dataMode': 'supabase_readonly',
        'provider': provider,
        'providerLabel': providerLabel,
        'configured': true,
        'maskedKey': 'AIzaS***...7890',
        'defaultModel': defaultModel,
        'allowDevConfig': true,
        'memoryFactsCount': memoryFacts.length,
        'userScope': {
          'is_root': false,
          'perfil_configurado': true,
          'regionais': ['Teresina'],
          'divisoes': ['NEPTRFMT'],
          'segmentos': ['Subestação'],
          'centros_trabalho_permitidos': 2,
        },
        'toolsAvailable': [
          {'name': 'resumo_operacional', 'title': 'Resumo Operacional'},
          {'name': 'detalhar_nota_sap', 'title': 'Detalhar Nota SAP'},
        ],
        'models': [
          {
            'provider': 'gemini',
            'name': 'gemini-3-flash-preview',
            'label': 'Google Gemini 3 Flash (Recomendado DEV)',
            'description': 'Modelo rapido Google v1beta',
          },
          {
            'provider': 'copilot',
            'name': 'copilot-studio-agent',
            'label': 'Microsoft Copilot Studio (Producao)',
            'description': 'Agente corporativo M365',
          },
        ],
      });
      return http.StreamedResponse(
        Stream.value(utf8.encode(jsonBody)),
        200,
        headers: {'content-type': 'application/json; charset=utf-8'},
      );
    }

    if (path.endsWith('/memory') && request.method == 'GET') {
      final jsonBody = jsonEncode({
        'userId': _mockUserId,
        'facts': memoryFacts,
        'conversation': const <Map<String, dynamic>>[],
      });
      return http.StreamedResponse(
        Stream.value(utf8.encode(jsonBody)),
        200,
        headers: {'content-type': 'application/json; charset=utf-8'},
      );
    }

    if (path.endsWith('/memory/facts') && request.method == 'POST') {
      final bodyStr = await bodyStream.bytesToString();
      final decoded = jsonDecode(bodyStr) as Map<String, dynamic>;
      memoryFacts.insert(0, {
        'id': 'fact-${memoryFacts.length + 1}',
        'text': decoded['text'],
        'category': decoded['category'] ?? 'preferencia',
        'updatedAt': '2026-12-26T12:05:00Z',
      });
      return http.StreamedResponse(
        Stream.value(utf8.encode(jsonEncode({'status': 'ok', 'facts': memoryFacts}))),
        200,
        headers: {'content-type': 'application/json; charset=utf-8'},
      );
    }

    if (path.endsWith('/dev-config')) {
      final bodyStr = await bodyStream.bytesToString();
      final decoded = jsonDecode(bodyStr) as Map<String, dynamic>;
      provider = decoded['provider']?.toString() ?? provider;
      providerLabel = provider == 'copilot'
          ? 'Microsoft Copilot Studio (PROD)'
          : 'Google Gemini API (DEV)';
      defaultModel = decoded['defaultModel']?.toString() ?? defaultModel;
      return http.StreamedResponse(
        Stream.value(utf8.encode(jsonEncode({'status': 'ok'}))),
        200,
        headers: {'content-type': 'application/json; charset=utf-8'},
      );
    }

    if (path.endsWith('/chat')) {
      final bodyStr = await bodyStream.bytesToString();
      final decoded = jsonDecode(bodyStr) as Map<String, dynamic>;
      final isStream = decoded['stream'] == true;
      if (isStream) {
        final chunks = <List<int>>[
          utf8.encode(
            'data: ${jsonEncode({'status': 'Consultando ferramenta: Detalhar Nota SAP...'})}\n\n',
          ),
          utf8.encode(
            'data: ${jsonEncode({
                  'meta': {
                    'provider': provider,
                    'model': defaultModel,
                    'toolsUsed': ['detalhar_nota_sap', 'resumo_operacional'],
                  },
                })}\n\n',
          ),
          utf8.encode(
            'data: ${jsonEncode({'delta': 'A Nota SAP **11506705** '})}\n\n',
          ),
          utf8.encode(
            'data: ${jsonEncode({
                  'delta':
                      'possui análise técnica e 3 notas no histórico.\n\n*Observação: O bloco ` ```chart ` abaixo traz dados reais.*\n\n```chart\n{"type":"bar","title":"Notas por Prioridade","data":[{"label":"Alta","value":4},{"label":"Media","value":9}]}\n```\n\n```media\n{"title":"Galeria da Nota 11506705","items":[{"id":"a1","nota":"11506705","status":"aberta","station":"TSD","sala":"01K1","equipment":"11344356","title":"Defeito Escova","fileName":"11506705_Imagem1.jpg","type":"video","mimeType":"video/mp4","disguisedVideo":true,"url":"/api/ai/media/nota-anexo/a39f7575-4ef9-47be-b1fa-f0a3867b1ba7?sig=ok"}]}\n```',
                })}\n\n',
          ),
          utf8.encode('data: [DONE]\n\n'),
        ];
        return http.StreamedResponse(
          Stream.fromIterable(chunks),
          200,
          headers: {'content-type': 'text/event-stream; charset=utf-8'},
        );
      }

      return http.StreamedResponse(
        Stream.value(
          utf8.encode(
            jsonEncode({
              'provider': provider,
              'model': defaultModel,
              'content': '# PAPEL MELHORADO\nEspecialista SAP TaskFlow.',
              'toolsUsed': const <String>[],
            }),
          ),
        ),
        200,
        headers: {'content-type': 'application/json; charset=utf-8'},
      );
    }

    return http.StreamedResponse(
      Stream.value(utf8.encode('{"error":"not_found"}')),
      404,
    );
  });

  return TaskflowAiGatewayService(
    httpClient: mockClient,
    baseUrlOverride: 'http://gateway.test.local/api/ai',
    userIdProvider: () => _mockUserId,
  );
}

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  test('LocalAiAssistantRepository isola lista por usuario, inclui Especialista SAP e migra modelos legados', () async {
    SharedPreferences.setMockInitialValues({
      'ai_assistants_list': jsonEncode([
        AiAssistantConfig(
          id: 'legacy-1',
          name: 'Assistente Antigo',
          description: 'Teste migracao',
          role: 'Papel',
          objective: 'Objetivo',
          toneOfVoice: 'Tom',
          businessRules: 'Regras',
          avoidRules: 'Evitar',
          context: 'Contexto',
          systemPrompt: 'Prompt legado',
          modelProvider: 'nvidia',
          modelName: 'qwen/qwen3.5-122b-a10b',
          temperature: 0.3,
          maxTokens: 2048,
          createdAt: DateTime(2026, 6, 1),
          updatedAt: DateTime(2026, 6, 1),
          versions: const [],
        ).toJson(),
      ]),
    });

    final repoUserA = LocalAiAssistantRepository(userIdProvider: () => _mockUserId);
    final allA = await repoUserA.getAll();

    expect(allA.length, 2);
    expect(allA.first.name, contains('Especialista SAP'));
    expect(allA.last.modelName, 'gemini-3-flash-preview');

    // Salva customizacao apenas no User A e garante que User B recebe lista independente
    await repoUserA.save(allA.first.copyWith(name: 'SAP Exclusivo User A'));
    final repoUserB = LocalAiAssistantRepository(userIdProvider: () => 'outro-user-uuid');
    final allB = await repoUserB.getAll();
    expect(allB.any((a) => a.name == 'SAP Exclusivo User A'), isFalse);
  });

  testWidgets('ModelSelector nao quebra quando assistente possui modelo legado fora da lista', (tester) async {
    String selected = 'modelo/legado-customizado';
    await tester.pumpWidget(
      MaterialApp(
        theme: TaskFlowTheme.dark(),
        home: Scaffold(
          body: ModelSelector(
            selectedModelName: selected,
            onModelChanged: (val) => selected = val,
          ),
        ),
      ),
    );

    expect(find.textContaining('modelo/legado-customizado'), findsOneWidget);
  });

  testWidgets('AiAssistantsListScreen exibe escopo Regional/Divisao/Segmento, memoria por usuario e temas Claro/Escuro/AXIA', (tester) async {
    tester.view.physicalSize = const Size(1440, 900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });

    final gateway = _buildMockGateway();
    final repo = LocalAiAssistantRepository(userIdProvider: () => _mockUserId);

    for (final theme in [TaskFlowTheme.light(), TaskFlowTheme.dark(), TaskFlowTheme.axia()]) {
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pumpWidget(
        MaterialApp(
          key: ValueKey(theme.brightness.toString() + theme.primaryColor.toString()),
          theme: theme,
          home: AiAssistantsListScreen(
            repository: repo,
            gatewayService: gateway,
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Central de Assistentes IA'), findsOneWidget);
      expect(find.textContaining('Regional: Teresina'), findsOneWidget);
      expect(find.textContaining('Divisão: NEPTRFMT'), findsOneWidget);
      expect(find.text('Memória (1)'), findsOneWidget);
    }

    // Abre painel de Memoria Pessoal do Usuario e adiciona nova preferencia
    await tester.tap(find.text('Memória (1)'));
    await tester.pumpAndSettle();

    expect(find.text('Memória Pessoal do Usuário'), findsOneWidget);
    expect(find.text('Acompanha prioritariamente a SE Teresina (TSD)'), findsOneWidget);

    await tester.enterText(
      find.widgetWithText(TextField, 'Nova lembrança para seus assistentes'),
      'Prefiro relatórios em tabela resumida',
    );
    await tester.tap(find.text('Adicionar'));
    await tester.pumpAndSettle();

    expect(find.text('Prefiro relatórios em tabela resumida'), findsOneWidget);
    await tester.tap(find.text('Concluir'));
    await tester.pumpAndSettle();
    expect(find.text('Memória (2)'), findsOneWidget);
  });

  testWidgets('AiAssistantTestScreen escreve SSE progressivo em tempo real, exibe tools, escopo e grafico', (tester) async {
    tester.view.physicalSize = const Size(1440, 900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });

    final gateway = _buildMockGateway();
    final repo = LocalAiAssistantRepository(userIdProvider: () => _mockUserId);
    final assistants = await repo.getAll();

    await tester.pumpWidget(
      MaterialApp(
        theme: TaskFlowTheme.light(),
        home: AiAssistantTestScreen(
          assistant: assistants.first,
          gatewayService: gateway,
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.textContaining('Regional: Teresina'), findsWidgets);

    await tester.enterText(find.byType(TextField), 'Detalhe a nota 11506705');
    await tester.tap(find.text('Enviar'));
    for (int i = 0; i < 10; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }

    expect(find.text('Tool: detalhar_nota_sap'), findsOneWidget);
    expect(find.text('Tool: resumo_operacional'), findsOneWidget);
    expect(find.text('Notas por Prioridade'), findsOneWidget);
    expect(find.text('Galeria da Nota 11506705'), findsOneWidget);
    expect(find.text('Formato de dados de gráfico inválido.'), findsNothing);
  });

  testWidgets('AiAssistantEditorScreen consolida e melhora prompt via Gateway IA', (tester) async {
    tester.view.physicalSize = const Size(1440, 900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });

    final gateway = _buildMockGateway();
    final repo = LocalAiAssistantRepository(userIdProvider: () => _mockUserId);
    final assistants = await repo.getAll();

    await tester.pumpWidget(
      MaterialApp(
        theme: TaskFlowTheme.light(),
        home: AiAssistantEditorScreen(
          assistant: assistants.first,
          repository: repo,
          gatewayService: gateway,
        ),
      ),
    );
    await tester.pumpAndSettle();

    final improveBtn = find.text('Melhorar com IA');
    await tester.ensureVisible(improveBtn);
    await tester.tap(improveBtn);
    await tester.pumpAndSettle();

    expect(find.text('Revisar Prompt Melhorado'), findsOneWidget);
    expect(find.textContaining('PAPEL MELHORADO'), findsOneWidget);
  });

  testWidgets('AiMediaGalleryWidget renderiza fotos e videos SAP GOS (.mov salvo como .jpg) e abre Lightbox com zoom', (tester) async {
    tester.view.physicalSize = const Size(1440, 900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });

    final mediaJson = jsonEncode({
      'title': 'Evidências Visuais SAP (2 arquivos em 2 notas)',
      'items': [
        {
          'id': 'a39f7575-4ef9-47be-b1fa-f0a3867b1ba7',
          'nota': '11591587',
          'status': 'aberta',
          'station': 'TSD',
          'sala': '01K1',
          'equipment': '11344356',
          'title': 'TSD: 01K1 - DEFEITO EM VENTILADOR',
          'fileName': '11591587_Imagem1.jpg',
          'type': 'image',
          'mimeType': 'image/jpeg',
          'disguisedVideo': false,
          'sizeKb': 357.2,
          'url': '/api/ai/media/nota-anexo/a39f7575-4ef9-47be-b1fa-f0a3867b1ba7?sig=ok',
        },
        {
          'id': 'b48e8686-5ef9-47be-b1fa-f0a3867b1ba8',
          'nota': '11506705',
          'status': 'concluida',
          'station': 'TSD',
          'sala': '15V9',
          'equipment': '11341883',
          'title': 'TSD: 15V9 - VAZAMENTO DE ÓLEO',
          'fileName': '11506705_Imagem1.jpg',
          'type': 'video',
          'mimeType': 'video/quicktime',
          'disguisedVideo': true,
          'sizeKb': 8210.0,
          'url': '/api/ai/media/nota-anexo/b48e8686-5ef9-47be-b1fa-f0a3867b1ba8?sig=ok',
        },
      ],
    });

    await tester.pumpWidget(
      MaterialApp(
        theme: TaskFlowTheme.light(),
        home: Scaffold(
          body: SingleChildScrollView(
            child: AiMediaGalleryWidget(
              jsonContent: mediaJson,
              gatewayBaseUrl: 'http://localhost:3005/api/ai',
              imageProviderBuilder: (_) => MemoryImage(_kTransparentPng),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Evidências Visuais SAP (2 arquivos em 2 notas)'), findsOneWidget);
    expect(find.text('Nota 11591587'), findsOneWidget);
    expect(find.text('ABERTA'), findsOneWidget);
    expect(find.textContaining('SE TSD · Sala 01K1 · Equip. 11344356'), findsOneWidget);
    expect(find.text('Vídeo SAP GOS (.MOV salvo como .JPG)'), findsOneWidget);

    // Clica na foto da Nota 11591587 para abrir o Lightbox em tela cheia
    await tester.tap(find.text('Nota 11591587'));
    await tester.pumpAndSettle();

    expect(find.textContaining('Nota SAP 11591587 — TSD: 01K1'), findsOneWidget);
    expect(find.text('1 / 2'), findsOneWidget);
  });
}
