import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:task2026/config/supabase_config.dart';
import 'package:task2026/design_system/taskflow_design_system.dart';
import 'package:task2026/features/apoios_operacionais/presentation/task_apoio_ui_controller.dart';
import 'package:task2026/features/apoios_operacionais/presentation/widgets/task_apoio_view_section.dart';
import 'package:task2026/models/task.dart';
import 'package:task2026/widgets/anexos_section.dart';
import 'package:task2026/widgets/task_view_dialog.dart';

double _wcagContrastRatio(Color a, Color b) {
  final l1 = a.computeLuminance();
  final l2 = b.computeLuminance();
  final brightest = math.max(l1, l2);
  final darkest = math.min(l1, l2);
  return (brightest + 0.05) / (darkest + 0.05);
}

Task _buildLongFixtureTask() {
  return Task(
    id: 'task-ui-ativ-011-fixture-longa',
    status: 'PROG',
    regional: 'REGIONAL NORDESTE OPERACIONAL AMPLIADA — SETOR NORTE',
    divisao: 'NEPTRFMT — MANUTENÇÃO DE SUBESTAÇÕES E LINHAS 230KV',
    segmento: 'MANUTENÇÃO PREVENTIVA DE EQUIPAMENTOS DE ALTA TENSÃO',
    locais: const [
      'SUBESTAÇÃO TERESINA NORTE 230/69KV — SETOR A',
      'SUBESTAÇÃO PIRIPIRI II — PÁTIO DE MANOBRAS',
      'SUBESTAÇÃO BOA ESPERANÇA — BARRAMENTO PRINCIPAL',
    ],
    tipo: 'Manutenção Preventiva 230kV',
    tarefa:
        'TSD: Manutenção preventiva completa no transformador de potência '
        '05T2/TSD 230/69kV com substituição de para-raios, ensaio dielétrico, '
        'inspeção termográfica detalhada e coordenação de desligamento programado',
    ordem: '400098765432-MP-TSD-230KV-TRANSFORMADOR-05T2-ETAPA-COMPLETA',
    si: 'SI-2026-0098745-DESLIGAMENTO-PROGRAMADO-230KV',
    precisaSi: true,
    prioridade: 'Alta — Crítica',
    equipes: const [
      'EQUIPE DE MANUTENÇÃO PESADA SUBESTAÇÕES 230KV',
      'EQUIPE DE PROTEÇÃO AUTOMAÇÃO E CONTROLE REGIONAL',
    ],
    executores: const [
      'JOÃO PEDRO DA SILVA FERREIRA',
      'MARCOS PAULO OLIVEIRA SANTOS',
      'ANA CLARA MENDES ALBUQUERQUE',
      'CARLOS EDUARDO NOGUEIRA LIMA',
    ],
    coordenador: 'ENG. LEONARDO HENRIQUE CAVALCANTE DE ALBUQUERQUE',
    frota: 'VIATURA 4X4 MUNCK-014 · CAMINHÃO CESTO AÉREO-027',
    observacoes:
        'Etapa 1: confirmar bloqueio elétrico, aterramento temporário e liberação '
        'junto ao centro de operação regional antes do início dos ensaios.\n\n'
        'Etapa 2: registrar leituras de resistência de isolamento, relação de '
        'transformação e termografia pós-energização para anexar evidências '
        'completas na atividade e alinhar apoios operacionais entre equipes.',
    parentId: 'task-pai-2026-subestacao-tsd-001',
    dataInicio: DateTime(2026, 12, 10),
    dataFim: DateTime(2026, 12, 18),
  );
}

Task _buildExtraLongTitleFixtureTask() {
  return _buildLongFixtureTask().copyWith(
    tarefa:
        'TSD: Manutenção preventiva completa no transformador de potência '
        '05T2/TSD 230/69kV com substituição de para-raios, ensaio dielétrico, '
        'inspeção termográfica detalhada, revisão de buchas capacitivas, '
        'calibração de relés de proteção e coordenação de desligamento '
        'programado até a liberação final do barramento 230kV',
  );
}

Future<void> _openTaskViewDialogClaro(
  WidgetTester tester, {
  required Size viewportSize,
  required Task task,
  required TaskApoioUiController apoioController,
  double textScale = 1.6,
  EdgeInsets viewInsets = EdgeInsets.zero,
  double? constrainedChildWidth,
  Function(Task)? onEdit,
  Function(Task)? onUpdated,
}) async {
  SharedPreferences.setMockInitialValues({});
  tester.view.physicalSize = viewportSize;
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);

  await tester.pumpWidget(
    MaterialApp(
      theme: TaskFlowTheme.light(),
      builder: (context, child) {
        final media = MediaQuery.of(context);
        return MediaQuery(
          data: media.copyWith(
            textScaler: TextScaler.linear(textScale),
            viewInsets: viewInsets,
          ),
          child: child!,
        );
      },
      home: Scaffold(
        body: Builder(
          builder: (context) {
            if (constrainedChildWidth != null) {
              return Center(
                child: SizedBox(
                  width: constrainedChildWidth,
                  height: viewportSize.height,
                  child: TaskViewDialog(
                    task: task,
                    onEdit: onEdit,
                    onUpdated: onUpdated,
                    apoioController: apoioController,
                  ),
                ),
              );
            }
            return Center(
              child: ElevatedButton(
                onPressed: () {
                  showDialog<void>(
                    context: context,
                    builder: (_) => TaskViewDialog(
                      task: task,
                      onEdit: onEdit,
                      onUpdated: onUpdated,
                      apoioController: apoioController,
                    ),
                  );
                },
                child: const Text('Abrir Detalhes'),
              ),
            );
          },
        ),
      ),
    ),
  );

  if (constrainedChildWidth == null) {
    await tester.tap(find.text('Abrir Detalhes'));
    await tester.pump(); // primeira frame da transição de entrada do DialogRoute
  }
  await tester.pump(const Duration(milliseconds: 300));
  await tester.pump(const Duration(milliseconds: 100));
}

