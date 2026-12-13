import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:task2026/design_system/taskflow_design_system.dart';
import 'package:task2026/features/chat_feedback/presentation/widgets/chat_feedback_form.dart';

const Map<String, dynamic> _notaFixture = {
  'id': 'nota-fixture-001',
  'nota': '10045892',
  'descricao': 'Inspeção termográfica no barramento principal da subestação',
};

const Map<String, dynamic> _ordemFixture = {
  'id': 'ordem-fixture-002',
  'ordem': '40081234',
  'descricao': 'Substituição preventiva de isolador polimérico na fase B',
};

Future<void> _pumpFeedbackForm(
  WidgetTester tester, {
  required Map<String, dynamic> itemInfo,
  required String refType,
  required ValueChanged<Map<String, dynamic>> onChanged,
  Map<String, dynamic>? initialData,
  double width = 360,
  double height = 640,
  double textScale = 1.6,
  double keyboardHeight = 0,
  ThemeData? theme,
}) async {
  tester.view.physicalSize = Size(width, height);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);

  await tester.pumpWidget(
    MaterialApp(
      theme: theme ?? TaskFlowTheme.light(),
      home: Builder(
        builder: (context) {
          final mediaQuery = MediaQuery.of(context);
          return MediaQuery(
            data: mediaQuery.copyWith(
              textScaler: TextScaler.linear(textScale),
              viewInsets: EdgeInsets.only(bottom: keyboardHeight),
            ),
            child: Scaffold(
              body: SafeArea(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.all(16),
                  child: ChatFeedbackForm(
                    key: UniqueKey(),
                    itemInfo: itemInfo,
                    refType: refType,
                    initialData: initialData,
                    onChanged: onChanged,
                  ),
                ),
              ),
            ),
          );
        },
      ),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  group('ChatFeedbackForm — Tema Claro (UI-CHAT-002)', () {
    testWidgets(
      'Nota em 360px com texto 1.6 e teclado aberto renderiza sem overflow, com rótulos legíveis, empilhamento compacto e área de toque >= 48px',
      (tester) async {
        final claroColors = TaskFlowThemeExtension.light().colors;

        await _pumpFeedbackForm(
          tester,
          itemInfo: _notaFixture,
          refType: 'NOTA',
          initialData: const {
            'status': 'PARCIAL',
            'percentual': 45,
            'motivoNaoExecucao': 'Impedimento operacional',
            'comentario': 'Aguardando liberação da manobra',
          },
          onChanged: (_) {},
          width: 360,
          height: 640,
          textScale: 1.6,
          keyboardHeight: 260,
        );

        expect(tester.takeException(), isNull);
        expect(find.text('Nota 10045892'), findsOneWidget);
        expect(
          find.text(
            'Inspeção termográfica no barramento principal da subestação',
          ),
          findsOneWidget,
        );
        expect(find.text('Executado?'), findsOneWidget);
        expect(find.text('PARCIAL'), findsOneWidget);
        expect(find.text('% Execução:'), findsOneWidget);
        expect(find.text('45%'), findsOneWidget);
        expect(find.text('Motivo'), findsOneWidget);
        expect(find.text('Impedimento operacional'), findsOneWidget);
        expect(find.text('Comentário / Observação (opcional)'), findsOneWidget);

        final statusLabelRect = tester.getRect(find.text('Executado?'));
        final statusDropdownFinder = find.byKey(
          const ValueKey('chat_feedback_status_dropdown'),
        );
        final statusDropdownRect = tester.getRect(statusDropdownFinder);
        expect(
          statusDropdownRect.top,
          greaterThanOrEqualTo(statusLabelRect.bottom),
        );

        final sliderLabelRect = tester.getRect(find.text('% Execução:'));
        final sliderFinder = find.byKey(
          const ValueKey('chat_feedback_percent_slider'),
        );
        final sliderRect = tester.getRect(sliderFinder);
        expect(sliderRect.top, greaterThanOrEqualTo(sliderLabelRect.bottom));

        final motivoFinder = find.byKey(
          const ValueKey('chat_feedback_motivo_dropdown'),
        );
        final commentFinder = find.byKey(
          const ValueKey('chat_feedback_comment_field'),
        );

        expect(tester.getSize(statusDropdownFinder).height, greaterThanOrEqualTo(48));
        expect(tester.getSize(sliderFinder).height, greaterThanOrEqualTo(48));
        expect(tester.getSize(motivoFinder).height, greaterThanOrEqualTo(48));
        expect(tester.getSize(commentFinder).height, greaterThanOrEqualTo(48));

        final card = tester.widget<Card>(find.byType(Card));
        expect(card.color, claroColors.surface);
        expect(card.elevation, 0);
        final shape = card.shape as RoundedRectangleBorder;
        expect(shape.side.color, claroColors.borderDefault);
      },
    );

    testWidgets(
      'Ordem em 390px com texto 1.6 e espaço reduzido renderiza sem overflow e mantém rótulos reconhecíveis',
      (tester) async {
        await _pumpFeedbackForm(
          tester,
          itemInfo: _ordemFixture,
          refType: 'ORDEM',
          initialData: const {
            'status': 'PARCIAL',
            'percentual': 60,
            'motivoNaoExecucao': 'Falta de material',
            'comentario': '',
          },
          onChanged: (_) {},
          width: 390,
          height: 620,
          textScale: 1.6,
          keyboardHeight: 240,
        );

        expect(tester.takeException(), isNull);
        expect(find.text('Ordem 40081234'), findsOneWidget);
        expect(
          find.text('Substituição preventiva de isolador polimérico na fase B'),
          findsOneWidget,
        );
        expect(find.text('Executado?'), findsOneWidget);
        expect(find.text('% Execução:'), findsOneWidget);
        expect(find.text('60%'), findsOneWidget);
        expect(find.text('Motivo'), findsOneWidget);
        expect(find.text('Falta de material'), findsOneWidget);
        expect(find.text('Comentário / Observação (opcional)'), findsOneWidget);
      },
    );

    testWidgets(
      'Campos interativos exibem foco visível com borderFocus TFDS no tema Claro',
      (tester) async {
        final claroColors = TaskFlowThemeExtension.light().colors;

        await _pumpFeedbackForm(
          tester,
          itemInfo: _notaFixture,
          refType: 'NOTA',
          initialData: const {
            'status': 'PARCIAL',
            'percentual': 30,
          },
          onChanged: (_) {},
          width: 390,
          height: 844,
          textScale: 1.2,
        );

        final statusDropdownFinder = find.byKey(
          const ValueKey('chat_feedback_status_dropdown'),
        );
        final statusDropdown = tester.widget<DropdownButton<String>>(
          statusDropdownFinder,
        );
        statusDropdown.focusNode!.requestFocus();
        await tester.pump();
        await tester.pump();
        expect(statusDropdown.focusNode!.hasFocus, isTrue);
        final statusDecorator = tester.widget<InputDecorator>(
          find
              .ancestor(
                of: statusDropdownFinder,
                matching: find.byType(InputDecorator),
              )
              .first,
        );
        expect(statusDecorator.isFocused, isTrue);
        final statusFocusedBorder =
            statusDecorator.decoration.focusedBorder as OutlineInputBorder;
        expect(statusFocusedBorder.borderSide.color, claroColors.borderFocus);
        expect(statusFocusedBorder.borderSide.width, 2.0);

        final sliderFinder = find.byKey(
          const ValueKey('chat_feedback_percent_slider'),
        );
        final slider = tester.widget<Slider>(sliderFinder);
        slider.focusNode!.requestFocus();
        await tester.pump();
        await tester.pump();
        expect(slider.focusNode!.hasFocus, isTrue);
        final sliderContainer = tester.widget<Container>(
          find.byKey(const ValueKey('chat_feedback_percent_slider_container')),
        );
        final sliderDecoration = sliderContainer.decoration as BoxDecoration;
        final sliderBorder = sliderDecoration.border as Border;
        expect(sliderBorder.top.color, claroColors.borderFocus);
        expect(sliderBorder.top.width, 2.0);

        final motivoFinder = find.byKey(
          const ValueKey('chat_feedback_motivo_dropdown'),
        );
        final motivoInnerDropdown = tester.widget<DropdownButton<String>>(
          find.descendant(
            of: motivoFinder,
            matching: find.byType(DropdownButton<String>),
          ),
        );
        motivoInnerDropdown.focusNode!.requestFocus();
        await tester.pump();
        await tester.pump();
        expect(motivoInnerDropdown.focusNode!.hasFocus, isTrue);
        final motivoDecorator = tester.widget<InputDecorator>(
          find.descendant(
            of: motivoFinder,
            matching: find.byType(InputDecorator),
          ),
        );
        expect(motivoDecorator.isFocused, isTrue);
        final motivoFocusedBorder =
            motivoDecorator.decoration.focusedBorder as OutlineInputBorder;
        expect(motivoFocusedBorder.borderSide.color, claroColors.borderFocus);
        expect(motivoFocusedBorder.borderSide.width, 2.0);

        final commentFinder = find.byKey(
          const ValueKey('chat_feedback_comment_field'),
        );
        await tester.ensureVisible(commentFinder);
        await tester.tap(commentFinder);
        await tester.pump();
        await tester.pump();
        final commentField = tester.widget<TextField>(commentFinder);
        expect(commentField.focusNode!.hasFocus, isTrue);
        final commentFocusedBorder =
            commentField.decoration!.focusedBorder as OutlineInputBorder;
        expect(commentFocusedBorder.borderSide.color, claroColors.borderFocus);
        expect(commentFocusedBorder.borderSide.width, 2.0);
      },
    );

    testWidgets(
      'Preserva inicialização com fixture e transições SIM, NÃO, PARCIAL/slider, motivo e comentário no payload callback',
      (tester) async {
        final List<Map<String, dynamic>> payloads = [];

        await _pumpFeedbackForm(
          tester,
          itemInfo: _ordemFixture,
          refType: 'ORDEM',
          onChanged: (payload) => payloads.add(Map<String, dynamic>.from(payload)),
          width: 390,
          height: 844,
          textScale: 1.6,
        );

        final statusDropdownFinder = find.byKey(
          const ValueKey('chat_feedback_status_dropdown'),
        );
        final sliderFinder = find.byKey(
          const ValueKey('chat_feedback_percent_slider'),
        );
        final motivoFinder = find.byKey(
          const ValueKey('chat_feedback_motivo_dropdown'),
        );
        final commentFinder = find.byKey(
          const ValueKey('chat_feedback_comment_field'),
        );

        // Estado inicial padrão
        expect(find.text('NÃO INFORMADO'), findsOneWidget);
        expect(sliderFinder, findsNothing);
        expect(motivoFinder, findsNothing);

        // 1) Transição para SIM (percentual 100, motivo null)
        await tester.ensureVisible(statusDropdownFinder);
        await tester.tap(statusDropdownFinder);
        await tester.pumpAndSettle();
        expect(find.text('NÃO INFORMADO'), findsWidgets);
        expect(find.text('SIM'), findsOneWidget);
        expect(find.text('NÃO'), findsOneWidget);
        expect(find.text('PARCIAL'), findsOneWidget);

        await tester.tap(find.text('SIM').last);
        await tester.pumpAndSettle();

        expect(payloads, isNotEmpty);
        expect(payloads.last, {
          'status': 'SIM',
          'percentual': 100.0,
          'motivoNaoExecucao': null,
          'comentario': '',
        });
        expect(
          payloads.last.keys.toSet(),
          {'status', 'percentual', 'motivoNaoExecucao', 'comentario'},
        );
        expect(sliderFinder, findsNothing);
        expect(motivoFinder, findsNothing);

        // 2) Transição para NÃO (percentual 0, exibe Motivo sem Slider)
        await tester.ensureVisible(statusDropdownFinder);
        await tester.tap(statusDropdownFinder);
        await tester.pumpAndSettle();
        await tester.tap(find.text('NÃO').last);
        await tester.pumpAndSettle();

        expect(payloads.last, {
          'status': 'NÃO',
          'percentual': 0.0,
          'motivoNaoExecucao': null,
          'comentario': '',
        });
        expect(sliderFinder, findsNothing);
        expect(motivoFinder, findsOneWidget);

        // Seleção do motivo em NÃO
        await tester.ensureVisible(motivoFinder);
        await tester.tap(motivoFinder);
        await tester.pumpAndSettle();
        await tester.tap(find.text('Falta de material').last);
        await tester.pumpAndSettle();

        expect(payloads.last, {
          'status': 'NÃO',
          'percentual': 0.0,
          'motivoNaoExecucao': 'Falta de material',
          'comentario': '',
        });

        // 3) Transição para PARCIAL (exibe Slider e mantém Motivo)
        await tester.ensureVisible(statusDropdownFinder);
        await tester.tap(statusDropdownFinder);
        await tester.pumpAndSettle();
        await tester.tap(find.text('PARCIAL').last);
        await tester.pumpAndSettle();

        expect(payloads.last, {
          'status': 'PARCIAL',
          'percentual': 0.0,
          'motivoNaoExecucao': 'Falta de material',
          'comentario': '',
        });
        expect(sliderFinder, findsOneWidget);
        expect(motivoFinder, findsOneWidget);

        // Interação com o Slider em PARCIAL
        await tester.ensureVisible(sliderFinder);
        await tester.pumpAndSettle();
        final sliderRect = tester.getRect(sliderFinder);
        await tester.tapAt(sliderRect.center);
        await tester.pumpAndSettle();

        final updatedPercent = payloads.last['percentual'] as double;
        expect(updatedPercent, inInclusiveRange(45.0, 55.0));
        expect(find.text('${updatedPercent.round()}%'), findsOneWidget);
        expect(payloads.last, {
          'status': 'PARCIAL',
          'percentual': updatedPercent,
          'motivoNaoExecucao': 'Falta de material',
          'comentario': '',
        });

        // Alteração do motivo em PARCIAL
        await tester.ensureVisible(motivoFinder);
        await tester.tap(motivoFinder);
        await tester.pumpAndSettle();
        await tester.tap(find.text('Impedimento operacional').last);
        await tester.pumpAndSettle();

        expect(payloads.last, {
          'status': 'PARCIAL',
          'percentual': updatedPercent,
          'motivoNaoExecucao': 'Impedimento operacional',
          'comentario': '',
        });

        // 4) Preenchimento do comentário
        await tester.ensureVisible(commentFinder);
        await tester.enterText(
          commentFinder,
          'Executado parcialmente por chuva no trecho',
        );
        await tester.pumpAndSettle();

        expect(payloads.last, {
          'status': 'PARCIAL',
          'percentual': updatedPercent,
          'motivoNaoExecucao': 'Impedimento operacional',
          'comentario': 'Executado parcialmente por chuva no trecho',
        });

        // 5) Retorno para SIM zera motivo, define percentual 100 e preserva comentário
        await tester.ensureVisible(statusDropdownFinder);
        await tester.tap(statusDropdownFinder);
        await tester.pumpAndSettle();
        await tester.tap(find.text('SIM').last);
        await tester.pumpAndSettle();

        expect(payloads.last, {
          'status': 'SIM',
          'percentual': 100.0,
          'motivoNaoExecucao': null,
          'comentario': 'Executado parcialmente por chuva no trecho',
        });
        expect(sliderFinder, findsNothing);
        expect(motivoFinder, findsNothing);
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'Conserva disposição em Row no Desktop e preserva temas Escuro e Axia',
      (tester) async {
        await _pumpFeedbackForm(
          tester,
          itemInfo: _notaFixture,
          refType: 'NOTA',
          initialData: const {
            'status': 'PARCIAL',
            'percentual': 50,
            'motivoNaoExecucao': 'Falta de tempo',
            'comentario': 'Retornar amanhã',
          },
          onChanged: (_) {},
          width: 1024,
          height: 768,
          textScale: 1.0,
        );

        expect(tester.takeException(), isNull);
        final statusLabelRect = tester.getRect(find.text('Executado?'));
        final statusDropdownRect = tester.getRect(
          find.byKey(const ValueKey('chat_feedback_status_dropdown')),
        );
        expect(statusDropdownRect.left, greaterThan(statusLabelRect.right));

        final sliderLabelRect = tester.getRect(find.text('% Execução:'));
        final sliderRect = tester.getRect(
          find.byKey(const ValueKey('chat_feedback_percent_slider')),
        );
        expect(sliderRect.left, greaterThan(sliderLabelRect.right));

        // Tema Escuro
        await _pumpFeedbackForm(
          tester,
          itemInfo: _ordemFixture,
          refType: 'ORDEM',
          initialData: const {'status': 'NÃO', 'percentual': 0},
          onChanged: (_) {},
          width: 1024,
          height: 768,
          textScale: 1.0,
          theme: TaskFlowTheme.dark(),
        );
        expect(tester.takeException(), isNull);
        final darkCard = tester.widget<Card>(find.byType(Card));
        expect(darkCard.color, TaskFlowThemeExtension.dark().colors.surface);
        expect(darkCard.elevation, 2);

        // Tema Axia
        await _pumpFeedbackForm(
          tester,
          itemInfo: _ordemFixture,
          refType: 'ORDEM',
          initialData: const {'status': 'NÃO', 'percentual': 0},
          onChanged: (_) {},
          width: 1024,
          height: 768,
          textScale: 1.0,
          theme: TaskFlowTheme.axia(),
        );
        expect(tester.takeException(), isNull);
        final axiaCard = tester.widget<Card>(find.byType(Card));
        expect(axiaCard.color, TaskFlowThemeExtension.axia().colors.surface);
        expect(axiaCard.elevation, 2);
      },
    );
  });
}
