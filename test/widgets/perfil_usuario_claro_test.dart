import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:task2026/design_system/taskflow_design_system.dart';
import 'package:task2026/models/divisao.dart';
import 'package:task2026/models/regional.dart';
import 'package:task2026/models/segmento.dart';
import 'package:task2026/widgets/perfil_usuario_view.dart';

double _wcagContrastRatio(Color a, Color b) {
  final l1 = a.computeLuminance();
  final l2 = b.computeLuminance();
  final brightest = math.max(l1, l2);
  final darkest = math.min(l1, l2);
  return (brightest + 0.05) / (darkest + 0.05);
}

class _LocalPerfilData {
  static final List<Regional> regionais = [
    Regional(
      id: 'r1',
      regional: 'Regional Nordeste',
      divisao: 'Divisão Norte',
      empresa: 'TaskFlow Energia',
    ),
    Regional(
      id: 'r2',
      regional: 'Regional Sudeste',
      divisao: 'Divisão Sul',
      empresa: 'TaskFlow Energia',
    ),
  ];

  static final List<Divisao> divisoes = [
    Divisao(
      id: 'd1',
      divisao: 'Divisão Norte',
      regionalIds: const ['r1'],
      regionais: const ['Regional Nordeste'],
      segmentoIds: const ['s1'],
      segmentos: const ['Linhas de Transmissão'],
    ),
    Divisao(
      id: 'd2',
      divisao: 'Divisão Sul',
      regionalIds: const ['r2'],
      regionais: const ['Regional Sudeste'],
      segmentoIds: const ['s2'],
      segmentos: const ['Subestações'],
    ),
  ];

  static final List<Segmento> segmentos = [
    Segmento(
      id: 's1',
      segmento: 'Linhas de Transmissão',
    ),
    Segmento(
      id: 's2',
      segmento: 'Subestações',
    ),
  ];

  static final List<Regional> longRegionais = [
    Regional(
      id: 'r1',
      regional: 'Regional Operacional Nordeste',
      divisao: 'Manutenção da Unidade Norte',
      empresa: 'TaskFlow Energia',
    ),
    Regional(
      id: 'r2',
      regional: 'Regional Operacional Sudeste',
      divisao: 'Operação da Unidade Sul',
      empresa: 'TaskFlow Energia',
    ),
  ];

  static final List<Divisao> longDivisoes = [
    Divisao(
      id: 'd1',
      divisao: 'Manutenção da Unidade Norte',
      regionalIds: const ['r1'],
      regionais: const ['Regional Operacional Nordeste'],
      segmentoIds: const ['s1'],
      segmentos: const ['Proteção e supervisão de equipamentos'],
    ),
    Divisao(
      id: 'd2',
      divisao: 'Operação da Unidade Sul',
      regionalIds: const ['r2'],
      regionais: const ['Regional Operacional Sudeste'],
      segmentoIds: const ['s2'],
      segmentos: const ['Subestações de alta tensão'],
    ),
  ];

  static final List<Segmento> longSegmentos = [
    Segmento(
      id: 's1',
      segmento: 'Proteção e supervisão de equipamentos',
    ),
    Segmento(
      id: 's2',
      segmento: 'Subestações de alta tensão',
    ),
  ];
}