Future<void> _closeDialogViaFooter(WidgetTester tester) async {
  final footerCloseFinder = _footerCloseButtonFinder();
  expect(footerCloseFinder, findsOneWidget);
  expect(
    footerCloseFinder.hitTestable(),
    findsOneWidget,
    reason: 'Botão Fechar do rodapé deve ser atingível por hit-test real',
  );

  await tester.tap(footerCloseFinder);
  await tester.pump(); // primeira frame da transição de fechamento
  await tester.pumpAndSettle();

  expect(find.byType(TaskViewDialog), findsNothing);
  expect(tester.takeException(), isNull);
}

Finder _exactTextWidgetFinder(String text) {
  return find.byWidgetPredicate(
    (widget) => widget is Text && widget.data == text,
  );
}

Finder _findStyledContainerForText(Finder textFinder) {
  return find.ancestor(
    of: textFinder,
    matching: find.byWidgetPredicate((widget) {
      if (widget is! Container) return false;
      final decoration = widget.decoration;
      return decoration is BoxDecoration && decoration.color != null;
    }),
  );
}

Color _resolveAncestorBackgroundColor(WidgetTester tester, Finder textFinder) {
  final containerFinder = _findStyledContainerForText(textFinder);
  expect(containerFinder, findsWidgets);
  final container = tester.widget<Container>(containerFinder.first);
  return (container.decoration! as BoxDecoration).color!;
}

void _expectLightBadgeSemanticsAndStyling(
  WidgetTester tester, {
  required String label,
  required IconData expectedIcon,
  required Color expectedTextColor,
  required Color expectedBackgroundColor,
  required double expectedTextScale,
  required String reason,
}) {
  final tooltipFinder = find.byTooltip(label);
  expect(tooltipFinder, findsOneWidget, reason: 'Tooltip ausente em $reason');

  final textFinder = find.descendant(
    of: tooltipFinder,
    matching: _exactTextWidgetFinder(label),
  );
  expect(textFinder, findsOneWidget, reason: 'Texto ausente em $reason');

  final textWidget = tester.widget<Text>(textFinder);
  expect(
    textWidget.softWrap,
    isTrue,
    reason: 'Quebra de linha ausente em $reason',
  );
  expect(
    textWidget.style?.color,
    equals(expectedTextColor),
    reason: 'Cor do texto em $reason',
  );
  expect(
    MediaQuery.textScalerOf(tester.element(textFinder)).scale(1.0),
    closeTo(expectedTextScale, 0.01),
    reason: 'Escala de texto não deve ser reduzida em $reason',
  );
  expect(
    find.ancestor(
      of: textFinder,
      matching: find.byWidgetPredicate(
        (widget) =>
            widget is SingleChildScrollView &&
            widget.scrollDirection == Axis.horizontal,
      ),
    ),
    findsNothing,
    reason: 'Etiqueta Claro não deve depender de rolagem horizontal em $reason',
  );

  final containerFinder = _findStyledContainerForText(textFinder);
  expect(containerFinder, findsWidgets, reason: 'Container pai ausente em $reason');
  final container = tester.widget<Container>(containerFinder.first);
  final bg = (container.decoration! as BoxDecoration).color!;
  expect(
    bg,
    equals(expectedBackgroundColor),
    reason: 'Cor de fundo semântica em $reason',
  );

  final iconFinder = find.descendant(
    of: containerFinder.first,
    matching: find.byIcon(expectedIcon),
  );
  expect(iconFinder, findsOneWidget, reason: 'Ícone esperado em $reason');
  final iconWidget = tester.widget<Icon>(iconFinder);
  expect(
    iconWidget.color,
    equals(expectedTextColor),
    reason: 'Cor do ícone em $reason',
  );
}

void _expectNoEditActionForCommonUser(
  WidgetTester tester, {
  required bool expectApoioReadOnly,
}) {
  expect(
    find.text('Editar Tarefa'),
    findsNothing,
    reason: 'Usuário comum não deve visualizar a ação Editar Tarefa',
  );
  expect(
    find.byIcon(Icons.edit_outlined),
    findsNothing,
    reason: 'Ícone de edição não deve ser exibido para usuário comum',
  );
  if (expectApoioReadOnly) {
    final apoioSection = tester.widget<TaskApoioViewSection>(
      find.byType(TaskApoioViewSection),
    );
    expect(
      apoioSection.podeEditar,
      isFalse,
      reason: 'Apoios Operacionais deve permanecer somente leitura sem onEdit',
    );
  }
}

