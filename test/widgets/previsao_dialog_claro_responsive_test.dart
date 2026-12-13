import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:task2026/services/theme_service.dart';
import 'package:task2026/widgets/previsao_dialog.dart';

void main() {
  Future<void> configurarTemaReal(AppTheme theme) async {
    SharedPreferences.setMockInitialValues({});
    await ThemeService.saveTheme(theme);
    expect(ThemeService.getCurrentTheme(), theme);
  }

  List<FlutterErrorDetails> capturarErrosFlutter() {
    final erros = <FlutterErrorDetails>[];
    final anterior = FlutterError.onError;
    FlutterError.onError = (details) {
      erros.add(details);
    };
    addTearDown(() {
      FlutterError.onError = anterior;
    });
    return erros;
  }

  Future<void> montarEAbrirDialog(
    WidgetTester tester, {
    required AppTheme appTheme,
    required Size viewport,
    required Future<Object?> Function(BuildContext context) onOpen,
    double textScale = 1.0,
    double keyboardHeight = 0.0,
    ValueNotifier<double>? keyboardInsets,
    ValueSetter<Object?>? onResult,
  }) async {
    await configurarTemaReal(appTheme);
    tester.view.devicePixelRatio = 1.0;
    tester.view.physicalSize = viewport;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });

    await tester.pumpWidget(
      MaterialApp(
        theme: ThemeService.getThemeData(appTheme),
        builder: (context, child) {
          if (keyboardInsets != null) {
            return ValueListenableBuilder<double>(
              valueListenable: keyboardInsets,
              child: child,
              builder: (context, bottomInset, builtChild) {
                final mq = MediaQuery.of(context);
                return MediaQuery(
                  data: mq.copyWith(
                    textScaler: TextScaler.linear(textScale),
                    viewInsets: EdgeInsets.only(bottom: bottomInset),
                  ),
                  child: builtChild!,
                );
              },
            );
          }
          final mq = MediaQuery.of(context);
          return MediaQuery(
            data: mq.copyWith(
              textScaler: TextScaler.linear(textScale),
              viewInsets: EdgeInsets.only(bottom: keyboardHeight),
            ),
            child: child!,
          );
        },
        home: Scaffold(
          body: Center(
            child: Builder(
              builder: (context) => ElevatedButton(
                onPressed: () async {
                  final result = await onOpen(context);
                  onResult?.call(result);
                },
                child: const Text('Abrir Previsão'),
              ),
            ),
          ),
        ),
      ),
    );

    await tester.tap(find.text('Abrir Previsão'));
    await tester.pumpAndSettle();
  }

  Map<String, DateTime?> criarVencimentosFicticiosLote(DateTime now) {
    return {
      'nota-ficticia-1': DateTime(now.year, now.month, 10),
      'nota-ficticia-2': DateTime(now.year, now.month, 15),
      'nota-ficticia-3': DateTime(now.year + 3, 6, 20),
    };
  }

  const idsFicticiosLote = [
    'nota-ficticia-1',
    'nota-ficticia-2',
    'nota-ficticia-3',
  ];

  const numerosFicticiosLote = {
    'nota-ficticia-1': '100001',
    'nota-ficticia-2': '100002',
    'nota-ficticia-3': '100003',
  };

  tearDown(() async {
    await configurarTemaReal(AppTheme.light);
  });

  group('UI-SAP-007 PrevisaoDialog — tema Claro estreito', () {
    testWidgets(
      'lote em 390px escala 1.0: título quebra, fechar acessível, mês/ano empilhados e editáveis, chips, risco visível e Cancelar fecha sem salvar',
      (tester) async {
        final erros = capturarErrosFlutter();
        final now = DateTime.now();
        final mesDefault = now.month == 12 ? 1 : now.month + 1;
        final alvoMes = mesDefault == 1 ? 2 : 1;
        final labelAlvoMes = alvoMes == 2 ? 'Fevereiro (02)' : 'Janeiro (01)';
        final alvoAno = now.year + 4;

        Object? resultadoPop = 'nao_fechado';

        await montarEAbrirDialog(
          tester,
          appTheme: AppTheme.light,
          viewport: const Size(390, 844),
          textScale: 1.0,
          onOpen: (ctx) => PrevisaoDialog.showLote(
            ctx,
            notaSapIds: idsFicticiosLote,
            numeroPorNotaId: numerosFicticiosLote,
            vencimentoPorNotaId: criarVencimentosFicticiosLote(now),
          ),
          onResult: (value) => resultadoPop = value,
        );

        expect(find.byType(PrevisaoDialog), findsOneWidget);

        // Cabeçalho com quebra de título e botão fechar acessível
        final tituloFinder = find.text('Definir Previsão em Lote (3 notas)');
        expect(tituloFinder, findsOneWidget);
        final tituloWidget = tester.widget<Text>(tituloFinder);
        expect(tituloWidget.overflow, isNot(TextOverflow.ellipsis));

        final fecharFinder = find.byIcon(Icons.close);
        expect(fecharFinder, findsOneWidget);
        expect(tester.getRect(fecharFinder).right, lessThanOrEqualTo(390));

        // Mês e Ano empilhados e com isExpanded ativo no Claro estreito
        final dropdowns = find.byType(DropdownButtonFormField<int>);
        expect(dropdowns, findsNWidgets(2));
        final mesField = dropdowns.first;
        final anoField = dropdowns.last;

        final mesRect = tester.getRect(mesField);
        final anoRect = tester.getRect(anoField);
        expect(anoRect.top, greaterThanOrEqualTo(mesRect.bottom));

        final mesDropdown = tester.widget<DropdownButton<int>>(
          find.descendant(of: mesField, matching: find.byType(DropdownButton<int>)),
        );
        final anoDropdown = tester.widget<DropdownButton<int>>(
          find.descendant(of: anoField, matching: find.byType(DropdownButton<int>)),
        );
        expect(mesDropdown.isExpanded, isTrue);
        expect(anoDropdown.isExpanded, isTrue);

        // Risco inicial visível (2 notas com prazo anterior à previsão padrão)
        expect(
          find.text('2 nota(s) possuem prazo SAP anterior à previsão escolhida!'),
          findsOneWidget,
        );

        // Edita mês e ano e verifica atualização do estado e do risco
        await tester.ensureVisible(mesField);
        await tester.pumpAndSettle();
        await tester.tap(mesField);
        await tester.pumpAndSettle();
        await tester.ensureVisible(find.text(labelAlvoMes).last);
        await tester.pumpAndSettle();
        await tester.tap(find.text(labelAlvoMes).last);
        await tester.pumpAndSettle();

        final mesAtualizado = tester.widget<DropdownButton<int>>(
          find.descendant(of: mesField, matching: find.byType(DropdownButton<int>)),
        );
        expect(mesAtualizado.value, alvoMes);

        await tester.ensureVisible(anoField);
        await tester.pumpAndSettle();
        await tester.tap(anoField);
        await tester.pumpAndSettle();
        await tester.ensureVisible(find.text('$alvoAno').last);
        await tester.pumpAndSettle();
        await tester.tap(find.text('$alvoAno').last);
        await tester.pumpAndSettle();

        final anoAtualizado = tester.widget<DropdownButton<int>>(
          find.descendant(of: anoField, matching: find.byType(DropdownButton<int>)),
        );
        expect(anoAtualizado.value, alvoAno);

        // Com ano futuro +4, todas as 3 notas violam o prazo SAP
        expect(
          find.text('3 nota(s) possuem prazo SAP anterior à previsão escolhida!'),
          findsOneWidget,
        );

        // Campo de motivo e chip de sugestão legíveis e funcionais
        expect(
          find.text('Motivo / Justificativa da Previsão (Opcional)'),
          findsOneWidget,
        );
        final chip = find.widgetWithText(ActionChip, 'Janela de desligamento');
        await tester.ensureVisible(chip);
        await tester.pumpAndSettle();
        await tester.tap(chip);
        await tester.pumpAndSettle();

        final motivoField = tester.widget<TextField>(find.byType(TextField));
        expect(motivoField.controller?.text, 'Janela de desligamento');

        // Rodapé Cancelar e Salvar Previsão alcançáveis (sem clicar em Salvar)
        final cancelarFinder = find.text('Cancelar');
        final salvarFinder = find.text('Salvar Previsão');
        expect(cancelarFinder, findsOneWidget);
        expect(salvarFinder, findsOneWidget);
        expect(tester.getRect(salvarFinder).bottom, lessThanOrEqualTo(844));

        // Fecha via Cancelar
        await tester.tap(cancelarFinder);
        await tester.pumpAndSettle();

        expect(find.byType(PrevisaoDialog), findsNothing);
        expect(resultadoPop, isNull);
        expect(erros, isEmpty, reason: erros.map((e) => e.exceptionAsString()).join('\n'));
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'lote em 390px escala 1.6 com teclado: sem overflow, campos/chips/risco legíveis e rodapé Cancelar/Salvar alcançável',
      (tester) async {
        final erros = capturarErrosFlutter();
        final now = DateTime.now();
        Object? resultadoPop = 'nao_fechado';

        await montarEAbrirDialog(
          tester,
          appTheme: AppTheme.light,
          viewport: const Size(390, 844),
          textScale: 1.6,
          keyboardHeight: 300,
          onOpen: (ctx) => PrevisaoDialog.showLote(
            ctx,
            notaSapIds: idsFicticiosLote,
            numeroPorNotaId: numerosFicticiosLote,
            vencimentoPorNotaId: criarVencimentosFicticiosLote(now),
          ),
          onResult: (value) => resultadoPop = value,
        );

        expect(find.byType(PrevisaoDialog), findsOneWidget);

        // Cabeçalho com quebra permitida e fechar presente
        final tituloFinder = find.text('Definir Previsão em Lote (3 notas)');
        expect(tituloFinder, findsOneWidget);
        expect(
          tester.widget<Text>(tituloFinder).overflow,
          isNot(TextOverflow.ellipsis),
        );
        expect(find.byTooltip('Fechar'), findsOneWidget);

        // Mês e Ano empilhados e acionáveis
        final dropdowns = find.byType(DropdownButtonFormField<int>);
        expect(dropdowns, findsNWidgets(2));
        expect(
          tester.getRect(dropdowns.last).top,
          greaterThanOrEqualTo(tester.getRect(dropdowns.first).bottom),
        );

        // Alerta de risco visível
        final alertaRisco = find.text(
          '2 nota(s) possuem prazo SAP anterior à previsão escolhida!',
        );
        await tester.ensureVisible(alertaRisco);
        await tester.pumpAndSettle();
        expect(alertaRisco, findsOneWidget);

        // Chip selecionável com zoom 1.6 + teclado aberto
        final chip = find.widgetWithText(ActionChip, 'Disponibilidade de equipe');
        await tester.ensureVisible(chip);
        await tester.pumpAndSettle();
        await tester.tap(chip);
        await tester.pumpAndSettle();
        expect(
          tester.widget<TextField>(find.byType(TextField)).controller?.text,
          'Disponibilidade de equipe',
        );

        // Rodapé Cancelar/Salvar alcançável acima do teclado (544px visíveis)
        final salvarFinder = find.text('Salvar Previsão');
        await tester.ensureVisible(salvarFinder);
        await tester.pumpAndSettle();
        expect(tester.getRect(salvarFinder).bottom, lessThanOrEqualTo(544));

        final cancelarFinder = find.text('Cancelar');
        await tester.ensureVisible(cancelarFinder);
        await tester.pumpAndSettle();
        expect(tester.getRect(cancelarFinder).bottom, lessThanOrEqualTo(544));

        // Fecha via Cancelar (nunca clica em Salvar)
        await tester.tap(cancelarFinder);
        await tester.pumpAndSettle();

        expect(find.byType(PrevisaoDialog), findsNothing);
        expect(resultadoPop, isNull);
        expect(erros, isEmpty, reason: erros.map((e) => e.exceptionAsString()).join('\n'));
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'modo individual visual (sem notaSapId) em 390px escalas 1.0 e 1.6: sem overflow, risco SIT-3/SIT-2 visível, chips e Fechar',
      (tester) async {
        final erros = capturarErrosFlutter();
        final anoBase = DateTime.now().year + 1;

        for (final scale in [1.0, 1.6]) {
          erros.clear();
          Object? resultadoPop = 'nao_fechado';

          await montarEAbrirDialog(
            tester,
            appTheme: AppTheme.light,
            viewport: const Size(390, 844),
            textScale: scale,
            onOpen: (ctx) => showDialog<bool>(
              context: ctx,
              barrierDismissible: false,
              builder: (_) => PrevisaoDialog(
                // notaSapId omitido (null) para evitar carregar histórico no servidor
                numeroNota: '9000123456',
                dataVencimento: DateTime(anoBase, 5, 15),
                mesAtual: 6,
                anoAtual: anoBase,
                isLote: false,
              ),
            ),
            onResult: (value) => resultadoPop = value,
          );

          expect(find.byType(PrevisaoDialog), findsOneWidget);

          // Título individual pode quebrar sem ellipsis
          final tituloFinder = find.text('Previsão de Atendimento — Nota 9000123456');
          expect(tituloFinder, findsOneWidget);
          expect(
            tester.widget<Text>(tituloFinder).overflow,
            isNot(TextOverflow.ellipsis),
          );

          // Mês e Ano empilhados
          final dropdowns = find.byType(DropdownButtonFormField<int>);
          expect(dropdowns, findsNWidgets(2));
          expect(
            tester.getRect(dropdowns.last).top,
            greaterThanOrEqualTo(tester.getRect(dropdowns.first).bottom),
          );

          // Risco SIT-3 visível inicialmente (Junho > Maio)
          final riscoSit3 = find.textContaining('Risco Crítico de Violação (SIT-3)');
          await tester.ensureVisible(riscoSit3);
          await tester.pumpAndSettle();
          expect(riscoSit3, findsOneWidget);

          // Altera mês para Maio (05) -> transição local para SIT-2 sem serviço
          final mesField = dropdowns.first;
          await tester.ensureVisible(mesField);
          await tester.pumpAndSettle();
          await tester.tap(mesField);
          await tester.pumpAndSettle();
          await tester.ensureVisible(find.text('Maio (05)').last);
          await tester.pumpAndSettle();
          await tester.tap(find.text('Maio (05)').last);
          await tester.pumpAndSettle();

          final riscoSit2 = find.textContaining('Risco de Incerteza Temporal (SIT-2)');
          await tester.ensureVisible(riscoSit2);
          await tester.pumpAndSettle();
          expect(riscoSit2, findsOneWidget);

          // Chip de motivo funciona e rótulo do histórico renderiza sem overflow
          final chip = find.widgetWithText(ActionChip, 'Alinhamento com cliente');
          await tester.ensureVisible(chip);
          await tester.pumpAndSettle();
          await tester.tap(chip);
          await tester.pumpAndSettle();
          expect(
            tester.widget<TextField>(find.byType(TextField)).controller?.text,
            'Alinhamento com cliente',
          );

          final historicoLabel = find.text('Histórico de Reprogramações (0)');
          await tester.ensureVisible(historicoLabel);
          await tester.pumpAndSettle();
          expect(historicoLabel, findsOneWidget);

          // Salvar Previsão visível, fecha pelo botão Fechar (X)
          expect(find.text('Salvar Previsão'), findsOneWidget);
          final fecharBtn = find.byTooltip('Fechar');
          await tester.ensureVisible(fecharBtn);
          await tester.pumpAndSettle();
          await tester.tap(fecharBtn);
          await tester.pumpAndSettle();

          expect(find.byType(PrevisaoDialog), findsNothing);
          expect(resultadoPop, isNull);
          expect(
            erros,
            isEmpty,
            reason: 'scale $scale: ${erros.map((e) => e.exceptionAsString()).join('\n')}',
          );
          expect(tester.takeException(), isNull);
        }
      },
    );

    testWidgets(
      'preserva Desktop Claro, AXIA e Escuro usando modo real via ThemeService (não via Brightness)',
      (tester) async {
        final erros = capturarErrosFlutter();
        final now = DateTime.now();

        // 1. Desktop Claro (1280px): preserva layout lado a lado e ellipsis no título
        erros.clear();
        await montarEAbrirDialog(
          tester,
          appTheme: AppTheme.light,
          viewport: const Size(1280, 800),
          textScale: 1.0,
          onOpen: (ctx) => PrevisaoDialog.showLote(
            ctx,
            notaSapIds: idsFicticiosLote,
            numeroPorNotaId: numerosFicticiosLote,
            vencimentoPorNotaId: criarVencimentosFicticiosLote(now),
          ),
        );

        var dropdowns = find.byType(DropdownButtonFormField<int>);
        var mesRect = tester.getRect(dropdowns.first);
        var anoRect = tester.getRect(dropdowns.last);
        expect((mesRect.top - anoRect.top).abs(), lessThan(4));
        expect(anoRect.left, greaterThan(mesRect.right));
        expect(
          tester.widget<DropdownButton<int>>(
            find.descendant(of: dropdowns.first, matching: find.byType(DropdownButton<int>)),
          ).isExpanded,
          isFalse,
        );
        expect(
          tester.widget<Text>(find.text('Definir Previsão em Lote (3 notas)')).overflow,
          TextOverflow.ellipsis,
        );

        await tester.tap(find.text('Cancelar'));
        await tester.pumpAndSettle();
        expect(erros, isEmpty, reason: erros.map((e) => e.exceptionAsString()).join('\n'));

        // 2. AXIA estreito (640px, Brightness.light, ThemeService = AppTheme.axia):
        // não ativa recorte Claro estreito (mantém mês/ano lado a lado)
        erros.clear();
        await montarEAbrirDialog(
          tester,
          appTheme: AppTheme.axia,
          viewport: const Size(640, 844),
          textScale: 1.0,
          onOpen: (ctx) => PrevisaoDialog.showLote(
            ctx,
            notaSapIds: idsFicticiosLote,
            numeroPorNotaId: numerosFicticiosLote,
            vencimentoPorNotaId: criarVencimentosFicticiosLote(now),
          ),
        );

        final dialogContextAxia = tester.element(find.byType(PrevisaoDialog));
        expect(Theme.of(dialogContextAxia).brightness, Brightness.light);
        expect(ThemeService.getCurrentTheme(), AppTheme.axia);

        dropdowns = find.byType(DropdownButtonFormField<int>);
        mesRect = tester.getRect(dropdowns.first);
        anoRect = tester.getRect(dropdowns.last);
        expect((mesRect.top - anoRect.top).abs(), lessThan(4));
        expect(anoRect.left, greaterThan(mesRect.right));
        expect(
          tester.widget<DropdownButton<int>>(
            find.descendant(of: dropdowns.first, matching: find.byType(DropdownButton<int>)),
          ).isExpanded,
          isFalse,
        );

        await tester.tap(find.text('Cancelar'));
        await tester.pumpAndSettle();
        expect(erros, isEmpty, reason: erros.map((e) => e.exceptionAsString()).join('\n'));

        // 3. Escuro estreito (640px, ThemeService = AppTheme.dark): preserva layout original
        erros.clear();
        await montarEAbrirDialog(
          tester,
          appTheme: AppTheme.dark,
          viewport: const Size(640, 844),
          textScale: 1.0,
          onOpen: (ctx) => PrevisaoDialog.showLote(
            ctx,
            notaSapIds: idsFicticiosLote,
            numeroPorNotaId: numerosFicticiosLote,
            vencimentoPorNotaId: criarVencimentosFicticiosLote(now),
          ),
        );

        expect(ThemeService.getCurrentTheme(), AppTheme.dark);
        dropdowns = find.byType(DropdownButtonFormField<int>);
        mesRect = tester.getRect(dropdowns.first);
        anoRect = tester.getRect(dropdowns.last);
        expect((mesRect.top - anoRect.top).abs(), lessThan(4));
        expect(anoRect.left, greaterThan(mesRect.right));
        expect(
          tester.widget<DropdownButton<int>>(
            find.descendant(of: dropdowns.first, matching: find.byType(DropdownButton<int>)),
          ).isExpanded,
          isFalse,
        );

        await tester.tap(find.text('Cancelar'));
        await tester.pumpAndSettle();
        expect(erros, isEmpty, reason: erros.map((e) => e.exceptionAsString()).join('\n'));

        // 4. Claro estreito na mesma largura (640px, ThemeService = AppTheme.light):
        // ativa recorte Claro estreito (contraste direto com AXIA em Brightness.light)
        erros.clear();
        await montarEAbrirDialog(
          tester,
          appTheme: AppTheme.light,
          viewport: const Size(640, 844),
          textScale: 1.0,
          onOpen: (ctx) => PrevisaoDialog.showLote(
            ctx,
            notaSapIds: idsFicticiosLote,
            numeroPorNotaId: numerosFicticiosLote,
            vencimentoPorNotaId: criarVencimentosFicticiosLote(now),
          ),
        );

        expect(ThemeService.getCurrentTheme(), AppTheme.light);
        dropdowns = find.byType(DropdownButtonFormField<int>);
        mesRect = tester.getRect(dropdowns.first);
        anoRect = tester.getRect(dropdowns.last);
        expect(anoRect.top, greaterThanOrEqualTo(mesRect.bottom));
        expect(
          tester.widget<DropdownButton<int>>(
            find.descendant(of: dropdowns.first, matching: find.byType(DropdownButton<int>)),
          ).isExpanded,
          isTrue,
        );

        await tester.tap(find.text('Cancelar'));
        await tester.pumpAndSettle();
        expect(erros, isEmpty, reason: erros.map((e) => e.exceptionAsString()).join('\n'));
      },
    );

    testWidgets(
      'preserva foco real e texto do motivo ao variar viewInsets (0 -> 300 -> 0) em 360px escala 1.6, com folga no topo de Mês e rodapé alcançável',
      (tester) async {
        final erros = capturarErrosFlutter();
        final now = DateTime.now();
        final keyboardInsets = ValueNotifier<double>(0);
        addTearDown(keyboardInsets.dispose);
        Object? resultadoPop = 'nao_fechado';

        await montarEAbrirDialog(
          tester,
          appTheme: AppTheme.light,
          viewport: const Size(360, 800),
          textScale: 1.6,
          keyboardInsets: keyboardInsets,
          onOpen: (ctx) => PrevisaoDialog.showLote(
            ctx,
            notaSapIds: idsFicticiosLote,
            numeroPorNotaId: numerosFicticiosLote,
            vencimentoPorNotaId: criarVencimentosFicticiosLote(now),
          ),
          onResult: (value) => resultadoPop = value,
        );

        expect(find.byType(PrevisaoDialog), findsOneWidget);

        // Folga no topo do conteúdo rolável evitando corte do rótulo flutuante "Mês de Atendimento"
        final scrollRect = tester.getRect(find.byType(SingleChildScrollView));
        final headerDividerRect = tester.getRect(find.byType(Divider).first);
        final mesFieldRect = tester.getRect(find.byType(DropdownButtonFormField<int>).first);
        expect(mesFieldRect.top, greaterThanOrEqualTo(scrollRect.top + 16));
        expect(mesFieldRect.top - headerDividerRect.bottom, greaterThanOrEqualTo(8));

        // Foca o campo de motivo e digita texto antes da abertura do teclado
        final textFieldFinder = find.byType(TextField);
        await tester.ensureVisible(textFieldFinder);
        await tester.pumpAndSettle();
        await tester.tap(textFieldFinder);
        await tester.pumpAndSettle();
        await tester.enterText(textFieldFinder, 'Janela confirmada com operação');
        await tester.pumpAndSettle();

        final editableAntes = tester.state<EditableTextState>(find.byType(EditableText));
        expect(editableAntes.widget.focusNode.hasFocus, isTrue);
        expect(
          tester.widget<TextField>(textFieldFinder).controller?.text,
          'Janela confirmada com operação',
        );

        // Teclado abre (viewInsets.bottom cresce para 300): hierarquia estável preserva foco e texto
        keyboardInsets.value = 300;
        await tester.pumpAndSettle();

        final editableComTeclado = tester.state<EditableTextState>(find.byType(EditableText));
        expect(identical(editableComTeclado, editableAntes), isTrue);
        expect(editableComTeclado.widget.focusNode.hasFocus, isTrue);
        expect(
          tester.widget<TextField>(textFieldFinder).controller?.text,
          'Janela confirmada com operação',
        );

        // Rodapé permanece fora da rolagem e alcançável acima do teclado (800 - 300 = 500)
        final salvarFinder = find.text('Salvar Previsão');
        final cancelarFinder = find.text('Cancelar');
        expect(salvarFinder, findsOneWidget);
        expect(cancelarFinder, findsOneWidget);
        expect(tester.getRect(salvarFinder).bottom, lessThanOrEqualTo(500));
        expect(tester.getRect(cancelarFinder).bottom, lessThanOrEqualTo(500));

        // Teclado recolhe (viewInsets.bottom volta a 0): foco e texto continuam preservados
        keyboardInsets.value = 0;
        await tester.pumpAndSettle();

        final editableSemTeclado = tester.state<EditableTextState>(find.byType(EditableText));
        expect(identical(editableSemTeclado, editableAntes), isTrue);
        expect(editableSemTeclado.widget.focusNode.hasFocus, isTrue);
        expect(
          tester.widget<TextField>(textFieldFinder).controller?.text,
          'Janela confirmada com operação',
        );

        // Fecha via Cancelar (nunca clica em Salvar e não aciona serviço)
        await tester.tap(cancelarFinder);
        await tester.pumpAndSettle();

        expect(find.byType(PrevisaoDialog), findsNothing);
        expect(resultadoPop, isNull);
        expect(erros, isEmpty, reason: erros.map((e) => e.exceptionAsString()).join('\n'));
        expect(tester.takeException(), isNull);
      },
    );
  });
}
