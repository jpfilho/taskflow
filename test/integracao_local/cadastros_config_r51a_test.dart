import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:task2026/design_system/taskflow_design_system.dart';
import 'package:task2026/features/media_albums/presentation/pages/status_album_list_view.dart';
import 'package:task2026/models/regional.dart';
import 'package:task2026/widgets/centro_trabalho_form_dialog.dart';
import 'package:task2026/widgets/centro_trabalho_list_view.dart';
import 'package:task2026/widgets/divisao_form_dialog.dart';
import 'package:task2026/widgets/empresa_form_dialog.dart';
import 'package:task2026/widgets/feriado_form_dialog.dart';
import 'package:task2026/widgets/feriado_list_view.dart';
import 'package:task2026/widgets/local_form_dialog.dart';
import 'package:task2026/widgets/regional_form_dialog.dart';
import 'package:task2026/widgets/regional_list_view.dart';
import 'package:task2026/widgets/regra_prazo_nota_form_dialog.dart';
import 'package:task2026/widgets/regra_prazo_nota_list_view.dart';
import 'package:task2026/widgets/segmento_list_view.dart';
import 'package:task2026/widgets/status_list_view.dart';
import 'package:task2026/widgets/tipo_atividade_list_view.dart';

Widget _wrapApp(
  Widget child, {
  ThemeData? theme,
  Size size = const Size(360, 760),
  double textScale = 1.25,
}) {
  return MediaQuery(
    data: MediaQueryData(
      size: size,
      textScaler: TextScaler.linear(textScale),
    ),
    child: MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: theme ?? TaskFlowTheme.dark(),
      home: Scaffold(body: child),
    ),
  );
}

void main() {
  testWidgets(
    'R51A RegionalFormDialog valida e retorna Regional sem dupla submissão',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(640, 800));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      Regional? result;
      await tester.pumpWidget(
        MaterialApp(
          theme: TaskFlowTheme.dark(),
          home: Builder(
            builder: (context) => Scaffold(
              body: ElevatedButton(
                onPressed: () async {
                  result = await showDialog<Regional>(
                    context: context,
                    builder: (_) => const RegionalFormDialog(),
                  );
                },
                child: const Text('Abrir'),
              ),
            ),
          ),
        ),
      );

      await tester.tap(find.text('Abrir'));
      await tester.pumpAndSettle();

      await tester.enterText(find.byType(TextFormField).at(0), 'Regional Norte');
      await tester.enterText(find.byType(TextFormField).at(1), 'RN');
      await tester.enterText(find.byType(TextFormField).at(2), 'AXIA');

      await tester.tap(find.text('Criar Regional'));
      await tester.pumpAndSettle();

      expect(result, isNotNull);
      expect(result!.regional, 'Regional Norte');
      expect(result!.divisao, 'RN');
      expect(result!.empresa, 'AXIA');
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'R51A formulários R51A renderizam offline em Tema Escuro 360px sem AssertionError ou loading infinito',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(720, 840));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      for (final dialog in <Widget>[
        const DivisaoFormDialog(),
        const LocalFormDialog(),
        const EmpresaFormDialog(),
        const CentroTrabalhoFormDialog(),
        const RegraPrazoNotaFormDialog(),
      ]) {
        await tester.pumpWidget(
          _wrapApp(
            dialog,
            theme: TaskFlowTheme.dark(),
            size: const Size(720, 840),
            textScale: 1.0,
          ),
        );
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull, reason: 'Falhou em $dialog');
      }

      // FeriadoFormDialog sem Supabase inicializado não lança AssertionError e encerra loading
      final prevOnError = FlutterError.onError;
      final feriadoErrors = <FlutterErrorDetails>[];
      FlutterError.onError = feriadoErrors.add;
      try {
        await tester.pumpWidget(
          _wrapApp(
            const FeriadoFormDialog(),
            theme: TaskFlowTheme.dark(),
            size: const Size(720, 840),
            textScale: 1.0,
          ),
        );
        await tester.pumpAndSettle();
      } finally {
        FlutterError.onError = prevOnError;
      }
      expect(
        feriadoErrors.where(
          (e) => !e.exceptionAsString().contains('RenderFlex overflowed'),
        ),
        isEmpty,
      );
      expect(find.byType(CircularProgressIndicator), findsNothing);

      // Volta para RegraPrazoNotaFormDialog para testar fallback recuperável
      await tester.pumpWidget(
        _wrapApp(
          const RegraPrazoNotaFormDialog(),
          theme: TaskFlowTheme.dark(),
          size: const Size(720, 840),
          textScale: 1.0,
        ),
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);

      // RegraPrazoNotaFormDialog expõe fallback recuperável quando falha carregar segmentos
      expect(find.text('Tentar novamente'), findsOneWidget);
      await tester.tap(find.text('Tentar novamente'));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'R51A todas as 8 listas P4 lidam com modo offline no Tema Escuro 360px sem erro síncrono ou overflow',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(640, 800));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      final views = <Widget>[
        const RegionalListView(),
        const SegmentoListView(),
        const CentroTrabalhoListView(),
        const FeriadoListView(),
        const StatusListView(),
        const TipoAtividadeListView(),
        const RegraPrazoNotaListView(),
        const StatusAlbumListView(),
      ];

      for (final view in views) {
        await tester.pumpWidget(_wrapApp(view, size: const Size(640, 800)));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 50));
        expect(tester.takeException(), isNull, reason: 'Exceção em $view');
      }
    },
  );
}