void _expectDesktopSideChatLayout(WidgetTester tester) {
  expect(find.byTooltip('Ocultar coluna do Chat'), findsOneWidget);

  final chatTitleFinder = find.text('Chat da Atividade');
  expect(chatTitleFinder, findsOneWidget);

  final sideChatBoxFinder = find.ancestor(
    of: chatTitleFinder,
    matching: find.byWidgetPredicate(
      (widget) => widget is SizedBox && widget.width == 370,
    ),
  );
  expect(
    sideChatBoxFinder,
    findsOneWidget,
    reason: 'Coluna lateral do chat deve manter largura de 370px no desktop',
  );

  final detailsRect = tester.getRect(_detailsScrollViewFinder());
  final sideChatRect = tester.getRect(sideChatBoxFinder);

  expect(
    detailsRect.width,
    greaterThan(600),
    reason: 'Área principal de detalhes deve manter largura útil ampla no desktop',
  );
  expect(
    detailsRect.height,
    greaterThan(300),
    reason: 'Área principal de detalhes deve manter altura útil no desktop',
  );
  expect(
    sideChatRect.width,
    closeTo(370, 1.0),
    reason: 'Largura da coluna lateral do chat no desktop',
  );
  expect(
    sideChatRect.left,
    greaterThanOrEqualTo(detailsRect.right),
    reason: 'Chat lateral deve ficar à direita da área de detalhes no desktop',
  );
  expect(
    sideChatRect.top,
    closeTo(detailsRect.top, 1.0),
    reason: 'Topo do chat lateral deve alinhar com a área de detalhes',
  );
  expect(
    sideChatRect.bottom,
    closeTo(detailsRect.bottom, 1.0),
    reason: 'Base do chat lateral deve alinhar com a área de detalhes',
  );
}

void _expectRenderedTextContrastAtLeast(
  WidgetTester tester, {
  required Finder textFinder,
  required double minRatio,
  required String reason,
  Color? expectedTextColor,
  Color? forbiddenTextColor,
  bool requireNonWhiteSemanticBackground = false,
  IconData? expectedSiblingIcon,
}) {
  expect(textFinder, findsOneWidget, reason: 'Texto esperado para contraste: $reason');
  final textWidget = tester.widget<Text>(textFinder);
  final fg = textWidget.style?.color;
  expect(fg, isNotNull, reason: 'Cor de texto aplicada ausente em $reason');
  if (expectedTextColor != null) {
    expect(fg, equals(expectedTextColor), reason: reason);
  }
  if (forbiddenTextColor != null) {
    expect(fg, isNot(equals(forbiddenTextColor)), reason: reason);
  }

  final containerFinder = find.ancestor(
    of: textFinder,
    matching: find.byWidgetPredicate((widget) {
      if (widget is! Container) return false;
      final decoration = widget.decoration;
      return decoration is BoxDecoration && decoration.color != null;
    }),
  );
  expect(containerFinder, findsWidgets, reason: 'Container pai com fundo ausente em $reason');
  final bg = _resolveAncestorBackgroundColor(tester, textFinder);
  final ctx = tester.element(textFinder);
  final renderedBg = Color.alphaBlend(bg, ctx.tfColors.surface);
  final renderedFg = Color.alphaBlend(fg!, renderedBg);

  if (requireNonWhiteSemanticBackground) {
    expect(
      renderedBg,
      isNot(equals(ctx.tfColors.surface)),
      reason: 'Fundo semântico deve ser preservado em $reason',
    );
  }

  expect(
    _wcagContrastRatio(renderedFg, renderedBg),
    greaterThanOrEqualTo(minRatio),
    reason: '$reason (fg=$renderedFg sobre bg=$renderedBg)',
  );

  if (expectedSiblingIcon != null) {
    final iconFinder = find.descendant(
      of: containerFinder.first,
      matching: find.byIcon(expectedSiblingIcon),
    );
    expect(iconFinder, findsOneWidget, reason: 'Ícone esperado em $reason');
    final iconWidget = tester.widget<Icon>(iconFinder);
    expect(iconWidget.color, equals(fg), reason: 'Cor do ícone em $reason');
  }
}

void _expectLightKpiAndBadgeRenderedContrast(WidgetTester tester) {
  final ctx = tester.element(find.byType(TaskViewDialog));
  final colors = ctx.tfColors;

  for (final kpiTitle in const [
    'Período (9 dias)',
    'Recursos Alocados',
    'Integração SAP / SI',
  ]) {
    _expectRenderedTextContrastAtLeast(
      tester,
      textFinder: _exactTextWidgetFinder(kpiTitle),
      minRatio: 4.5,
      expectedTextColor: colors.textSecondary,
      forbiddenTextColor: colors.textMuted,
      reason: 'Título do KPI "$kpiTitle" no tema Claro',
    );
  }

  _expectRenderedTextContrastAtLeast(
    tester,
    textFinder: _exactTextWidgetFinder('PROG'),
    minRatio: 4.5,
    forbiddenTextColor: colors.warning,
    requireNonWhiteSemanticBackground: true,
    expectedSiblingIcon: Icons.flag_outlined,
    reason: 'Badge de status PROG (warning) no tema Claro',
  );

  _expectRenderedTextContrastAtLeast(
    tester,
    textFinder: _exactTextWidgetFinder('Prioridade: Alta — Crítica'),
    minRatio: 4.5,
    forbiddenTextColor: Theme.of(ctx).colorScheme.error,
    requireNonWhiteSemanticBackground: true,
    expectedSiblingIcon: Icons.priority_high,
    reason: 'Badge de Prioridade: Alta — Crítica (danger) no tema Claro',
  );
}

Finder _footerCloseButtonFinder() {
  return find.ancestor(
    of: find.text('Fechar'),
    matching: find.byWidgetPredicate((widget) => widget is OutlinedButton),
  );
}

Finder _detailsScrollViewFinder() {
  return find.descendant(
    of: find.byType(TaskViewDialog),
    matching: find.byWidgetPredicate(
      (widget) => widget is SingleChildScrollView && widget.controller != null,
    ),
  );
}