void _expectFullMultilineOptionRendered(
  WidgetTester tester,
  String label,
  Size viewportSize,
) {
  final textFinder = find.text(label);
  expect(textFinder, findsOneWidget);

  final renderParagraph = tester.renderObject<RenderParagraph>(textFinder);
  expect(
    renderParagraph.didExceedMaxLines,
    isFalse,
    reason: 'Texto "$label" não pode ser truncado por maxLines',
  );
  expect(renderParagraph.maxLines, isNull);
  expect(renderParagraph.softWrap, isTrue);

  final painter = TextPainter(
    text: renderParagraph.text,
    textDirection: renderParagraph.textDirection,
    textScaler: renderParagraph.textScaler,
    textAlign: renderParagraph.textAlign,
  )..layout(maxWidth: renderParagraph.constraints.maxWidth);

  try {
    final lineCount = painter.computeLineMetrics().length;
    expect(
      lineCount,
      greaterThan(1),
      reason: 'Texto longo "$label" deve quebrar em múltiplas linhas',
    );

    expect(
      renderParagraph.size.height,
      greaterThanOrEqualTo(painter.height - 0.5),
      reason: 'RenderParagraph sem altura suficiente para renderizar "$label"',
    );

    final lastCharBoxes = renderParagraph.getBoxesForSelection(
      TextSelection(
        baseOffset: label.length - 1,
        extentOffset: label.length,
      ),
    );
    expect(lastCharBoxes, isNotEmpty);
    expect(
      lastCharBoxes.last.bottom,
      lessThanOrEqualTo(renderParagraph.size.height + 0.5),
      reason: 'Último caractere de "$label" está cortado na altura',
    );

    final optionMaterialFinder = find
        .ancestor(
          of: textFinder,
          matching: find.byType(Material),
        )
        .first;
    final optionRect = tester.getRect(optionMaterialFinder);
    final textRect = tester.getRect(textFinder);

    expect(
      optionRect.height,
      greaterThanOrEqualTo(painter.height + 12.0),
      reason: 'Opção "$label" não cresceu em altura suficiente para o texto',
    );
    expect(textRect.top, greaterThanOrEqualTo(optionRect.top - 0.5));
    expect(
      textRect.bottom,
      lessThanOrEqualTo(optionRect.bottom + 0.5),
      reason: 'Texto "$label" excede o limite inferior do container da opção',
    );
    expect(optionRect.left, greaterThanOrEqualTo(0));
    expect(optionRect.right, lessThanOrEqualTo(viewportSize.width + 0.5));
  } finally {
    painter.dispose();
  }
}

Semantics _findOptionSemantics(WidgetTester tester, String label) {
  return tester.widget<Semantics>(
    find
        .ancestor(
          of: find.text(label),
          matching: find.byWidgetPredicate(
            (widget) => widget is Semantics && widget.properties.button == true,
          ),
        )
        .first,
  );
}

class _PerfilSectionsHarness extends StatefulWidget {
  final Set<String> initialRegionalIds;
  final Set<String> initialDivisaoIds;
  final Set<String> initialSegmentoIds;
  final List<Regional> regionais;
  final List<Divisao> divisoes;
  final List<Segmento> segmentos;
  final void Function(
    List<String> regionalIds,
    List<String> divisaoIds,
    List<String> segmentoIds,
  )? onSavePayload;

  const _PerfilSectionsHarness({
    this.initialRegionalIds = const {},
    this.initialDivisaoIds = const {},
    this.initialSegmentoIds = const {},
    required this.regionais,
    required this.divisoes,
    required this.segmentos,
    this.onSavePayload,
  });

  @override
  State<_PerfilSectionsHarness> createState() => _PerfilSectionsHarnessState();
}

class _PerfilSectionsHarnessState extends State<_PerfilSectionsHarness> {
  late Set<String> _selectedRegionalIds;
  late Set<String> _selectedDivisaoIds;
  late Set<String> _selectedSegmentoIds;

