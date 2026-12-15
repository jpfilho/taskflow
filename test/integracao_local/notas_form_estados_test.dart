import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:task2026/design_system/taskflow_design_system.dart';
import 'package:task2026/models/nota_sap.dart';
import 'package:task2026/models/task.dart';
import 'package:task2026/services/nota_sap_service.dart';
import 'package:task2026/widgets/nota_sap_selection_dialog.dart';
import 'package:task2026/widgets/task_form_dialog.dart';

import 'captura_r3.dart';

final _data = DateTime(2026, 6, 15);
final _vinculada = NotaSAP(
  id: 'nota-vinculada',
  nota: '800001',
  descricao: 'Inspeção de teste já vinculada',
  local: 'Base de teste',
);
final _disponivel = NotaSAP(
  id: 'nota-disponivel',
  nota: '800002',
  descricao: 'Manutenção de teste ainda disponível',
  local: 'Base de teste',
);

class _Notas extends NotaSAPService {
  _Notas(this.buscar);
  final Future<List<NotaSAP>> Function() buscar;
  int tentativas = 0;
  final List<(String, String)> vinculos = [];

  @override
  Future<List<NotaSAP>> getNotasPorTarefa(String taskId) async => [_vinculada];

  @override
  Future<List<NotaSAP>> getAllNotas({
    String? filtroTipoNota,
    List<String>? filtroLocais,
    List<String>? filtroSalas,
    List<String>? filtroTipos,
    List<String>? filtroNotas,
    List<String>? filtroPrioridades,
    List<String>? filtroStatusUsuario,
    List<String>? filtroResponsaveis,
    List<String>? filtroGPMs,
    int? limit,
    int? offset,
    bool propagarErro = false,
  }) {
    expect(limit, 1000);
    expect(propagarErro, isTrue);
    tentativas++;
    return buscar();
  }

  @override
  Future<void> vincularNotaATarefa(String taskId, String notaSapId) async {
    vinculos.add((taskId, notaSapId));
  }
}

Future<void> _abrir(WidgetTester tester, _Notas service) async {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = const Size(1440, 900);
  addTearDown(tester.view.resetDevicePixelRatio);
  addTearDown(tester.view.resetPhysicalSize);
  await prepararCapturaR3(tester);
  await tester.pumpWidget(
    MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: TaskFlowTheme.light(),
      home: Scaffold(
        body: Builder(
          builder: (context) => TextButton(
            onPressed: () => showDialog<Task>(
              context: context,
              builder: (_) => TaskFormDialog(
                task: Task(
                  id: 'tarefa-ficticia',
                  tarefa: 'Atividade de teste',
                  status: 'PROG',
                  regional: 'Norte',
                  divisao: 'Operação',
                  locais: const ['Base de teste'],
                  coordenador: '',
                  tipo: 'PMP',
                  dataInicio: _data,
                  dataFim: _data,
                ),
                notaSapService: service,
                startDate: _data,
                endDate: _data,
                initialTabIndex: 6,
              ),
            ),
            child: const Text('Abrir edição'),
          ),
        ),
      ),
    ),
  );
  await tester.tap(find.text('Abrir edição'));
  await tester.pumpAndSettle();
  expect(find.text('Adicionar Nota'), findsOneWidget);
  await tester.tap(find.text('Adicionar Nota'));
  await tester.pump();
}

void main() {
  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    SharedPreferences.setMockInitialValues({});
    FlutterSecureStorage.setMockInitialValues({});
    await Supabase.initialize(
      url: 'http://127.0.0.1:9',
      anonKey: 'formulario-notas-somente-teste',
      authOptions: const FlutterAuthClientOptions(
        autoRefreshToken: false,
        detectSessionInUri: false,
        localStorage: EmptyLocalStorage(),
      ),
      httpClient: MockClient((request) async {
        if (request.method != 'GET' && request.method != 'HEAD') {
          throw StateError('O teste não deve escrever no backend.');
        }
        return http.Response(
          '[]',
          200,
          headers: {'content-type': 'application/json'},
        );
      }),
    );
  });

  testWidgets('notas de outro local e concluídas não são elegíveis', (
    tester,
  ) async {
    final service = _Notas(
      () async => [
        _disponivel.copyWith(local: 'Outro local fictício'),
        _disponivel.copyWith(statusSistema: 'ABER MSEN'),
      ],
    );
    await _abrir(tester, service);
    await tester.pumpAndSettle();
    expect(
      find.text('Nenhuma nota elegível encontrada para os locais da tarefa.'),
      findsOneWidget,
    );
    expect(service.vinculos, isEmpty);
    await capturarR3(tester, 'notas-sem-elegiveis', pasta: 'r6');
  });

  testWidgets('distingue todas vinculadas de nenhum resultado', (tester) async {
    final service = _Notas(() async => [_vinculada]);
    await _abrir(tester, service);
    await tester.pump(const Duration(milliseconds: 400));
    expect(
      find.text('Todas as notas elegíveis encontradas já estão vinculadas a esta tarefa.'),
      findsOneWidget,
    );
    expect(find.text('Nenhuma nota SAP vinculada'), findsNothing);
    expect(service.vinculos, isEmpty);
    await capturarR3(tester, 'notas-ja-vinculadas', pasta: 'r6');
  });

  testWidgets(
    'falha permite tentar outra vez e o seletor exclui as vinculadas',
    (tester) async {
      var consultas = 0;
      final service = _Notas(() async {
        if (++consultas == 1) throw StateError('Consulta fictícia falhou');
        return [_vinculada, _disponivel];
      });
      await _abrir(tester, service);
      await tester.pump(const Duration(milliseconds: 350));
      expect(
        find.text('Não foi possível carregar as notas SAP.'),
        findsOneWidget,
      );
      await tester.tap(find.text('Tentar novamente'));
      await tester.pump(const Duration(milliseconds: 350));
      await tester.pump(const Duration(milliseconds: 350));
      expect(service.tentativas, 2);
      final seletor = tester.widget<NotaSAPSelectionDialog>(
        find.byType(NotaSAPSelectionDialog),
      );
      expect(seletor.notas.map((nota) => nota.id), [_disponivel.id]);
      expect(service.vinculos, isEmpty);
    },
  );

  testWidgets('fechar a edição descarta resposta atrasada', (tester) async {
    final resposta = Completer<List<NotaSAP>>();
    final service = _Notas(() => resposta.future);
    await _abrir(tester, service);
    Navigator.of(tester.element(find.byType(TaskFormDialog))).pop();
    await tester.pumpAndSettle();
    resposta.complete([_disponivel]);
    await tester.pumpAndSettle();
    expect(find.byType(NotaSAPSelectionDialog), findsNothing);
    expect(service.vinculos, isEmpty);
    expect(tester.takeException(), isNull);
  });
}