void main() {
  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    SharedPreferences.setMockInitialValues({});
    try {
      await SupabaseConfig.initialize();
    } catch (_) {}
  });

  group('UI-ATIV-011 — TaskViewDialog no tema Claro (regressão longa e rolagem)', () {
    testWidgets(
      '360x800 com texto 1,6x: cabeçalho, badges, rolagem abaixo da dobra até Apoios Operacionais e foco/fechamento no rodapé sem overflow',
      (tester) async {
        final task = _buildLongFixtureTask();
        final apoioController = TaskApoioUiController();

        await _openTaskViewDialogClaro(
          tester,
          viewportSize: const Size(360, 800),
          task: task,
          apoioController: apoioController,
          textScale: 1.6,
          onEdit: (_) {},
          onUpdated: (_) {},
        );

        expect(tester.takeException(), isNull);
        expect(find.byType(TaskViewDialog), findsOneWidget);

        // Cabeçalho e etiquetas Claro com textos longos preservados e quebra de linha
        final ctx = tester.element(find.byType(TaskViewDialog));
        final colors = ctx.tfColors;
        final progBadgeTextFinder = _exactTextWidgetFinder('PROG');
        final priorityBadgeTextFinder =
            _exactTextWidgetFinder('Prioridade: Alta — Crítica');
        expect(progBadgeTextFinder, findsOneWidget);
        expect(priorityBadgeTextFinder, findsOneWidget);
        expect(tester.widget<Text>(progBadgeTextFinder).softWrap, isTrue);
        expect(tester.widget<Text>(priorityBadgeTextFinder).softWrap, isTrue);
        _expectLightBadgeSemanticsAndStyling(
          tester,
          label: 'Manutenção Preventiva 230kV',
          expectedIcon: Icons.category_outlined,
          expectedTextColor: colors.info,
          expectedBackgroundColor: colors.infoBackground,
          expectedTextScale: 1.6,
          reason: 'Etiqueta de tipo Manutenção Preventiva 230kV no tema Claro',
        );
        _expectLightBadgeSemanticsAndStyling(
          tester,
          label: 'Subtarefa',
          expectedIcon: Icons.subdirectory_arrow_right,
          expectedTextColor: colors.textSecondary,
          expectedBackgroundColor: colors.surfaceSecondary,
          expectedTextScale: 1.6,
          reason: 'Etiqueta de Subtarefa no tema Claro',
        );
        // Garante que a ampliação 1,6x não foi reduzida nas etiquetas de status e prioridade
        expect(
          MediaQuery.textScalerOf(tester.element(progBadgeTextFinder)).scale(1.0),
          closeTo(1.6, 0.01),
        );
        expect(
          MediaQuery.textScalerOf(tester.element(priorityBadgeTextFinder)).scale(1.0),
          closeTo(1.6, 0.01),
        );
        expect(find.byTooltip('PROG'), findsOneWidget);
        expect(find.byTooltip('Prioridade: Alta — Crítica'), findsOneWidget);
        expect(find.textContaining('TSD: Manutenção preventiva completa'), findsWidgets);
        expect(
          find.text('Ordem: 400098765432-MP-TSD-230KV-TRANSFORMADOR-05T2-ETAPA-COMPLETA'),
          findsOneWidget,
        );
        expect(find.byTooltip('Fechar'), findsOneWidget);

        // Valida contraste WCAG AA (>= 4,5:1) diretamente nas cores aplicadas aos widgets no Claro
        _expectLightKpiAndBadgeRenderedContrast(tester);
        expect(
          _wcagContrastRatio(colors.textPrimary, colors.surface),
          greaterThanOrEqualTo(4.5),
          reason: 'textPrimary sobre surface no tema Claro',
        );
        expect(
          _wcagContrastRatio(colors.textPrimary, colors.surfaceSecondary),
          greaterThanOrEqualTo(4.5),
          reason: 'Botão Fechar do rodapé no tema Claro',
        );

        // Apoios Operacionais inicia abaixo da dobra na fixture longa
        final detailsScrollFinder = _detailsScrollViewFinder();
        expect(detailsScrollFinder, findsOneWidget);
        final viewportRect = tester.getRect(detailsScrollFinder);
        final apoiosFinder = find.text('Apoios Operacionais');
        expect(apoiosFinder, findsOneWidget);
        expect(
          tester.getTopLeft(apoiosFinder).dy,
          greaterThan(viewportRect.bottom),
          reason: 'Apoios Operacionais deve iniciar abaixo da dobra na fixture longa',
        );

        // Rola abaixo da dobra até Apoios Operacionais e ação do Gantt Integrado
        await tester.ensureVisible(apoiosFinder);
        await tester.pump(const Duration(milliseconds: 150));
        expect(tester.takeException(), isNull);

        final detailsScrollWidget =
            tester.widget<SingleChildScrollView>(detailsScrollFinder);
        expect(detailsScrollWidget.controller!.offset, greaterThan(0));

        final apoiosRectAfter = tester.getRect(apoiosFinder);
        expect(apoiosRectAfter.top, greaterThanOrEqualTo(viewportRect.top - 1));
        expect(apoiosRectAfter.bottom, lessThanOrEqualTo(viewportRect.bottom + 1));

        final apoioSection = tester.widget<TaskApoioViewSection>(
          find.byType(TaskApoioViewSection),
        );
        expect(apoioSection.controller, same(apoioController));
        expect(apoioSection.podeEditar, isTrue);

        final ganttBtnFinder = find.text('Visualizar Gantt Integrado');
        await tester.ensureVisible(ganttBtnFinder);
        await tester.pump(const Duration(milliseconds: 100));
        expect(ganttBtnFinder, findsOneWidget);
        expect(tester.takeException(), isNull);

        // Preserva seções de Vínculos SAP, Anexos e toolbar do Chat
        expect(find.byType(AnexosSection), findsOneWidget);
        expect(find.text('Chat da Atividade'), findsOneWidget);

        // Valida ausência de ação Editar no rodapé para usuário comum sem permissão
        _expectNoEditActionForCommonUser(tester, expectApoioReadOnly: false);

        // Valida estilo de foco e fechamento no rodapé Fechar
        final footerCloseFinder = _footerCloseButtonFinder();
        expect(footerCloseFinder, findsOneWidget);
        final footerCloseButton = tester.widget<OutlinedButton>(footerCloseFinder);
        final focusedSide =
            footerCloseButton.style?.side?.resolve({WidgetState.focused});
        final restingSide = footerCloseButton.style?.side?.resolve({});
        expect(focusedSide?.color, equals(colors.primary));
        expect(focusedSide?.width, greaterThan(restingSide?.width ?? 0));

        await _closeDialogViaFooter(tester);
      },
    );

    testWidgets(
      '320x640 com texto 200%: tipo longo quebra em múltiplas linhas, rolagem principal exibe início e fim de título mais alto que o viewport, alcança Apoios Operacionais e mantém Fechar acessível sem Editar para usuário comum',
      (tester) async {
        final task = _buildExtraLongTitleFixtureTask();
        final apoioController = TaskApoioUiController();

        await _openTaskViewDialogClaro(
          tester,
          viewportSize: const Size(320, 640),
          task: task,
          apoioController: apoioController,
          textScale: 2.0,
        );

        expect(tester.takeException(), isNull);
        expect(find.byType(TaskViewDialog), findsOneWidget);

        final ctx = tester.element(find.byType(TaskViewDialog));
        final colors = ctx.tfColors;

        // Etiquetas legíveis no Claro em 200%, sem rolagem horizontal nem redução de escala
        _expectLightKpiAndBadgeRenderedContrast(tester);
        _expectLightBadgeSemanticsAndStyling(
          tester,
          label: 'Manutenção Preventiva 230kV',
          expectedIcon: Icons.category_outlined,
          expectedTextColor: colors.info,
          expectedBackgroundColor: colors.infoBackground,
          expectedTextScale: 2.0,
          reason: 'Etiqueta de tipo em 320x640/200%',
        );
        _expectLightBadgeSemanticsAndStyling(
          tester,
          label: 'Subtarefa',
          expectedIcon: Icons.subdirectory_arrow_right,
          expectedTextColor: colors.textSecondary,
          expectedBackgroundColor: colors.surfaceSecondary,
          expectedTextScale: 2.0,
          reason: 'Etiqueta de Subtarefa em 320x640/200%',
        );

        // Barra de rolagem principal sempre visível e área útil preservada
        final scrollbarFinder = find.descendant(
          of: find.byType(TaskViewDialog),
          matching: find.byWidgetPredicate(
            (widget) =>
                widget is Scrollbar &&
                widget.controller != null &&
                widget.thumbVisibility == true,
          ),
        );
        expect(scrollbarFinder, findsOneWidget);

        final detailsScrollFinder = _detailsScrollViewFinder();
        expect(detailsScrollFinder, findsOneWidget);
        final viewportRect = tester.getRect(detailsScrollFinder);
        expect(
          viewportRect.height,
          greaterThan(200),
          reason: 'Área útil da rolagem principal deve permanecer legível em 320x640/200%',
        );

        // Pílula Manutenção Preventiva 230kV quebra em múltiplas linhas sem corte horizontal
        final tipoTextFinder = find.descendant(
          of: find.byTooltip('Manutenção Preventiva 230kV'),
          matching: _exactTextWidgetFinder('Manutenção Preventiva 230kV'),
        );
        final tipoContainerRect =
            tester.getRect(_findStyledContainerForText(tipoTextFinder).first);
        expect(tipoContainerRect.left, greaterThanOrEqualTo(viewportRect.left));
        expect(tipoContainerRect.right, lessThanOrEqualTo(viewportRect.right));

        final tipoTextWidget = tester.widget<Text>(tipoTextFinder);
        final tipoScaledFontSize = MediaQuery.textScalerOf(
          tester.element(tipoTextFinder),
        ).scale(tipoTextWidget.style?.fontSize ?? 12.0);
        final tipoTextRect = tester.getRect(tipoTextFinder);
        expect(
          tipoTextRect.height,
          greaterThan(tipoScaledFontSize * 1.6),
          reason: 'Tipo longo deve quebrar em múltiplas linhas em 320x640/200%',
        );

        // Título mais alto que o viewport integra a rolagem principal única
        final titleFinder = find.byWidgetPredicate(
          (widget) => widget is SelectableText && widget.data == task.tarefa,
        );
        expect(
          find.descendant(of: detailsScrollFinder, matching: titleFinder),
          findsOneWidget,
          reason: 'Título deve rolar na rolagem principal sem viewport separado',
        );

        final detailsScrollWidget =
            tester.widget<SingleChildScrollView>(detailsScrollFinder);
        final controller = detailsScrollWidget.controller!;
        expect(controller.offset, equals(0));

        final titleRectInitial = tester.getRect(titleFinder);
        expect(
          titleRectInitial.height,
          greaterThan(viewportRect.height),
          reason: 'Título da regressão deve ser mais alto que o viewport em 320x640/200%',
        );
        expect(
          titleRectInitial.bottom,
          greaterThan(viewportRect.bottom),
          reason: 'Fim do título mais alto que o viewport inicia abaixo da dobra',
        );
        expect(_footerCloseButtonFinder().hitTestable(), findsOneWidget);

        // 1) Rolagem mostrando o início do título dentro do viewport (fim ainda abaixo)
        final startOffset = (titleRectInitial.top - viewportRect.top)
            .clamp(0.0, controller.position.maxScrollExtent);
        controller.jumpTo(startOffset);
        await tester.pump();
        expect(tester.takeException(), isNull);

        final titleRectAtStart = tester.getRect(titleFinder);
        expect(
          titleRectAtStart.top,
          greaterThanOrEqualTo(viewportRect.top - 1),
          reason: 'Início do título deve ficar visível no viewport',
        );
        expect(
          titleRectAtStart.top,
          lessThan(viewportRect.bottom),
          reason: 'Início do título deve estar dentro do viewport',
        );
        expect(
          titleRectAtStart.bottom,
          greaterThan(viewportRect.bottom),
          reason: 'Fim do título continua abaixo ao exibir o início',
        );
        expect(
          _footerCloseButtonFinder().hitTestable(),
          findsOneWidget,
          reason: 'Botão Fechar deve permanecer acessível ao ler o início do título',
        );

        // 2) Rolagem principal até exibir o fim completo do título dentro do viewport
        final endOffset = (titleRectInitial.bottom - viewportRect.bottom + 16)
            .clamp(0.0, controller.position.maxScrollExtent);
        expect(endOffset, greaterThan(startOffset));
        controller.jumpTo(endOffset);
        await tester.pump();
        expect(tester.takeException(), isNull);

        final titleRectAtEnd = tester.getRect(titleFinder);
        expect(
          titleRectAtEnd.top,
          lessThan(viewportRect.top),
          reason: 'Início do título sobe acima do viewport ao exibir o fim',
        );
        expect(
          titleRectAtEnd.bottom,
          greaterThan(viewportRect.top),
          reason: 'Fim do título deve estar visível dentro do viewport',
        );
        expect(
          titleRectAtEnd.bottom,
          lessThanOrEqualTo(viewportRect.bottom + 1),
          reason: 'Fim do título não pode ficar cortado abaixo do viewport',
        );
        expect(
          _footerCloseButtonFinder().hitTestable(),
          findsOneWidget,
          reason: 'Botão Fechar deve permanecer acessível ao ler o fim do título',
        );

        // 3) Rolagem até Apoios Operacionais e Gantt Integrado
        final apoiosFinder = find.text('Apoios Operacionais');
        expect(apoiosFinder, findsOneWidget);
        await tester.ensureVisible(apoiosFinder);
        await tester.pump(const Duration(milliseconds: 150));
        expect(tester.takeException(), isNull);

        final apoiosRectAfter = tester.getRect(apoiosFinder);
        expect(apoiosRectAfter.top, greaterThanOrEqualTo(viewportRect.top - 1));
        expect(apoiosRectAfter.bottom, lessThanOrEqualTo(viewportRect.bottom + 1));

        final ganttBtnFinder = find.text('Visualizar Gantt Integrado');
        await tester.ensureVisible(ganttBtnFinder);
        await tester.pump(const Duration(milliseconds: 100));
        expect(ganttBtnFinder, findsOneWidget);
        expect(tester.takeException(), isNull);

        // Usuário comum sem permissão de edição
        _expectNoEditActionForCommonUser(tester, expectApoioReadOnly: true);

        // Fechamento funcional em qualquer posição de rolagem
        await _closeDialogViaFooter(tester);
      },
    );

    testWidgets(
      '390x844 com texto 1,6x: cabeçalho integrado na rolagem principal evita recorte sobre o corpo, preserva área útil, tipo longo e fechamento sem Editar para usuário comum',
      (tester) async {
        final task = _buildLongFixtureTask();
        final apoioController = TaskApoioUiController();

        await _openTaskViewDialogClaro(
          tester,
          viewportSize: const Size(390, 844),
          task: task,
          apoioController: apoioController,
          textScale: 1.6,
        );

        expect(tester.takeException(), isNull);
        expect(find.byType(TaskViewDialog), findsOneWidget);

        final ctx = tester.element(find.byType(TaskViewDialog));
        final colors = ctx.tfColors;
        _expectLightKpiAndBadgeRenderedContrast(tester);
        _expectLightBadgeSemanticsAndStyling(
          tester,
          label: 'Manutenção Preventiva 230kV',
          expectedIcon: Icons.category_outlined,
          expectedTextColor: colors.info,
          expectedBackgroundColor: colors.infoBackground,
          expectedTextScale: 1.6,
          reason: 'Etiqueta de tipo em 390x844/160%',
        );

        final detailsScrollFinder = _detailsScrollViewFinder();
        final viewportRect = tester.getRect(detailsScrollFinder);
        expect(
          viewportRect.height,
          greaterThan(400),
          reason: 'Área útil de conteúdo em 390x844/160% não deve ser consumida por cabeçalho fixo',
        );

        // Título e tipo fazem parte da rolagem principal única sem corte horizontal
        final titleFinder = find.byWidgetPredicate(
          (widget) => widget is SelectableText && widget.data == task.tarefa,
        );
        expect(
          find.descendant(of: detailsScrollFinder, matching: titleFinder),
          findsOneWidget,
        );
        final tipoTextFinder = find.descendant(
          of: find.byTooltip('Manutenção Preventiva 230kV'),
          matching: _exactTextWidgetFinder('Manutenção Preventiva 230kV'),
        );
        final tipoContainerRect =
            tester.getRect(_findStyledContainerForText(tipoTextFinder).first);
        expect(tipoContainerRect.left, greaterThanOrEqualTo(viewportRect.left));
        expect(tipoContainerRect.right, lessThanOrEqualTo(viewportRect.right));

        final apoiosFinder = find.text('Apoios Operacionais');
        await tester.ensureVisible(apoiosFinder);
        await tester.pump(const Duration(milliseconds: 150));
        expect(tester.takeException(), isNull);

        final apoiosRectAfter = tester.getRect(apoiosFinder);
        expect(apoiosRectAfter.top, greaterThanOrEqualTo(viewportRect.top - 1));
        expect(apoiosRectAfter.bottom, lessThanOrEqualTo(viewportRect.bottom + 1));

        _expectNoEditActionForCommonUser(tester, expectApoioReadOnly: true);
        await _closeDialogViaFooter(tester);
      },
    );

    testWidgets(
      '390x844 com texto 1,6x e teclado ativo: cabeçalho limitado preserva rolagem até Apoios Operacionais e rodapé Fechar acessível sem overflow',
      (tester) async {
        final task = _buildLongFixtureTask();
        final apoioController = TaskApoioUiController();

        await _openTaskViewDialogClaro(
          tester,
          viewportSize: const Size(390, 844),
          task: task,
          apoioController: apoioController,
          textScale: 1.6,
          viewInsets: const EdgeInsets.only(bottom: 280),
          onEdit: (_) {},
        );

        expect(tester.takeException(), isNull);
        expect(find.byType(TaskViewDialog), findsOneWidget);

        // Valida contraste real aplicado aos KPIs e badges em 390px com texto 1,6x
        _expectLightKpiAndBadgeRenderedContrast(tester);

        // Mesmo com teclado ativo, área de detalhes mantém altura útil para rolar até Apoios Operacionais
        final detailsScrollFinder = _detailsScrollViewFinder();
        final viewportRect = tester.getRect(detailsScrollFinder);
        expect(viewportRect.height, greaterThan(120));

        final apoiosFinder = find.text('Apoios Operacionais');
        await tester.ensureVisible(apoiosFinder);
        await tester.pump(const Duration(milliseconds: 150));
        expect(tester.takeException(), isNull);

        final apoiosRectAfter = tester.getRect(apoiosFinder);
        expect(apoiosRectAfter.top, greaterThanOrEqualTo(viewportRect.top - 1));
        expect(apoiosRectAfter.bottom, lessThanOrEqualTo(viewportRect.bottom + 1));

        // Rodapé Fechar permanece visível acima do teclado, hit-testável e fecha o diálogo
        final footerCloseFinder = _footerCloseButtonFinder();
        expect(footerCloseFinder, findsOneWidget);
        final footerRect = tester.getRect(footerCloseFinder);
        expect(footerRect.bottom, lessThanOrEqualTo(844 - 280));

        await _closeDialogViaFooter(tester);
      },
    );

    testWidgets(
      '768x900 com texto 1,6x: preserva área útil na rolagem principal, título e tipo longos, Apoios Operacionais e fechamento sem Editar para usuário comum',
      (tester) async {
        final task = _buildLongFixtureTask();
        final apoioController = TaskApoioUiController();

        await _openTaskViewDialogClaro(
          tester,
          viewportSize: const Size(768, 900),
          task: task,
          apoioController: apoioController,
          textScale: 1.6,
        );

        expect(tester.takeException(), isNull);
        expect(find.byType(TaskViewDialog), findsOneWidget);
        expect(find.byTooltip('Ocultar coluna do Chat'), findsNothing);

        final ctx = tester.element(find.byType(TaskViewDialog));
        final colors = ctx.tfColors;
        _expectLightKpiAndBadgeRenderedContrast(tester);
        _expectLightBadgeSemanticsAndStyling(
          tester,
          label: 'Manutenção Preventiva 230kV',
          expectedIcon: Icons.category_outlined,
          expectedTextColor: colors.info,
          expectedBackgroundColor: colors.infoBackground,
          expectedTextScale: 1.6,
          reason: 'Etiqueta de tipo em 768x900/160%',
        );
        _expectLightBadgeSemanticsAndStyling(
          tester,
          label: 'Subtarefa',
          expectedIcon: Icons.subdirectory_arrow_right,
          expectedTextColor: colors.textSecondary,
          expectedBackgroundColor: colors.surfaceSecondary,
          expectedTextScale: 1.6,
          reason: 'Etiqueta de Subtarefa em 768x900/160%',
        );

        final detailsScrollFinder = _detailsScrollViewFinder();
        final viewportRect = tester.getRect(detailsScrollFinder);
        expect(
          viewportRect.height,
          greaterThan(450),
          reason: 'Área útil em 768x900/160% deve permanecer ampla',
        );

        final titleFinder = find.byWidgetPredicate(
          (widget) => widget is SelectableText && widget.data == task.tarefa,
        );
        expect(
          find.descendant(of: detailsScrollFinder, matching: titleFinder),
          findsOneWidget,
        );
        final tipoTextFinder = find.descendant(
          of: find.byTooltip('Manutenção Preventiva 230kV'),
          matching: _exactTextWidgetFinder('Manutenção Preventiva 230kV'),
        );
        final tipoContainerRect =
            tester.getRect(_findStyledContainerForText(tipoTextFinder).first);
        expect(tipoContainerRect.left, greaterThanOrEqualTo(viewportRect.left));
        expect(tipoContainerRect.right, lessThanOrEqualTo(viewportRect.right));

        final apoiosFinder = find.text('Apoios Operacionais');
        await tester.ensureVisible(apoiosFinder);
        await tester.pump(const Duration(milliseconds: 150));
        expect(tester.takeException(), isNull);

        final apoiosRectAfter = tester.getRect(apoiosFinder);
        expect(apoiosRectAfter.top, greaterThanOrEqualTo(viewportRect.top - 1));
        expect(apoiosRectAfter.bottom, lessThanOrEqualTo(viewportRect.bottom + 1));

        expect(find.text('Chat da Atividade'), findsOneWidget);
        expect(
          find.ancestor(
            of: find.text('Chat da Atividade'),
            matching: find.byWidgetPredicate(
              (widget) => widget is SizedBox && widget.width == 370,
            ),
          ),
          findsNothing,
          reason: 'Em 768px o chat deve aparecer em modo card, não como coluna lateral',
        );

        _expectNoEditActionForCommonUser(tester, expectApoioReadOnly: true);
        await _closeDialogViaFooter(tester);
      },
    );

    testWidgets(
      'Largura local estreita (375px dentro de tela 1440x900) com texto 1,6x adapta cabeçalho e corpo pela largura local e rola até Apoios Operacionais sem overflow',
      (tester) async {
        final task = _buildLongFixtureTask();
        final apoioController = TaskApoioUiController();

        await _openTaskViewDialogClaro(
          tester,
          viewportSize: const Size(1440, 900),
          constrainedChildWidth: 375,
          task: task,
          apoioController: apoioController,
          textScale: 1.6,
          onEdit: (_) {},
        );

        expect(tester.takeException(), isNull);
        // Largura local < 960 não exibe botão de coluna lateral de chat
        expect(find.byTooltip('Ocultar coluna do Chat'), findsNothing);
        expect(find.byTooltip('Mostrar coluna do Chat'), findsNothing);
        expect(_exactTextWidgetFinder('Prioridade: Alta — Crítica'), findsOneWidget);
        _expectLightKpiAndBadgeRenderedContrast(tester);

        final apoiosFinder = find.text('Apoios Operacionais');
        expect(apoiosFinder, findsOneWidget);
        await tester.ensureVisible(apoiosFinder);
        await tester.pump(const Duration(milliseconds: 150));
        expect(tester.takeException(), isNull);

        expect(_footerCloseButtonFinder(), findsOneWidget);
      },
    );

    testWidgets(
      'Desktop 1440x900 com texto 100%: preserva chat lateral à direita, área útil ampla, título e tipo longos, Apoios Operacionais e ausência de Editar para usuário comum',
      (tester) async {
        final task = _buildLongFixtureTask();
        final apoioController = TaskApoioUiController();

        await _openTaskViewDialogClaro(
          tester,
          viewportSize: const Size(1440, 900),
          task: task,
          apoioController: apoioController,
          textScale: 1.0,
        );

        expect(tester.takeException(), isNull);
        expect(find.byType(TaskViewDialog), findsOneWidget);

        final ctx = tester.element(find.byType(TaskViewDialog));
        final colors = ctx.tfColors;
        _expectLightKpiAndBadgeRenderedContrast(tester);
        _expectLightBadgeSemanticsAndStyling(
          tester,
          label: 'Manutenção Preventiva 230kV',
          expectedIcon: Icons.category_outlined,
          expectedTextColor: colors.info,
          expectedBackgroundColor: colors.infoBackground,
          expectedTextScale: 1.0,
          reason: 'Etiqueta de tipo em desktop 1440x900/100%',
        );
        _expectLightBadgeSemanticsAndStyling(
          tester,
          label: 'Subtarefa',
          expectedIcon: Icons.subdirectory_arrow_right,
          expectedTextColor: colors.textSecondary,
          expectedBackgroundColor: colors.surfaceSecondary,
          expectedTextScale: 1.0,
          reason: 'Etiqueta de Subtarefa em desktop 1440x900/100%',
        );
        expect(find.textContaining('TSD: Manutenção preventiva completa'), findsWidgets);
        expect(
          find.text('Ordem: 400098765432-MP-TSD-230KV-TRANSFORMADOR-05T2-ETAPA-COMPLETA'),
          findsOneWidget,
        );

        _expectDesktopSideChatLayout(tester);

        final apoiosFinder = find.text('Apoios Operacionais');
        expect(apoiosFinder, findsOneWidget);
        await tester.ensureVisible(apoiosFinder);
        await tester.pump(const Duration(milliseconds: 150));
        expect(tester.takeException(), isNull);

        final ganttBtnFinder = find.text('Visualizar Gantt Integrado');
        await tester.ensureVisible(ganttBtnFinder);
        await tester.pump(const Duration(milliseconds: 100));
        expect(ganttBtnFinder, findsOneWidget);
        expect(tester.takeException(), isNull);

        _expectNoEditActionForCommonUser(tester, expectApoioReadOnly: true);
        await _closeDialogViaFooter(tester);
      },
    );

    testWidgets(
      'Desktop 1440x900 com texto 1,6x preserva coluna lateral de chat, hierarquia de cabeçalho, Apoios Operacionais e rodapé Fechar sem overflow',
      (tester) async {
        final task = _buildLongFixtureTask();
        final apoioController = TaskApoioUiController();

        await _openTaskViewDialogClaro(
          tester,
          viewportSize: const Size(1440, 900),
          task: task,
          apoioController: apoioController,
          textScale: 1.6,
          onEdit: (_) {},
          onUpdated: (_) {},
        );

        expect(tester.takeException(), isNull);
        _expectDesktopSideChatLayout(tester);
        expect(find.text('Apoios Operacionais'), findsOneWidget);

        await tester.ensureVisible(find.text('Apoios Operacionais'));
        await tester.pump(const Duration(milliseconds: 150));
        expect(tester.takeException(), isNull);

        _expectNoEditActionForCommonUser(tester, expectApoioReadOnly: false);
        await _closeDialogViaFooter(tester);
      },
    );
  });
}