  @override
  void initState() {
    super.initState();
    _selectedRegionalIds = Set<String>.from(widget.initialRegionalIds);
    _selectedDivisaoIds = Set<String>.from(widget.initialDivisaoIds);
    _selectedSegmentoIds = Set<String>.from(widget.initialSegmentoIds);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Meu Perfil')),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            PerfilUsuarioSectionCard<Regional>(
              title: 'Regionais',
              icon: Icons.location_city,
              color: Colors.blue,
              items: widget.regionais.map((r) => r.regional).toList(),
              selectedIds: _selectedRegionalIds,
              allItems: widget.regionais,
              getItemId: (r) => r.id,
              onSelectionChanged: (selectedIds) {
                setState(() {
                  _selectedRegionalIds = selectedIds;
                  final validDivisaoIds = widget.divisoes
                      .where((d) =>
                          d.regionalIds.any((rId) => selectedIds.contains(rId)) ||
                          selectedIds.contains(d.regionalId))
                      .map((d) => d.id)
                      .toSet();
                  _selectedDivisaoIds =
                      _selectedDivisaoIds.intersection(validDivisaoIds);
                  final validSegmentoIds = widget.divisoes
                      .where((d) => _selectedDivisaoIds.contains(d.id))
                      .expand((d) => d.segmentoIds)
                      .toSet();
                  _selectedSegmentoIds =
                      _selectedSegmentoIds.intersection(validSegmentoIds);
                });
              },
            ),
            const SizedBox(height: 16),
            PerfilUsuarioSectionCard<Divisao>(
              title: 'Divisões',
              icon: Icons.business,
              color: Colors.orange,
              items: widget.divisoes.map((d) => d.divisao).toList(),
              selectedIds: _selectedDivisaoIds,
              allItems: widget.divisoes,
              getItemId: (d) => d.id,
              isItemEnabled: (d) {
                if (_selectedRegionalIds.isEmpty) return false;
                return d.regionalIds
                        .any((rId) => _selectedRegionalIds.contains(rId)) ||
                    _selectedRegionalIds.contains(d.regionalId);
              },
              disabledTooltip: _selectedRegionalIds.isEmpty
                  ? 'Selecione uma Regional primeiro'
                  : 'Divisão não cadastrada para a(s) regional(is) selecionada(s)',
              emptyParentMessage: _selectedRegionalIds.isEmpty
                  ? 'Selecione ao menos uma Regional acima para habilitar as divisões correspondentes.'
                  : null,
              onSelectionChanged: (selectedIds) {
                setState(() {
                  _selectedDivisaoIds = selectedIds;
                  final validSegmentoIds = widget.divisoes
                      .where((d) => selectedIds.contains(d.id))
                      .expand((d) => d.segmentoIds)
                      .toSet();
                  _selectedSegmentoIds =
                      _selectedSegmentoIds.intersection(validSegmentoIds);
                });
              },
            ),
            const SizedBox(height: 16),
            PerfilUsuarioSectionCard<Segmento>(
              title: 'Segmentos',
              icon: Icons.category,
              color: Colors.purple,
              items: widget.segmentos.map((s) => s.segmento).toList(),
              selectedIds: _selectedSegmentoIds,
              allItems: widget.segmentos,
              getItemId: (s) => s.id,
              isItemEnabled: (s) {
                if (_selectedDivisaoIds.isEmpty) return false;
                return widget.divisoes
                    .where((d) => _selectedDivisaoIds.contains(d.id))
                    .any((d) => d.segmentoIds.contains(s.id));
              },
              disabledTooltip: _selectedDivisaoIds.isEmpty
                  ? 'Selecione uma Divisão primeiro'
                  : 'Segmento não cadastrado para a(s) divisão(ões) selecionada(s)',
              emptyParentMessage: _selectedDivisaoIds.isEmpty
                  ? (_selectedRegionalIds.isEmpty
                      ? 'Selecione uma Regional e uma Divisão para habilitar os segmentos.'
                      : 'Selecione ao menos uma Divisão acima para habilitar os segmentos correspondentes.')
                  : null,
              onSelectionChanged: (selectedIds) {
                setState(() {
                  _selectedSegmentoIds = selectedIds;
                });
              },
            ),
            if (widget.onSavePayload != null) ...[
              const SizedBox(height: 24),
              ElevatedButton(
                onPressed: () {
                  widget.onSavePayload!(
                    _selectedRegionalIds.toList(),
                    _selectedDivisaoIds.toList(),
                    _selectedSegmentoIds.toList(),
                  );
                },
                child: const Text('Salvar Perfil'),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

Widget _buildScaledApp({
  required ThemeData theme,
  required double textScale,
  required Widget home,
}) {
  return MaterialApp(
    theme: theme,
    builder: (context, child) {
      return MediaQuery(
        data: MediaQuery.of(context).copyWith(
          textScaler: TextScaler.linear(textScale),
        ),
        child: child!,
      );
    },
    home: home,
  );
}

void main() {
  group('PerfilUsuarioSectionCard — Tema Claro com texto ampliado', () {
    const viewports = <({String label, Size size, double textScale})>[
      (label: '320x640 / 200%', size: Size(320, 640), textScale: 2.0),
      (label: '390x844 / 160%', size: Size(390, 844), textScale: 1.6),
      (label: '768x1024 / 160%', size: Size(768, 1024), textScale: 1.6),
      (label: '1440x900 / 100%', size: Size(1440, 900), textScale: 1.0),
    ];

    for (final vp in viewports) {
      testWidgets(
        'Perfil vazio renderiza sem overflow e preserva rótulos/contagens em ${vp.label}',
        (tester) async {
          final errors = <FlutterErrorDetails>[];
          final originalOnError = FlutterError.onError;
          FlutterError.onError = (details) {
            errors.add(details);
          };

          tester.view.physicalSize = vp.size;
          tester.view.devicePixelRatio = 1.0;
          addTearDown(tester.view.resetPhysicalSize);
          addTearDown(tester.view.resetDevicePixelRatio);

          try {
            await tester.pumpWidget(
              _buildScaledApp(
                theme: TaskFlowTheme.light(),
                textScale: vp.textScale,
                home: _PerfilSectionsHarness(
                  regionais: _LocalPerfilData.regionais,
                  divisoes: _LocalPerfilData.divisoes,
                  segmentos: _LocalPerfilData.segmentos,
                ),
              ),
            );
            await tester.pumpAndSettle();

            expect(errors, isEmpty, reason: 'Sem overflow em ${vp.label}');
            expect(tester.takeException(), isNull);

            expect(
              find.byKey(const Key('claro_perfil_section_Regionais')),
              findsOneWidget,
            );
            expect(
              find.byKey(const Key('claro_perfil_section_Divisões')),
              findsOneWidget,
            );
            expect(
              find.byKey(const Key('claro_perfil_section_Segmentos')),
              findsOneWidget,
            );

            expect(find.text('Regionais'), findsOneWidget);
            expect(find.text('Divisões'), findsOneWidget);
            expect(find.text('Segmentos'), findsOneWidget);
            expect(find.text('0 selecionado(s)'), findsOneWidget);
            expect(
              find.text('0 selecionado(s) • 0 disponível(is)'),
              findsNWidgets(2),
            );
            expect(
              find.text(
                'Selecione ao menos uma Regional acima para habilitar as divisões correspondentes.',
              ),
              findsOneWidget,
            );
            expect(
              find.text(
                'Selecione uma Regional e uma Divisão para habilitar os segmentos.',
              ),
              findsOneWidget,
            );

            for (final label in const [
              'Regionais',
              'Divisões',
              'Segmentos',
              '0 selecionado(s)',
            ]) {
              final rect = tester.getRect(find.text(label));
              expect(rect.left, greaterThanOrEqualTo(0));
              expect(rect.right, lessThanOrEqualTo(vp.size.width + 0.5));
            }
            for (final finder in [
              find.text('0 selecionado(s) • 0 disponível(is)').first,
              find.text('0 selecionado(s) • 0 disponível(is)').last,
            ]) {
              final rect = tester.getRect(finder);
              expect(rect.left, greaterThanOrEqualTo(0));
              expect(rect.right, lessThanOrEqualTo(vp.size.width + 0.5));
            }

            if (vp.size.width >= 1440 && vp.textScale == 1.0) {
              final titleRect = tester.getRect(find.text('Regionais'));
              final counterRect = tester.getRect(find.text('0 selecionado(s)'));
              expect(
                (titleRect.center.dy - counterRect.center.dy).abs(),
                lessThan(16.0),
              );
            }

            if (vp.size.width <= 320 && vp.textScale >= 2.0) {
              final divisoesTitleRect = tester.getRect(find.text('Divisões'));
              final divisoesCounterRect = tester.getRect(
                find.text('0 selecionado(s) • 0 disponível(is)').first,
              );
              expect(
                divisoesCounterRect.top,
                greaterThanOrEqualTo(divisoesTitleRect.bottom - 2.0),
              );
            }
          } finally {
            FlutterError.onError = originalOnError;
          }
        },
      );

      testWidgets(
        'Perfil preenchido renderiza sem overflow e preserva rótulos/contagens em ${vp.label}',
        (tester) async {
          final errors = <FlutterErrorDetails>[];
          final originalOnError = FlutterError.onError;
          FlutterError.onError = (details) {
            errors.add(details);
          };

          tester.view.physicalSize = vp.size;
          tester.view.devicePixelRatio = 1.0;
          addTearDown(tester.view.resetPhysicalSize);
          addTearDown(tester.view.resetDevicePixelRatio);

          try {
            await tester.pumpWidget(
              _buildScaledApp(
                theme: TaskFlowTheme.light(),
                textScale: vp.textScale,
                home: _PerfilSectionsHarness(
                  initialRegionalIds: const {'r1'},
                  initialDivisaoIds: const {'d1'},
                  initialSegmentoIds: const {'s1'},
                  regionais: _LocalPerfilData.regionais,
                  divisoes: _LocalPerfilData.divisoes,
                  segmentos: _LocalPerfilData.segmentos,
                ),
              ),
            );
            await tester.pumpAndSettle();

            expect(errors, isEmpty, reason: 'Sem overflow em ${vp.label}');
            expect(tester.takeException(), isNull);

            expect(find.text('Regionais'), findsOneWidget);
            expect(find.text('Divisões'), findsOneWidget);
            expect(find.text('Segmentos'), findsOneWidget);
            expect(find.text('1 selecionado(s)'), findsOneWidget);
            expect(
              find.text('1 selecionado(s) • 1 disponível(is)'),
              findsNWidgets(2),
            );

            for (final finder in [
              find.text('1 selecionado(s)'),
              find.text('1 selecionado(s) • 1 disponível(is)').first,
              find.text('1 selecionado(s) • 1 disponível(is)').last,
            ]) {
              final rect = tester.getRect(finder);
              expect(rect.left, greaterThanOrEqualTo(0));
              expect(rect.right, lessThanOrEqualTo(vp.size.width + 0.5));
            }
          } finally {
            FlutterError.onError = originalOnError;
          }
        },
      );
    }

    testWidgets(
      'Lista vazia exibe mensagem padrão sem overflow em 320x640 / 200%',
      (tester) async {
        tester.view.physicalSize = const Size(320, 640);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        await tester.pumpWidget(
          _buildScaledApp(
            theme: TaskFlowTheme.light(),
            textScale: 2.0,
            home: const _PerfilSectionsHarness(
              regionais: [],
              divisoes: [],
              segmentos: [],
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(tester.takeException(), isNull);
        expect(find.text('Nenhum item disponível'), findsNWidgets(3));
      },
    );

    testWidgets(
      'Em 320x640 / 200% opções longas crescem em altura, renderizam texto inteiro e mantêm seleção/bloqueio/acessibilidade',
      (tester) async {
        final errors = <FlutterErrorDetails>[];
        final originalOnError = FlutterError.onError;
        FlutterError.onError = (details) {
          errors.add(details);
        };

        const viewport = Size(320, 640);
        tester.view.physicalSize = viewport;
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        List<String>? savedRegionais;
        List<String>? savedDivisoes;
        List<String>? savedSegmentos;

        try {
          await tester.pumpWidget(
            _buildScaledApp(
              theme: TaskFlowTheme.light(),
              textScale: 2.0,
              home: _PerfilSectionsHarness(
                regionais: _LocalPerfilData.longRegionais,
                divisoes: _LocalPerfilData.longDivisoes,
                segmentos: _LocalPerfilData.longSegmentos,
                onSavePayload: (r, d, s) {
                  savedRegionais = r;
                  savedDivisoes = d;
                  savedSegmentos = s;
                },
              ),
            ),
          );
          await tester.pumpAndSettle();

          expect(errors, isEmpty);
          expect(tester.takeException(), isNull);
          expect(find.byType(FilterChip), findsNothing);

          // Asserção estrutural de texto inteiro + altura suficiente em opções longas (inclui bloqueadas)
          _expectFullMultilineOptionRendered(
            tester,
            'Regional Operacional Nordeste',
            viewport,
          );
          _expectFullMultilineOptionRendered(
            tester,
            'Manutenção da Unidade Norte',
            viewport,
          );
          _expectFullMultilineOptionRendered(
            tester,
            'Proteção e supervisão de equipamentos',
            viewport,
          );

          // Estado bloqueado: semântica desabilitada, opacidade e tooltip preservados; toque não seleciona
          final lockedDivisaoSemantics = _findOptionSemantics(
            tester,
            'Manutenção da Unidade Norte',
          );
          expect(lockedDivisaoSemantics.properties.enabled, isFalse);
          expect(lockedDivisaoSemantics.properties.selected, isFalse);

          final lockedOpacity = tester.widget<Opacity>(
            find.ancestor(
              of: find.text('Manutenção da Unidade Norte'),
              matching: find.byType(Opacity),
            ),
          );
          expect(lockedOpacity.opacity, lessThan(1.0));

          final lockedTooltip = tester.widget<Tooltip>(
            find.ancestor(
              of: find.text('Manutenção da Unidade Norte'),
              matching: find.byType(Tooltip),
            ),
          );
          expect(lockedTooltip.message, 'Selecione uma Regional primeiro');

          await tester.ensureVisible(find.text('Manutenção da Unidade Norte'));
          await tester.tap(find.text('Manutenção da Unidade Norte'));
          await tester.pumpAndSettle();
          expect(
            find.text('0 selecionado(s) • 0 disponível(is)'),
            findsNWidgets(2),
          );

          // Seleciona cadeia completa no layout multilinha em 320x640 / 200%
          await tester.ensureVisible(
            find.text('Regional Operacional Nordeste'),
          );
          await tester.tap(find.text('Regional Operacional Nordeste'));
          await tester.pumpAndSettle();

          await tester.ensureVisible(find.text('Manutenção da Unidade Norte'));
          await tester.tap(find.text('Manutenção da Unidade Norte'));
          await tester.pumpAndSettle();

          await tester.ensureVisible(
            find.text('Proteção e supervisão de equipamentos'),
          );
          await tester.tap(
            find.text('Proteção e supervisão de equipamentos'),
          );
          await tester.pumpAndSettle();

          expect(errors, isEmpty);
          expect(find.byIcon(Icons.check), findsNWidgets(3));

          // Após seleção (com ícone de check), altura e texto inteiro continuam sem corte
          _expectFullMultilineOptionRendered(
            tester,
            'Regional Operacional Nordeste',
            viewport,
          );
          _expectFullMultilineOptionRendered(
            tester,
            'Manutenção da Unidade Norte',
            viewport,
          );
          _expectFullMultilineOptionRendered(
            tester,
            'Proteção e supervisão de equipamentos',
            viewport,
          );

          final selectedSegmentoSemantics = _findOptionSemantics(
            tester,
            'Proteção e supervisão de equipamentos',
          );
          expect(selectedSegmentoSemantics.properties.enabled, isTrue);
          expect(selectedSegmentoSemantics.properties.selected, isTrue);

          await tester.ensureVisible(find.text('Salvar Perfil'));
          await tester.tap(find.text('Salvar Perfil'));
          await tester.pumpAndSettle();

          expect(savedRegionais, equals(['r1']));
          expect(savedDivisoes, equals(['d1']));
          expect(savedSegmentos, equals(['s1']));
        } finally {
          FlutterError.onError = originalOnError;
        }
      },
    );

    testWidgets(
      'Em 390x844 / 160% opções longas quebram e crescem em altura; em 768/160% e 1440/100% preserva FilterChip compacto',
      (tester) async {
        final errors = <FlutterErrorDetails>[];
        final originalOnError = FlutterError.onError;
        FlutterError.onError = (details) {
          errors.add(details);
        };

        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        try {
          // 390x844 / 160%: largura/escala restrita -> opção multilinha com altura suficiente
          const narrowSize = Size(390, 844);
          tester.view.physicalSize = narrowSize;
          tester.view.devicePixelRatio = 1.0;

          await tester.pumpWidget(
            _buildScaledApp(
              theme: TaskFlowTheme.light(),
              textScale: 1.6,
              home: _PerfilSectionsHarness(
                initialRegionalIds: const {'r1'},
                initialDivisaoIds: const {'d1'},
                initialSegmentoIds: const {'s1'},
                regionais: _LocalPerfilData.longRegionais,
                divisoes: _LocalPerfilData.longDivisoes,
                segmentos: _LocalPerfilData.longSegmentos,
              ),
            ),
          );
          await tester.pumpAndSettle();

          expect(errors, isEmpty);
          expect(find.byType(FilterChip), findsNothing);
          _expectFullMultilineOptionRendered(
            tester,
            'Proteção e supervisão de equipamentos',
            narrowSize,
          );

          // 768x1024 / 160% e 1440x900 / 100%: preserva densidade compacta com FilterChip
          for (final comfortable in const [
            (size: Size(768, 1024), scale: 1.6),
            (size: Size(1440, 900), scale: 1.0),
          ]) {
            tester.view.physicalSize = comfortable.size;
            tester.view.devicePixelRatio = 1.0;

            await tester.pumpWidget(
              _buildScaledApp(
                theme: TaskFlowTheme.light(),
                textScale: comfortable.scale,
                home: _PerfilSectionsHarness(
                  regionais: _LocalPerfilData.longRegionais,
                  divisoes: _LocalPerfilData.longDivisoes,
                  segmentos: _LocalPerfilData.longSegmentos,
                ),
              ),
            );
            await tester.pumpAndSettle();

            expect(errors, isEmpty);
            expect(find.byType(FilterChip), findsNWidgets(6));
          }
        } finally {
          FlutterError.onError = originalOnError;
        }
      },
    );
  });

  group('PerfilUsuarioSectionCard — Bloqueios e fluxo de associação em cadeia', () {
    testWidgets(
      'Preserva indicador de bloqueados, cadeia Regional -> Divisão -> Segmento e payload [r1], [d1], [s1]',
      (tester) async {
        tester.view.physicalSize = const Size(1280, 900);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        List<String>? savedRegionais;
        List<String>? savedDivisoes;
        List<String>? savedSegmentos;

        await tester.pumpWidget(
          _buildScaledApp(
            theme: TaskFlowTheme.light(),
            textScale: 1.0,
            home: _PerfilSectionsHarness(
              regionais: _LocalPerfilData.regionais,
              divisoes: _LocalPerfilData.divisoes,
              segmentos: _LocalPerfilData.segmentos,
              onSavePayload: (r, d, s) {
                savedRegionais = r;
                savedDivisoes = d;
                savedSegmentos = s;
              },
            ),
          ),
        );
        await tester.pumpAndSettle();

        // Indicador de bloqueados: onSelected == null + Opacity + Tooltip
        final divisaoNorteChipBefore = tester.widget<FilterChip>(
          find.ancestor(
            of: find.text('Divisão Norte'),
            matching: find.byType(FilterChip),
          ),
        );
        expect(divisaoNorteChipBefore.onSelected, isNull);

        final divisaoNorteOpacity = tester.widget<Opacity>(
          find.ancestor(
            of: find.text('Divisão Norte'),
            matching: find.byType(Opacity),
          ),
        );
        expect(divisaoNorteOpacity.opacity, lessThan(1.0));

        final divisaoTooltipBefore = tester.widget<Tooltip>(
          find.ancestor(
            of: find.text('Divisão Norte'),
            matching: find.byType(Tooltip),
          ),
        );
        expect(divisaoTooltipBefore.message, 'Selecione uma Regional primeiro');

        // 1. Selecionar Regional r1
        await tester.ensureVisible(find.text('Regional Nordeste'));
        await tester.tap(find.text('Regional Nordeste'));
        await tester.pumpAndSettle();

        expect(find.text('1 selecionado(s)'), findsOneWidget);
        expect(find.text('0 selecionado(s) • 1 disponível(is)'), findsOneWidget);
        expect(
          find.text(
            'Selecione ao menos uma Divisão acima para habilitar os segmentos correspondentes.',
          ),
          findsOneWidget,
        );

        final divisaoNorteChipEnabled = tester.widget<FilterChip>(
          find.ancestor(
            of: find.text('Divisão Norte'),
            matching: find.byType(FilterChip),
          ),
        );
        expect(divisaoNorteChipEnabled.onSelected, isNotNull);

        final divisaoSulTooltip = tester.widget<Tooltip>(
          find.ancestor(
            of: find.text('Divisão Sul'),
            matching: find.byType(Tooltip),
          ),
        );
        expect(
          divisaoSulTooltip.message,
          'Divisão não cadastrada para a(s) regional(is) selecionada(s)',
        );

        // 2. Selecionar Divisão d1
        await tester.ensureVisible(find.text('Divisão Norte'));
        await tester.tap(find.text('Divisão Norte'));
        await tester.pumpAndSettle();

        expect(find.text('1 selecionado(s) • 1 disponível(is)'), findsOneWidget);
        expect(find.text('0 selecionado(s) • 1 disponível(is)'), findsOneWidget);

        final segmentoS2Tooltip = tester.widget<Tooltip>(
          find.ancestor(
            of: find.text('Subestações'),
            matching: find.byType(Tooltip),
          ),
        );
        expect(
          segmentoS2Tooltip.message,
          'Segmento não cadastrado para a(s) divisão(ões) selecionada(s)',
        );

        // 3. Selecionar Segmento s1
        await tester.ensureVisible(find.text('Linhas de Transmissão'));
        await tester.tap(find.text('Linhas de Transmissão'));
        await tester.pumpAndSettle();

        expect(
          find.text('1 selecionado(s) • 1 disponível(is)'),
          findsNWidgets(2),
        );

        // 4. Confirmar payload ['r1'], ['d1'], ['s1']
        await tester.ensureVisible(find.text('Salvar Perfil'));
        await tester.tap(find.text('Salvar Perfil'));
        await tester.pumpAndSettle();

        expect(savedRegionais, equals(['r1']));
        expect(savedDivisoes, equals(['d1']));
        expect(savedSegmentos, equals(['s1']));

        // 5. Desmarcar Divisão d1 limpa Segmento s1
        await tester.ensureVisible(find.text('Divisão Norte'));
        await tester.tap(find.text('Divisão Norte'));
        await tester.pumpAndSettle();

        expect(find.text('0 selecionado(s) • 1 disponível(is)'), findsOneWidget);
        expect(find.text('0 selecionado(s) • 0 disponível(is)'), findsOneWidget);

        // 6. Re-selecionar d1 e s1 e desmarcar Regional r1 limpa d1 e s1
        await tester.tap(find.text('Divisão Norte'));
        await tester.pumpAndSettle();
        await tester.ensureVisible(find.text('Linhas de Transmissão'));
        await tester.tap(find.text('Linhas de Transmissão'));
        await tester.pumpAndSettle();

        await tester.ensureVisible(find.text('Regional Nordeste'));
        await tester.tap(find.text('Regional Nordeste'));
        await tester.pumpAndSettle();

        expect(find.text('0 selecionado(s)'), findsOneWidget);
        expect(
          find.text('0 selecionado(s) • 0 disponível(is)'),
          findsNWidgets(2),
        );
      },
    );
  });

  group('PerfilUsuarioSectionCard — Preservação de Escuro/AXIA e contraste TFDS Claro', () {
    for (final entry in <String, ThemeData>{
      'Escuro': TaskFlowTheme.dark(),
      'AXIA': TaskFlowTheme.axia(),
    }.entries) {
      testWidgets(
        'Preserva apresentação anterior, bloqueios e interações no tema ${entry.key}',
        (tester) async {
          tester.view.physicalSize = const Size(1440, 900);
          tester.view.devicePixelRatio = 1.0;
          addTearDown(tester.view.resetPhysicalSize);
          addTearDown(tester.view.resetDevicePixelRatio);

          await tester.pumpWidget(
            _buildScaledApp(
              theme: entry.value,
              textScale: 1.0,
              home: _PerfilSectionsHarness(
                regionais: _LocalPerfilData.regionais,
                divisoes: _LocalPerfilData.divisoes,
                segmentos: _LocalPerfilData.segmentos,
              ),
            ),
          );
          await tester.pumpAndSettle();

          expect(tester.takeException(), isNull);
          expect(
            find.byKey(const Key('claro_perfil_section_Regionais')),
            findsNothing,
          );
          expect(find.byType(Card), findsNWidgets(3));

          final lockedOpacity = tester.widget<Opacity>(
            find.ancestor(
              of: find.text('Divisão Norte'),
              matching: find.byType(Opacity),
            ),
          );
          expect(lockedOpacity.opacity, equals(0.38));

          await tester.tap(find.text('Regional Nordeste'));
          await tester.pumpAndSettle();
          expect(find.text('1 selecionado(s)'), findsOneWidget);
        },
      );
    }

    testWidgets(
      'Tokens TFDS do tema Claro atendem WCAG AA (>= 4.5:1)',
      (tester) async {
        late BuildContext capturedContext;
        await tester.pumpWidget(
          MaterialApp(
            theme: TaskFlowTheme.light(),
            home: Builder(
              builder: (context) {
                capturedContext = context;
                return const Scaffold(body: SizedBox.shrink());
              },
            ),
          ),
        );

        final colors = capturedContext.tfColors;
        expect(
          _wcagContrastRatio(colors.textPrimary, colors.surface),
          greaterThanOrEqualTo(4.5),
        );
        expect(
          _wcagContrastRatio(colors.textSecondary, colors.surfaceSecondary),
          greaterThanOrEqualTo(4.5),
        );
        expect(
          _wcagContrastRatio(colors.primaryForeground, colors.primary),
          greaterThanOrEqualTo(4.5),
        );
        expect(
          _wcagContrastRatio(colors.primaryPressed, colors.infoBackground),
          greaterThanOrEqualTo(4.5),
        );
        expect(
          _wcagContrastRatio(
            TFPrimitiveColors.amber700,
            TFPrimitiveColors.amber50,
          ),
          greaterThanOrEqualTo(4.5),
        );
        expect(
          _wcagContrastRatio(
            const Color(0xFF6B21A8),
            const Color(0xFFF3E8FF),
          ),
          greaterThanOrEqualTo(4.5),
        );
        expect(
          _wcagContrastRatio(
            TFPrimitiveColors.red700,
            TFPrimitiveColors.red50,
          ),
          greaterThanOrEqualTo(4.5),
        );
        expect(
          _wcagContrastRatio(
            colors.warningForeground,
            TFPrimitiveColors.amber50,
          ),
          greaterThanOrEqualTo(4.5),
        );
      },
    );
  });
}
