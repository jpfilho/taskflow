import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:task2026/design_system/taskflow_design_system.dart';
import 'package:task2026/models/at.dart';
import 'package:task2026/models/si.dart';
import 'package:task2026/models/status.dart';
import 'package:task2026/services/at_service.dart';
import 'package:task2026/services/si_service.dart';
import 'package:task2026/services/status_service.dart';
import 'package:task2026/widgets/at_view.dart';
import 'package:task2026/widgets/common/sap_table_style.dart';
import 'package:task2026/widgets/si_view.dart';

import '../integracao_local/captura_r3.dart';

const List<int> _expectedRowsPerPageOptions = [
  50,
  100,
  200,
  300,
  400,
  500,
  1000,
];

String _formatRowsPerPagePtBr(int value) {
  final digits = value.toString();
  final buffer = StringBuffer();
  for (int i = 0; i < digits.length; i++) {
    final remaining = digits.length - i;
    if (i > 0 && remaining % 3 == 0) {
      buffer.write('.');
    }
    buffer.write(digits[i]);
  }
  return buffer.toString();
}

class _ATQueryCall {
  final List<String>? filtroStatus;
  final List<String>? filtroLocal;
  final List<String>? filtroStatusUsuario;
  final DateTime? dataInicio;
  final DateTime? dataFim;
  final int? limit;
  final int? offset;

  const _ATQueryCall({
    this.filtroStatus,
    this.filtroLocal,
    this.filtroStatusUsuario,
    this.dataInicio,
    this.dataFim,
    this.limit,
    this.offset,
  });
}

class _SIQueryCall {
  final List<String>? filtroStatus;
  final List<String>? filtroLocal;
  final List<String>? filtroStatusUsuario;
  final DateTime? dataInicio;
  final DateTime? dataFim;
  final int? limit;
  final int? offset;
  final String? orderBy;
  final bool ascending;

  const _SIQueryCall({
    this.filtroStatus,
    this.filtroLocal,
    this.filtroStatusUsuario,
    this.dataInicio,
    this.dataFim,
    this.limit,
    this.offset,
    this.orderBy,
    required this.ascending,
  });
}

class _FakeStatusService implements StatusService {
  final StreamController<String> _controller =
      StreamController<String>.broadcast();

  @override
  Stream<String> get statusChangeStream => _controller.stream;

  @override
  Future<List<Status>> getAllStatus() async => const [];

  void dispose() {
    _controller.close();
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _FakeATService implements ATService {
  final List<AT> dataset;
  final Set<String> programadasIds;
  final List<_ATQueryCall> pagedCalls = [];
  final List<_ATQueryCall> allCalls = [];
  final List<_ATQueryCall> countCalls = [];
  int contarCalls = 0;

  Future<List<AT>> Function(_ATQueryCall call, List<AT> defaultResult)?
      onPagedQuery;
  Future<Map<String, List<String>>>? pendingFilterOptions;

  _FakeATService({
    required this.dataset,
    this.programadasIds = const {},
  });

  List<AT> _applyFilters({
    List<String>? filtroStatus,
    List<String>? filtroLocal,
    List<String>? filtroStatusUsuario,
    DateTime? dataInicio,
    DateTime? dataFim,
  }) {
    return dataset.where((at) {
      if (filtroStatus != null && filtroStatus.isNotEmpty) {
        if (!filtroStatus.contains(at.statusSistema)) return false;
      }
      if (filtroLocal != null && filtroLocal.isNotEmpty) {
        final localVal = (at.local ?? at.localInstalacao ?? '').toLowerCase();
        if (!filtroLocal.any((f) => localVal.contains(f.toLowerCase()))) {
          return false;
        }
      }
      if (filtroStatusUsuario != null && filtroStatusUsuario.isNotEmpty) {
        if (!filtroStatusUsuario.contains(at.statusUsuario)) return false;
      }
      if (dataInicio != null) {
        if (at.dataInicio == null || at.dataInicio!.isBefore(dataInicio)) {
          return false;
        }
      }
      if (dataFim != null) {
        if (at.dataFim == null || at.dataFim!.isAfter(dataFim)) {
          return false;
        }
      }
      return true;
    }).toList();
  }

  @override
  Future<List<AT>> buscarATs({
    required String termo,
    List<String>? filtroStatus,
    List<String>? filtroLocal,
    List<String>? filtroStatusUsuario,
    DateTime? dataInicio,
    DateTime? dataFim,
  }) async {
    final needle = termo.toLowerCase();
    return _applyFilters(
      filtroStatus: filtroStatus,
      filtroLocal: filtroLocal,
      filtroStatusUsuario: filtroStatusUsuario,
      dataInicio: dataInicio,
      dataFim: dataFim,
    ).where((item) =>
        item.autorzTrab.toLowerCase().contains(needle) ||
        (item.textoBreve ?? '').toLowerCase().contains(needle)).toList();
  }

  @override
  Future<List<AT>> getAllATs({
    List<String>? filtroStatus,
    List<String>? filtroLocal,
    List<String>? filtroStatusUsuario,
    DateTime? dataInicio,
    DateTime? dataFim,
    int? limit,
    int? offset,
  }) async {
    final call = _ATQueryCall(
      filtroStatus:
          filtroStatus == null ? null : List<String>.from(filtroStatus),
      filtroLocal: filtroLocal == null ? null : List<String>.from(filtroLocal),
      filtroStatusUsuario: filtroStatusUsuario == null
          ? null
          : List<String>.from(filtroStatusUsuario),
      dataInicio: dataInicio,
      dataFim: dataFim,
      limit: limit,
      offset: offset,
    );
    allCalls.add(call);

    final filtered = _applyFilters(
      filtroStatus: filtroStatus,
      filtroLocal: filtroLocal,
      filtroStatusUsuario: filtroStatusUsuario,
      dataInicio: dataInicio,
      dataFim: dataFim,
    );

    if (limit == null && offset == null) {
      return filtered;
    }

    pagedCalls.add(call);
    final start = offset ?? 0;
    final page = start >= filtered.length
        ? <AT>[]
        : filtered.skip(start).take(limit ?? filtered.length).toList();

    if (onPagedQuery != null) {
      return onPagedQuery!(call, page);
    }
    return page;
  }

  @override
  Future<({List<AT> itens, int total})> getPaginaATs({
    List<String>? filtroStatus,
    List<String>? filtroLocal,
    List<String>? filtroStatusUsuario,
    DateTime? dataInicio,
    DateTime? dataFim,
    required int limit,
    required int offset,
  }) async {
    final itens = await getAllATs(
      filtroStatus: filtroStatus,
      filtroLocal: filtroLocal,
      filtroStatusUsuario: filtroStatusUsuario,
      dataInicio: dataInicio,
      dataFim: dataFim,
      limit: limit,
      offset: offset,
    );
    final total = await contarATs(
      filtroStatus: filtroStatus,
      filtroLocal: filtroLocal,
      filtroStatusUsuario: filtroStatusUsuario,
      dataInicio: dataInicio,
      dataFim: dataFim,
    );
    return (itens: itens, total: total);
  }

  @override
  Future<int> contarATs({
    List<String>? filtroStatus,
    List<String>? filtroLocal,
    List<String>? filtroStatusUsuario,
    DateTime? dataInicio,
    DateTime? dataFim,
  }) async {
    contarCalls++;
    countCalls.add(
      _ATQueryCall(
        filtroStatus:
            filtroStatus == null ? null : List<String>.from(filtroStatus),
        filtroLocal:
            filtroLocal == null ? null : List<String>.from(filtroLocal),
        filtroStatusUsuario: filtroStatusUsuario == null
            ? null
            : List<String>.from(filtroStatusUsuario),
        dataInicio: dataInicio,
        dataFim: dataFim,
      ),
    );
    return _applyFilters(
      filtroStatus: filtroStatus,
      filtroLocal: filtroLocal,
      filtroStatusUsuario: filtroStatusUsuario,
      dataInicio: dataInicio,
      dataFim: dataFim,
    ).length;
  }

  @override
  Future<Map<String, List<String>>> getValoresFiltros() async {
    if (pendingFilterOptions != null) return pendingFilterOptions!;
    final status = dataset
        .map((a) => a.statusSistema)
        .whereType<String>()
        .toSet()
        .toList()
      ..sort();
    final local = dataset
        .map((a) => a.local ?? a.localInstalacao)
        .whereType<String>()
        .toSet()
        .toList()
      ..sort();
    final statusUsr = dataset
        .map((a) => a.statusUsuario)
        .whereType<String>()
        .toSet()
        .toList()
      ..sort();
    return {
      'status': status,
      'local': local,
      'statusUsuario': statusUsr,
    };
  }

  @override
  Future<List<Map<String, dynamic>>> getATsProgramadas() async {
    return dataset
        .where((at) => programadasIds.contains(at.id))
        .map(
          (at) => <String, dynamic>{
            'vinculo_id': 'v-${at.id}',
            'vinculado_em': DateTime(2026, 6, 1),
            'at': <String, dynamic>{
              'id': at.id,
              'autorz_trab': at.autorzTrab,
            },
            'tarefa': <String, dynamic>{
              'id': 'task-${at.id}',
              'tarefa': 'Tarefa ${at.autorzTrab}',
              'status': 'PROG',
            },
          },
        )
        .toList();
  }

  @override
  Future<List<AT>> getAllATsSemPaginacao() async => List<AT>.from(dataset);

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _FakeSIService implements SIService {
  final List<SI> dataset;
  final List<_SIQueryCall> pagedCalls = [];
  final List<_SIQueryCall> allCalls = [];
  final List<_SIQueryCall> countCalls = [];
  int contarCalls = 0;
  Future<Map<String, List<String>>>? pendingFilterOptions;

  Future<List<SI>> Function(_SIQueryCall call, List<SI> defaultResult)?
      onPagedQuery;

  _FakeSIService({required this.dataset});

  List<SI> _applyFilters({
    List<String>? filtroStatus,
    List<String>? filtroLocal,
    List<String>? filtroStatusUsuario,
    DateTime? dataInicio,
    DateTime? dataFim,
  }) {
    return dataset.where((si) {
      if (filtroStatus != null && filtroStatus.isNotEmpty) {
        if (!filtroStatus.contains(si.statusSistema)) return false;
      }
      if (filtroLocal != null && filtroLocal.isNotEmpty) {
        final localVal = (si.local ?? si.localInstalacao ?? '').toLowerCase();
        if (!filtroLocal.any((f) => localVal.contains(f.toLowerCase()))) {
          return false;
        }
      }
      if (filtroStatusUsuario != null && filtroStatusUsuario.isNotEmpty) {
        if (!filtroStatusUsuario.contains(si.statusUsuario)) return false;
      }
      if (dataInicio != null) {
        if (si.dataInicio == null || si.dataInicio!.isBefore(dataInicio)) {
          return false;
        }
      }
      if (dataFim != null) {
        if (si.dataFim == null || si.dataFim!.isAfter(dataFim)) {
          return false;
        }
      }
      return true;
    }).toList();
  }

  List<SI> _applySort(List<SI> list, String? orderBy, bool ascending) {
    final sorted = List<SI>.from(list);
    final col = orderBy ?? 'data_inicio';
    sorted.sort((a, b) {
      int cmp;
      switch (col) {
        case 'solicitacao':
          cmp = a.solicitacao.compareTo(b.solicitacao);
          break;
        case 'data_fim':
          cmp = (a.dataFim ?? DateTime(1970))
              .compareTo(b.dataFim ?? DateTime(1970));
          break;
        case 'data_inicio':
        default:
          cmp = (a.dataInicio ?? DateTime(1970))
              .compareTo(b.dataInicio ?? DateTime(1970));
          break;
      }
      return ascending ? cmp : -cmp;
    });
    return sorted;
  }

  @override
  Future<List<SI>> buscarSIs({
    required String termo,
    List<String>? filtroStatus,
    List<String>? filtroLocal,
    List<String>? filtroStatusUsuario,
    DateTime? dataInicio,
    DateTime? dataFim,
    String? orderBy,
    bool ascending = false,
  }) async {
    final needle = termo.toLowerCase();
    return _applyFilters(
      filtroStatus: filtroStatus,
      filtroLocal: filtroLocal,
      filtroStatusUsuario: filtroStatusUsuario,
      dataInicio: dataInicio,
      dataFim: dataFim,
    ).where((item) =>
        item.solicitacao.toLowerCase().contains(needle) ||
        (item.textoBreve ?? '').toLowerCase().contains(needle)).toList();
  }

  @override
  Future<List<SI>> getAllSIs({
    List<String>? filtroStatus,
    List<String>? filtroLocal,
    List<String>? filtroStatusUsuario,
    DateTime? dataInicio,
    DateTime? dataFim,
    int? limit,
    int? offset,
    String? orderBy,
    bool ascending = false,
  }) async {
    final call = _SIQueryCall(
      filtroStatus:
          filtroStatus == null ? null : List<String>.from(filtroStatus),
      filtroLocal: filtroLocal == null ? null : List<String>.from(filtroLocal),
      filtroStatusUsuario: filtroStatusUsuario == null
          ? null
          : List<String>.from(filtroStatusUsuario),
      dataInicio: dataInicio,
      dataFim: dataFim,
      limit: limit,
      offset: offset,
      orderBy: orderBy,
      ascending: ascending,
    );
    allCalls.add(call);

    final filtered = _applySort(
      _applyFilters(
        filtroStatus: filtroStatus,
        filtroLocal: filtroLocal,
        filtroStatusUsuario: filtroStatusUsuario,
        dataInicio: dataInicio,
        dataFim: dataFim,
      ),
      orderBy,
      ascending,
    );

    if (limit == null && offset == null) {
      return filtered;
    }

    pagedCalls.add(call);
    final start = offset ?? 0;
    final page = start >= filtered.length
        ? <SI>[]
        : filtered.skip(start).take(limit ?? filtered.length).toList();

    if (onPagedQuery != null) {
      return onPagedQuery!(call, page);
    }
    return page;
  }

  @override
  Future<int> contarSIs({
    List<String>? filtroStatus,
    List<String>? filtroLocal,
    List<String>? filtroStatusUsuario,
    DateTime? dataInicio,
    DateTime? dataFim,
  }) async {
    contarCalls++;
    countCalls.add(
      _SIQueryCall(
        filtroStatus:
            filtroStatus == null ? null : List<String>.from(filtroStatus),
        filtroLocal:
            filtroLocal == null ? null : List<String>.from(filtroLocal),
        filtroStatusUsuario: filtroStatusUsuario == null
            ? null
            : List<String>.from(filtroStatusUsuario),
        dataInicio: dataInicio,
        dataFim: dataFim,
        ascending: false,
      ),
    );
    return _applyFilters(
      filtroStatus: filtroStatus,
      filtroLocal: filtroLocal,
      filtroStatusUsuario: filtroStatusUsuario,
      dataInicio: dataInicio,
      dataFim: dataFim,
    ).length;
  }

  @override
  Future<Map<String, List<String>>> getValoresFiltros() async {
    if (pendingFilterOptions != null) return pendingFilterOptions!;
    final status = dataset
        .map((s) => s.statusSistema)
        .whereType<String>()
        .toSet()
        .toList()
      ..sort();
    final local = dataset
        .map((s) => s.local ?? s.localInstalacao)
        .whereType<String>()
        .toSet()
        .toList()
      ..sort();
    final statusUsr = dataset
        .map((s) => s.statusUsuario)
        .whereType<String>()
        .toSet()
        .toList()
      ..sort();
    return {
      'status': status,
      'local': local,
      'statusUsuario': statusUsr,
    };
  }

  @override
  Future<List<Map<String, dynamic>>> getSIsProgramadas() async => const [];

  @override
  Future<List<SI>> getAllSIsSemPaginacao() async => List<SI>.from(dataset);

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

List<AT> _buildFakeATs(
  int count, {
  String prefix = 'AT',
  String Function(int index)? statusBuilder,
  int Function(int index)? yearBuilder,
}) {
  return List.generate(count, (i) {
    final n = i + 1;
    final year = yearBuilder != null ? yearBuilder(i) : 2026;
    final month = ((i % 12) + 1).toString().padLeft(2, '0');
    final day = ((i % 20) + 1).toString().padLeft(2, '0');
    final status = statusBuilder != null ? statusBuilder(i) : 'PREP';
    return AT.fromMap({
      'id': 'at-$prefix-$n',
      'autorz_trab': '$prefix-${n.toString().padLeft(4, '0')}',
      'texto_breve': 'Atividade $prefix $n',
      'local': 'LOC-${(i % 3) + 1}',
      'local_instalacao': 'INST-${(i % 3) + 1}',
      'status_sistema': status,
      'status_usuario': 'ABER',
      'data_inicio': '$year-$month-$day',
      'data_fim': '$year-$month-$day',
      'cntr_trab': 'CNTR-A',
    });
  });
}

List<SI> _buildFakeSIs(
  int count, {
  String prefix = 'SI',
  String Function(int index)? statusBuilder,
}) {
  return List.generate(count, (i) {
    final n = i + 1;
    final month = ((i % 12) + 1).toString().padLeft(2, '0');
    final day = ((i % 20) + 1).toString().padLeft(2, '0');
    final status = statusBuilder != null ? statusBuilder(i) : 'CRI.';
    return SI.fromMap({
      'id': 'si-$prefix-$n',
      'solicitacao': '$prefix-${n.toString().padLeft(4, '0')}',
      'tipo': 'M1',
      'texto_breve': 'Solicitação $prefix $n',
      'local': 'LOC-${(i % 3) + 1}',
      'local_instalacao': 'INST-${(i % 3) + 1}',
      'status_sistema': status,
      'status_usuario': 'ABER',
      'data_inicio': '2026-$month-$day',
      'data_fim': '2026-$month-$day',
      'cen': 'C01',
      'cntr_trab': 'CNTR-A',
      'created_at': '2026-$month-${day}T08:00:00Z',
    });
  });
}

Widget _wrapApp(Widget child, {double textScale = 1.0}) {
  final tema = TaskFlowTheme.light();
  return MaterialApp(
    debugShowCheckedModeBanner: false,
    theme: const bool.fromEnvironment('TASKFLOW_CAPTURAS_R3')
        ? tema.copyWith(
            textTheme: tema.textTheme.apply(fontFamily: 'Roboto'),
            primaryTextTheme: tema.primaryTextTheme.apply(fontFamily: 'Roboto'),
          )
        : tema,
    builder: (context, innerChild) {
      final media = MediaQuery.of(context);
      return MediaQuery(
        data: media.copyWith(textScaler: TextScaler.linear(textScale)),
        child: innerChild!,
      );
    },
    home: child,
  );
}

void _expectEqualATFilters(_ATQueryCall a, _ATQueryCall b) {
  expect(a.filtroStatus, b.filtroStatus);
  expect(a.filtroLocal, b.filtroLocal);
  expect(a.filtroStatusUsuario, b.filtroStatusUsuario);
  expect(a.dataInicio, b.dataInicio);
  expect(a.dataFim, b.dataFim);
}

void _expectEqualSIFilters(
  _SIQueryCall a,
  _SIQueryCall b, {
  bool checkSort = true,
}) {
  expect(a.filtroStatus, b.filtroStatus);
  expect(a.filtroLocal, b.filtroLocal);
  expect(a.filtroStatusUsuario, b.filtroStatusUsuario);
  expect(a.dataInicio, b.dataInicio);
  expect(a.dataFim, b.dataFim);
  if (checkSort) {
    expect(a.orderBy, b.orderBy);
    expect(a.ascending, b.ascending);
  }
}

Finder _rowsPerPageSemanticsFinder(Key paginationBarKey) {
  return find.descendant(
    of: find.byKey(paginationBarKey),
    matching: find.bySemanticsLabel(
      RegExp('Linhas por página', caseSensitive: false),
    ),
  );
}

Finder _paginationIconButtonFinder(Key paginationBarKey, String tooltip) {
  return find.descendant(
    of: find.byKey(paginationBarKey),
    matching: find.byWidgetPredicate(
      (widget) => widget is IconButton && widget.tooltip == tooltip,
    ),
  );
}

Finder _rowsPerPageTriggerFinder(Key paginationBarKey) {
  final bar = find.byKey(paginationBarKey);
  final dropdown = find.descendant(
    of: bar,
    matching: find.byType(DropdownButton<int>),
  );
  if (dropdown.evaluate().isNotEmpty) return dropdown.first;

  final popup = find.descendant(
    of: bar,
    matching: find.byType(PopupMenuButton<int>),
  );
  if (popup.evaluate().isNotEmpty) return popup.first;

  final dropdownMenu = find.descendant(
    of: bar,
    matching: find.byType(DropdownMenu<int>),
  );
  if (dropdownMenu.evaluate().isNotEmpty) return dropdownMenu.first;

  return _rowsPerPageSemanticsFinder(paginationBarKey).first;
}

FocusNode? _findFocusableNodeIn(Finder container) {
  final matches = container.evaluate();
  if (matches.isEmpty) return null;
  final containerElement = matches.first;
  final descendants = <Element>{};
  void collect(Element element) {
    descendants.add(element);
    element.visitChildren(collect);
  }

  collect(containerElement);
  for (final node in FocusManager.instance.rootScope.traversalDescendants) {
    if (node.canRequestFocus &&
        node.context != null &&
        descendants.contains(node.context)) {
      return node;
    }
  }
  final ancestorNode = Focus.maybeOf(containerElement);
  if (ancestorNode != null && ancestorNode.canRequestFocus) {
    return ancestorNode;
  }
  return null;
}

Future<void> _selectRowsPerPage(
  WidgetTester tester,
  Key paginationBarKey,
  int targetValue, {
  bool settle = true,
  bool verifyOptions = false,
}) async {
  final bar = find.byKey(paginationBarKey);
  expect(bar, findsOneWidget);

  final dropdown = find.descendant(
    of: bar,
    matching: find.byType(DropdownButton<int>),
  );
  final segmented = find.descendant(
    of: bar,
    matching: find.byType(SegmentedButton<int>),
  );

  final targetLabel = _formatRowsPerPagePtBr(targetValue);

  if (segmented.evaluate().isNotEmpty) {
    if (verifyOptions) {
      for (final opt in _expectedRowsPerPageOptions) {
        final label = _formatRowsPerPagePtBr(opt);
        expect(
          find.descendant(of: segmented, matching: find.text(label)),
          findsOneWidget,
        );
      }
    }
    await tester.tap(
      find.descendant(of: segmented, matching: find.text(targetLabel)),
    );
    await tester.pump();
    if (settle) {
      await tester.pumpAndSettle();
    } else {
      await tester.pump(const Duration(milliseconds: 50));
    }
    return;
  }

  if (verifyOptions && dropdown.evaluate().isNotEmpty) {
    expect(SapTableStyle.rowsPerPageOptions, _expectedRowsPerPageOptions);
    final dropdownWidget = tester.widget<DropdownButton<int>>(dropdown.first);
    expect(
      dropdownWidget.items?.map((item) => item.value).toList(),
      SapTableStyle.rowsPerPageOptions,
    );
  }

  final trigger = _rowsPerPageTriggerFinder(paginationBarKey);
  await tester.ensureVisible(trigger);
  await tester.tap(trigger);
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 300));

  if (verifyOptions) {
    for (final opt in _expectedRowsPerPageOptions) {
      final label = _formatRowsPerPagePtBr(opt);
      expect(find.textContaining(label), findsWidgets);
    }
    // Confirma formatação pt-BR específica para 1.000 no seletor
    expect(find.textContaining('1.000'), findsWidgets);
  }

  Finder optionFinder = find.byWidgetPredicate(
    (widget) =>
        (widget is DropdownMenuItem<int> && widget.value == targetValue) ||
        (widget is PopupMenuItem<int> && widget.value == targetValue),
  );
  if (optionFinder.evaluate().isEmpty) {
    final exactOption = find.text(targetLabel);
    optionFinder = exactOption.evaluate().isNotEmpty
        ? exactOption
        : find.textContaining(targetLabel);
  }

  final targetOption = optionFinder.last;
  await tester.ensureVisible(targetOption);
  await tester.pump();
  await tester.tap(targetOption, warnIfMissed: false);
  await tester.pump();
  if (settle) {
    await tester.pumpAndSettle();
  } else {
    await tester.pump(const Duration(milliseconds: 300));
  }
}

Future<void> _selectRowsPerPageByKeyboard(
  WidgetTester tester,
  Key paginationBarKey,
  int targetValue,
) async {
  final trigger = _rowsPerPageTriggerFinder(paginationBarKey);
  final focusNode = _findFocusableNodeIn(trigger);
  expect(focusNode, isNotNull);

  focusNode!.requestFocus();
  await tester.pump();
  expect(focusNode.hasFocus, isTrue);

  await tester.sendKeyEvent(LogicalKeyboardKey.enter);
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 300));

  final targetLabel = _formatRowsPerPagePtBr(targetValue);
  expect(find.textContaining(targetLabel), findsWidgets);

  for (int step = 0; step < 12; step++) {
    final primaryContext = FocusManager.instance.primaryFocus?.context;
    if (primaryContext != null) {
      final focusedMatch = find.descendant(
        of: find.byElementPredicate((e) => e == primaryContext),
        matching: find.byWidgetPredicate(
          (w) =>
              (w is DropdownMenuItem<int> && w.value == targetValue) ||
              (w is PopupMenuItem<int> && w.value == targetValue) ||
              (w is Text && (w.data?.contains(targetLabel) ?? false)),
        ),
      );
      if (focusedMatch.evaluate().isNotEmpty) {
        break;
      }
    }
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));
  }

  await tester.sendKeyEvent(LogicalKeyboardKey.enter);
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('Busca de ATs encontra um registro fora da primeira página',
      (tester) async {
    tester.view.physicalSize = const Size(1440, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await prepararCapturaR3(tester);
    final dataset = _buildFakeATs(70);
    final alvo = dataset.last.autorzTrab;
    final service = _FakeATService(dataset: dataset);
    final status = _FakeStatusService();
    addTearDown(status.dispose);
    Widget view(String termo) => _wrapApp(ATView(
      atService: service, statusService: status,
      initialCanEditTasks: false, initialViewMode: 'tabela',
      useFilterCache: false, searchQuery: termo,
    ));
    await tester.pumpWidget(view(''));
    await tester.pumpAndSettle();
    expect(find.text(alvo), findsNothing);
    await tester.pumpWidget(view(alvo));
    await tester.pumpAndSettle();
    expect(find.text(alvo), findsWidgets);
    await tester.pumpWidget(view('SEM-CORRESPONDENCIA'));
    await tester.pumpAndSettle();
    expect(find.text(alvo), findsNothing);
  });

  testWidgets('Busca de SIs encontra um registro fora da primeira página',
      (tester) async {
    tester.view.physicalSize = const Size(1440, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await prepararCapturaR3(tester);
    final dataset = _buildFakeSIs(70);
    final alvo = dataset.last.solicitacao;
    final service = _FakeSIService(dataset: dataset);
    final status = _FakeStatusService();
    addTearDown(status.dispose);
    Widget view(String termo) => _wrapApp(SIView(
      siService: service, statusService: status,
      initialModoVisualizacao: 'tabela',
      canEditTasksOverride: false, enableFilterCache: false,
      searchQuery: termo,
    ));
    await tester.pumpWidget(view('SEM-CORRESPONDENCIA'));
    await tester.pumpAndSettle();
    expect(find.text(alvo), findsNothing);
    await tester.pumpWidget(view(alvo));
    await tester.pumpAndSettle();
    expect(find.text(alvo), findsWidgets);
  });

  group('ATView - Linhas por página', () {
    testWidgets('aguarda filtros e distingue falha de consulta de lista vazia', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(1440, 900);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await prepararCapturaR3(tester);
      final filtros = Completer<Map<String, List<String>>>();
      final service = _FakeATService(dataset: _buildFakeATs(2))
        ..pendingFilterOptions = filtros.future;
      final statusService = _FakeStatusService();
      addTearDown(statusService.dispose);
      var falhar = true;
      service.onPagedQuery = (_, resultado) async {
        if (falhar) throw StateError('falha controlada');
        return resultado;
      };
      await tester.pumpWidget(
        _wrapApp(
          ATView(
            atService: service,
            statusService: statusService,
            initialCanEditTasks: false,
            initialViewMode: 'tabela',
            useFilterCache: false,
          ),
        ),
      );
      expect(find.text('Carregando ATs...'), findsOneWidget);
      expect(find.text('Nenhuma AT encontrada'), findsNothing);
      expect(service.pagedCalls, isEmpty);

      filtros.complete({'status': ['PREP']});
      await tester.pumpAndSettle();
      expect(find.text('Não foi possível carregar as ATs'), findsOneWidget);
      expect(find.text('Nenhuma AT encontrada'), findsNothing);
      expect(find.text('Página 1 de 1'), findsNothing);
      await capturarR3(tester, 'ats-erro-carga', pasta: 'r7');

      falhar = false;
      await tester.tap(find.text('Tentar novamente'));
      await tester.pumpAndSettle();
      expect(find.text('Não foi possível carregar as ATs'), findsNothing);
      expect(find.text('• 2 nesta página'), findsOneWidget);
      expect(service.pagedCalls, hasLength(2));
    });

    testWidgets(
      '1.051 registros: padrão 50, opções pt-BR até 1.000, página 1 (1.000) e página 2 (51), retorno para 50 e filtros/datas preservados',
      (tester) async {
        tester.view.physicalSize = const Size(1440, 900);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });

        // 1.051 ATs abertas (620 em 2026 e 431 em 2027)
        final ats = _buildFakeATs(
          1051,
          yearBuilder: (i) => i < 620 ? 2026 : 2027,
        );
        final service = _FakeATService(dataset: ats);
        final statusService = _FakeStatusService();
        addTearDown(statusService.dispose);

        await tester.pumpWidget(
          _wrapApp(
            ATView(
              atService: service,
              statusService: statusService,
              initialCanEditTasks: false,
              initialViewMode: 'tabela',
              useFilterCache: false,
              calendarViewBuilder: (context, ats, onATTap) => const SizedBox(
                key: Key('fake_at_calendar_view'),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        // Carga inicial: 50 padrão, offset 0, 22 páginas para 1.051 itens
        expect(service.pagedCalls.length, 1);
        expect(service.pagedCalls.last.limit, 50);
        expect(service.pagedCalls.last.offset, 0);
        _expectEqualATFilters(service.pagedCalls.last, service.countCalls.last);
        expect(tester.widget<DataTable>(find.byType(DataTable)).rows.length, 50);
        expect(find.text('1.051 ATs'), findsOneWidget);
        expect(find.text('• 50 nesta página'), findsOneWidget);
        expect(
          find.descendant(
            of: find.byKey(ATView.paginationBarKey),
            matching: find.text('Página 1 de 22'),
          ),
          findsOneWidget,
        );
        expect(
          _rowsPerPageSemanticsFinder(ATView.paginationBarKey),
          findsAtLeastNWidgets(1),
        );

        // Avança para página 2 (limit 50, offset 50)
        await tester.tap(
          _paginationIconButtonFinder(ATView.paginationBarKey, 'Próxima página'),
        );
        await tester.pumpAndSettle();

        final page2With50Call = service.pagedCalls.last;
        expect(page2With50Call.limit, 50);
        expect(page2With50Call.offset, 50);
        expect(
          find.descendant(
            of: find.byKey(ATView.paginationBarKey),
            matching: find.text('Página 2 de 22'),
          ),
          findsOneWidget,
        );

        // Valida todas as opções (50..1.000 em pt-BR) e seleciona 1.000 (int 1000)
        await _selectRowsPerPage(
          tester,
          ATView.paginationBarKey,
          1000,
          verifyOptions: true,
        );

        final page1With1000Call = service.pagedCalls.last;
        expect(page1With1000Call.limit, 1000);
        expect(page1With1000Call.offset, 0);
        _expectEqualATFilters(page2With50Call, page1With1000Call);
        _expectEqualATFilters(page1With1000Call, service.countCalls.last);
        expect(
          find.descendant(
            of: find.byKey(ATView.paginationBarKey),
            matching: find.textContaining('1.000'),
          ),
          findsWidgets,
        );
        expect(
          tester.widget<DataTable>(find.byType(DataTable)).rows.length,
          1000,
        );
        expect(find.text('AT-0001'), findsOneWidget);
        expect(find.text('AT-1000'), findsOneWidget);
        expect(find.text('AT-1001'), findsNothing);
        expect(find.text('1.051 ATs'), findsOneWidget);
        expect(find.text('• 1000 nesta página'), findsOneWidget);
        expect(
          find.descendant(
            of: find.byKey(ATView.paginationBarKey),
            matching: find.text('Página 1 de 2'),
          ),
          findsOneWidget,
        );

        // Avança para página 2 com 1.000 (limit 1000, offset 1000 => 51 itens)
        await tester.tap(
          _paginationIconButtonFinder(ATView.paginationBarKey, 'Próxima página'),
        );
        await tester.pumpAndSettle();

        final page2With1000Call = service.pagedCalls.last;
        expect(page2With1000Call.limit, 1000);
        expect(page2With1000Call.offset, 1000);
        _expectEqualATFilters(page1With1000Call, page2With1000Call);
        _expectEqualATFilters(page2With1000Call, service.countCalls.last);
        expect(tester.widget<DataTable>(find.byType(DataTable)).rows.length, 51);
        expect(find.text('AT-1001'), findsOneWidget);
        expect(find.text('AT-1051'), findsOneWidget);
        expect(find.text('AT-1000'), findsNothing);
        expect(find.text('1.051 ATs'), findsOneWidget);
        expect(find.text('• 51 nesta página'), findsOneWidget);
        expect(
          find.descendant(
            of: find.byKey(ATView.paginationBarKey),
            matching: find.text('Página 2 de 2'),
          ),
          findsOneWidget,
        );
        expect(
          tester
              .widget<IconButton>(
                _paginationIconButtonFinder(
                  ATView.paginationBarKey,
                  'Próxima página',
                ),
              )
              .onPressed,
          isNull,
        );

        // Retorna para 50: reinicia na página 1 (offset 0) e recalcula 22 páginas
        await _selectRowsPerPage(tester, ATView.paginationBarKey, 50);

        final backTo50Call = service.pagedCalls.last;
        expect(backTo50Call.limit, 50);
        expect(backTo50Call.offset, 0);
        _expectEqualATFilters(page2With1000Call, backTo50Call);
        expect(tester.widget<DataTable>(find.byType(DataTable)).rows.length, 50);
        expect(find.text('AT-0001'), findsOneWidget);
        expect(find.text('AT-0050'), findsOneWidget);
        expect(find.text('AT-0051'), findsNothing);
        expect(find.text('• 50 nesta página'), findsOneWidget);
        expect(
          find.descendant(
            of: find.byKey(ATView.paginationBarKey),
            matching: find.text('Página 1 de 22'),
          ),
          findsOneWidget,
        );

        // Aplica filtro de período (Ano 2026 => 620 ATs)
        await tester.tap(find.text('Filtros'));
        await tester.pumpAndSettle();
        await tester.tap(find.byType(DropdownButtonFormField<int?>).first);
        await tester.pumpAndSettle();
        await tester.tap(find.text('2026').last);
        await tester.pumpAndSettle();

        final filtered50Call = service.pagedCalls.last;
        expect(filtered50Call.limit, 50);
        expect(filtered50Call.offset, 0);
        expect(filtered50Call.dataInicio, DateTime(2026, 1, 1));
        expect(filtered50Call.dataFim, DateTime(2026, 12, 31));
        _expectEqualATFilters(filtered50Call, service.countCalls.last);
        expect(find.text('620 ATs'), findsOneWidget);
        expect(
          find.descendant(
            of: find.byKey(ATView.paginationBarKey),
            matching: find.text('Página 1 de 13'),
          ),
          findsOneWidget,
        );

        // Avança para página 2 filtrada e troca para 300 (reinicia em offset 0, 3 páginas)
        await tester.tap(
          _paginationIconButtonFinder(ATView.paginationBarKey, 'Próxima página'),
        );
        await tester.pumpAndSettle();
        expect(service.pagedCalls.last.offset, 50);

        await _selectRowsPerPage(tester, ATView.paginationBarKey, 300);
        final filtered300Call = service.pagedCalls.last;
        expect(filtered300Call.limit, 300);
        expect(filtered300Call.offset, 0);
        _expectEqualATFilters(filtered50Call, filtered300Call);
        _expectEqualATFilters(filtered300Call, service.countCalls.last);
        expect(
          tester.widget<DataTable>(find.byType(DataTable)).rows.length,
          300,
        );
        expect(
          find.descendant(
            of: find.byKey(ATView.paginationBarKey),
            matching: find.text('Página 1 de 3'),
          ),
          findsOneWidget,
        );

        // Troca para 1.000 no recorte filtrado (620 < 1.000): exibe apenas 620 disponíveis em 1 página
        await _selectRowsPerPage(tester, ATView.paginationBarKey, 1000);
        final filtered1000Call = service.pagedCalls.last;
        expect(filtered1000Call.limit, 1000);
        expect(filtered1000Call.offset, 0);
        _expectEqualATFilters(filtered50Call, filtered1000Call);
        _expectEqualATFilters(filtered1000Call, service.countCalls.last);
        expect(
          tester.widget<DataTable>(find.byType(DataTable)).rows.length,
          620,
        );
        expect(find.text('620 ATs'), findsOneWidget);
        expect(find.text('• 620 nesta página'), findsOneWidget);
        expect(find.byKey(ATView.paginationBarKey), findsOneWidget);
        expect(
          find.descendant(
            of: find.byKey(ATView.paginationBarKey),
            matching: find.text('Página 1 de 1'),
          ),
          findsOneWidget,
        );
      },
    );

    testWidgets(
      'filtro de Programação em memória suporta 1.000 e retorno para 50 sem consulta desnecessária',
      (tester) async {
        tester.view.physicalSize = const Size(1440, 900);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });

        // 1.051 ATs no total, 1.020 programadas
        final ats = _buildFakeATs(1051);
        final programadasIds = ats.take(1020).map((a) => a.id).toSet();
        final service = _FakeATService(
          dataset: ats,
          programadasIds: programadasIds,
        );
        final statusService = _FakeStatusService();
        addTearDown(statusService.dispose);

        await tester.pumpWidget(
          _wrapApp(
            ATView(
              atService: service,
              statusService: statusService,
              initialCanEditTasks: false,
              initialViewMode: 'tabela',
              useFilterCache: false,
              calendarViewBuilder: (context, ats, onATTap) => const SizedBox(
                key: Key('fake_at_calendar_view'),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        // Ativa filtro local 'Programadas' (1.020 itens => 21 páginas de 50)
        await tester.tap(find.text('Programadas'));
        await tester.pumpAndSettle();

        final callsBeforeLocalChanges = service.allCalls.length;
        final contarBeforeLocalChanges = service.contarCalls;

        expect(
          find.descendant(
            of: find.byKey(ATView.paginationBarKey),
            matching: find.text('Página 1 de 21'),
          ),
          findsOneWidget,
        );
        expect(find.text('1.020 ATs'), findsOneWidget);
        expect(find.text('• 50 nesta página'), findsOneWidget);

        // Troca para 1.000 em memória: página 1 com 1.000 itens, sem query extra
        await _selectRowsPerPage(tester, ATView.paginationBarKey, 1000);
        expect(
          find.descendant(
            of: find.byKey(ATView.paginationBarKey),
            matching: find.text('Página 1 de 2'),
          ),
          findsOneWidget,
        );
        expect(find.text('1.020 ATs'), findsOneWidget);
        expect(find.text('• 1000 nesta página'), findsOneWidget);
        expect(service.allCalls.length, callsBeforeLocalChanges);
        expect(service.contarCalls, contarBeforeLocalChanges);

        // Avança para página 2 em memória => 20 itens
        await tester.tap(
          _paginationIconButtonFinder(ATView.paginationBarKey, 'Próxima página'),
        );
        await tester.pumpAndSettle();
        expect(
          find.descendant(
            of: find.byKey(ATView.paginationBarKey),
            matching: find.text('Página 2 de 2'),
          ),
          findsOneWidget,
        );
        expect(find.text('• 20 nesta página'), findsOneWidget);
        expect(service.allCalls.length, callsBeforeLocalChanges);

        // Retorna para 50 em memória => reinicia página 1 de 21
        await _selectRowsPerPage(tester, ATView.paginationBarKey, 50);
        expect(
          find.descendant(
            of: find.byKey(ATView.paginationBarKey),
            matching: find.text('Página 1 de 21'),
          ),
          findsOneWidget,
        );
        expect(find.text('• 50 nesta página'), findsOneWidget);
        expect(service.allCalls.length, callsBeforeLocalChanges);

        // Seleciona 1.000 e volta para 'Todas' => sincroniza backend com limit 1000 e offset 0
        await _selectRowsPerPage(tester, ATView.paginationBarKey, 1000);
        await tester.tap(find.text('Todas').last);
        await tester.pumpAndSettle();
        expect(service.pagedCalls.last.limit, 1000);
        expect(service.pagedCalls.last.offset, 0);
        expect(find.text('1.051 ATs'), findsOneWidget);
        expect(find.text('• 1000 nesta página'), findsOneWidget);
      },
    );

    testWidgets(
      'impede que resposta antiga em voo substitua escolha mais nova (500 vs 1.000) com filtros iguais',
      (tester) async {
        tester.view.physicalSize = const Size(1440, 900);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });

        final baseATs = _buildFakeATs(1051, prefix: 'BASE');
        final ats500 = _buildFakeATs(500, prefix: 'L500');
        final ats1000 = _buildFakeATs(1000, prefix: 'L1000');
        final completer500 = Completer<List<AT>>();
        final completer1000 = Completer<List<AT>>();

        final service = _FakeATService(dataset: baseATs)
          ..onPagedQuery = (call, defaultResult) {
            if (call.limit == 500) return completer500.future;
            if (call.limit == 1000) return completer1000.future;
            return Future.value(defaultResult);
          };
        final statusService = _FakeStatusService();
        addTearDown(statusService.dispose);

        await tester.pumpWidget(
          _wrapApp(
            ATView(
              atService: service,
              statusService: statusService,
              initialCanEditTasks: false,
              initialViewMode: 'tabela',
              useFilterCache: false,
              calendarViewBuilder: (context, ats, onATTap) => const SizedBox(
                key: Key('fake_at_calendar_view'),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        // Dispara troca para 500 (fica pendente em voo)
        await _selectRowsPerPage(
          tester,
          ATView.paginationBarKey,
          500,
          settle: false,
        );
        // Enquanto 500 está em voo, troca para 1.000
        await _selectRowsPerPage(
          tester,
          ATView.paginationBarKey,
          1000,
          settle: false,
        );
        expect(find.text('• 50 nesta página'), findsNothing);
        expect(
          find.descendant(
            of: find.byKey(ATView.paginationBarKey),
            matching: find.textContaining('Página 1 de'),
          ),
          findsNothing,
        );
        expect(
          service.pagedCalls.map((c) => (c.limit, c.offset)).toList(),
          [(50, 0), (500, 0), (1000, 0)],
        );
        _expectEqualATFilters(service.pagedCalls[0], service.pagedCalls[1]);
        _expectEqualATFilters(service.pagedCalls[1], service.pagedCalls[2]);

        // Resposta de 1.000 chega primeiro
        completer1000.complete(ats1000);
        await tester.pumpAndSettle();
        expect(find.text('L1000-0001'), findsOneWidget);
        expect(find.text('• 1000 nesta página'), findsOneWidget);
        expect(
          find.descendant(
            of: find.byKey(ATView.paginationBarKey),
            matching: find.text('Página 1 de 2'),
          ),
          findsOneWidget,
        );

        // Resposta antiga de 500 chega depois e deve ser descartada
        completer500.complete(ats500);
        await tester.pumpAndSettle();
        expect(find.text('L1000-0001'), findsOneWidget);
        expect(find.text('L500-0001'), findsNothing);
        expect(find.text('• 1000 nesta página'), findsOneWidget);
        expect(
          find.descendant(
            of: find.byKey(ATView.paginationBarKey),
            matching: find.text('Página 1 de 2'),
          ),
          findsOneWidget,
        );
      },
    );

    testWidgets(
      'volume menor mostra apenas registros disponíveis com total coerente, exibe em Tabela/Cards e oculta em Calendário/Dashboard',
      (tester) async {
        tester.view.physicalSize = const Size(1440, 900);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });

        final service = _FakeATService(dataset: _buildFakeATs(12));
        final statusService = _FakeStatusService();
        addTearDown(statusService.dispose);

        await tester.pumpWidget(
          _wrapApp(
            ATView(
              atService: service,
              statusService: statusService,
              initialCanEditTasks: false,
              initialViewMode: 'tabela',
              useFilterCache: false,
              calendarViewBuilder: (context, ats, onATTap) => const SizedBox(
                key: Key('fake_at_calendar_view'),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        // Volume menor (12) com 50 -> apenas 12 disponíveis em 1 página
        expect(tester.widget<DataTable>(find.byType(DataTable)).rows.length, 12);
        expect(find.text('12 ATs'), findsOneWidget);
        expect(find.text('• 12 nesta página'), findsOneWidget);
        expect(find.byKey(ATView.paginationBarKey), findsOneWidget);
        expect(
          _rowsPerPageSemanticsFinder(ATView.paginationBarKey),
          findsAtLeastNWidgets(1),
        );

        // Troca para 1.000 -> continua mostrando apenas os 12 disponíveis com total coerente
        await _selectRowsPerPage(tester, ATView.paginationBarKey, 1000);
        expect(service.pagedCalls.last.limit, 1000);
        expect(service.pagedCalls.last.offset, 0);
        expect(tester.widget<DataTable>(find.byType(DataTable)).rows.length, 12);
        expect(find.text('12 ATs'), findsOneWidget);
        expect(find.text('• 12 nesta página'), findsOneWidget);
        expect(
          find.descendant(
            of: find.byKey(ATView.paginationBarKey),
            matching: find.text('Página 1 de 1'),
          ),
          findsOneWidget,
        );
        expect(
          tester
              .widget<IconButton>(
                _paginationIconButtonFinder(
                  ATView.paginationBarKey,
                  'Página anterior',
                ),
              )
              .onPressed,
          isNull,
        );
        expect(
          tester
              .widget<IconButton>(
                _paginationIconButtonFinder(
                  ATView.paginationBarKey,
                  'Próxima página',
                ),
              )
              .onPressed,
          isNull,
        );

        // Cards com 1 página -> exibe seletor
        await tester.tap(find.text('Cards'));
        await tester.pumpAndSettle();
        expect(find.byKey(ATView.paginationBarKey), findsOneWidget);
        expect(
          _rowsPerPageSemanticsFinder(ATView.paginationBarKey),
          findsAtLeastNWidgets(1),
        );

        // Calendário -> não exibe seletor (isolado sem Supabase real)
        await tester.tap(find.text('Calendário'));
        await tester.pumpAndSettle();
        expect(find.byKey(const Key('fake_at_calendar_view')), findsOneWidget);
        expect(find.byKey(ATView.paginationBarKey), findsNothing);

        // Dashboard (painel) -> não exibe seletor
        await tester.tap(find.text('Dashboard'));
        await tester.pumpAndSettle();
        expect(find.byKey(ATView.paginationBarKey), findsNothing);
      },
    );
  });

  group('SIView - Linhas por página', () {
    testWidgets('SIs aguardam a primeira consulta e separam falha, vazio e nova tentativa', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await prepararCapturaR3(tester);
      final filtros = Completer<Map<String, List<String>>>();
      final service = _FakeSIService(dataset: const [])
        ..pendingFilterOptions = filtros.future;
      final statusService = _FakeStatusService();
      addTearDown(statusService.dispose);
      var falhar = true;
      service.onPagedQuery = (_, resultado) async {
        if (falhar) throw StateError('falha fictícia');
        return resultado;
      };
      await tester.pumpWidget(
        _wrapApp(
          SIView(
            siService: service,
            statusService: statusService,
            initialModoVisualizacao: 'cards',
            canEditTasksOverride: false,
            enableFilterCache: false,
          ),
        ),
      );
      expect(find.text('Carregando SIs...'), findsOneWidget);
      expect(find.text('Nenhuma SI encontrada'), findsNothing);
      expect(find.text('Página 1 de 1'), findsNothing);
      expect(service.pagedCalls, isEmpty);

      filtros.complete({'status': ['CRI.', 'ENCE']});
      await tester.pumpAndSettle();
      expect(find.text('Não foi possível carregar as SIs'), findsOneWidget);
      expect(find.text('Nenhuma SI encontrada'), findsNothing);
      expect(find.text('Página 1 de 1'), findsNothing);
      await capturarR3(tester, 'sis-erro-consulta', pasta: 'r10');

      falhar = false;
      await tester.tap(find.text('Tentar novamente'));
      await tester.pumpAndSettle();
      expect(find.text('Não foi possível carregar as SIs'), findsNothing);
      expect(find.text('Nenhuma SI encontrada'), findsOneWidget);
      expect(service.pagedCalls, hasLength(2));
      expect(tester.takeException(), isNull);
    });

    testWidgets('SIs ocultam contagem anterior ao trocar de situação', (tester) async {
      tester.view.physicalSize = const Size(1440, 900);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await prepararCapturaR3(tester);
      final service = _FakeSIService(
        dataset: _buildFakeSIs(54, statusBuilder: (i) => i < 51 ? 'CRI.' : 'ENCE'),
      );
      final statusService = _FakeStatusService();
      addTearDown(statusService.dispose);
      final resposta = Completer<void>();
      service.onPagedQuery = (call, resultado) async {
        if (call.filtroStatus?.contains('ENCE') ?? false) await resposta.future;
        return resultado;
      };
      await tester.pumpWidget(
        _wrapApp(
          SIView(
            siService: service,
            statusService: statusService,
            initialModoVisualizacao: 'tabela',
            canEditTasksOverride: false,
            enableFilterCache: false,
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('51 SIs'), findsOneWidget);
      await tester.tap(find.text('Concluídas'));
      await tester.pump();
      expect(find.text('51 SIs'), findsNothing);
      expect(find.text('• 50 nesta página'), findsNothing);
      expect(find.text('Página 1 de 2'), findsNothing);
      expect(find.text('Carregando SIs...'), findsOneWidget);
      expect(_rowsPerPageTriggerFinder(SIView.paginationBarKey), findsOneWidget);
      await tester.pump(const Duration(milliseconds: 350));
      await capturarR3(tester, 'sis-troca-de-situacao', pasta: 'r10');
      resposta.complete();
      await tester.pumpAndSettle();
      expect(find.text('3 SIs'), findsOneWidget);
      expect(find.text('• 3 nesta página'), findsOneWidget);
      expect(find.text('Página 1 de 1'), findsWidgets);
    });

    testWidgets(
      '1.051 registros: padrão 50, opções pt-BR até 1.000, página 1 (1.000) e página 2 (51), retorno para 50, preservação de filtros e ordenação',
      (tester) async {
        tester.view.physicalSize = const Size(1440, 900);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });

        // 1.051 SIs abertas + 65 SIs concluídas
        final sis = _buildFakeSIs(
          1116,
          statusBuilder: (i) => i < 1051 ? 'CRI.' : 'ENCE',
        );
        final service = _FakeSIService(dataset: sis);
        final statusService = _FakeStatusService();
        addTearDown(statusService.dispose);

        await tester.pumpWidget(
          _wrapApp(
            SIView(
              siService: service,
              statusService: statusService,
              initialModoVisualizacao: 'tabela',
              canEditTasksOverride: false,
              enableFilterCache: false,
              calendarViewBuilder: (context, sis, onSITap) => const SizedBox(
                key: Key('fake_si_calendar_view'),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        // Inicial: Abertas (1.051), limit 50, offset 0 => 22 páginas
        expect(service.pagedCalls.last.limit, 50);
        expect(service.pagedCalls.last.offset, 0);
        expect(service.pagedCalls.last.orderBy, 'data_inicio');
        expect(service.pagedCalls.last.ascending, false);
        _expectEqualSIFilters(
          service.pagedCalls.last,
          service.countCalls.last,
          checkSort: false,
        );
        expect(tester.widget<DataTable>(find.byType(DataTable)).rows.length, 50);
        expect(find.text('1.051 SIs'), findsOneWidget);
        expect(find.text('• 50 nesta página'), findsOneWidget);
        expect(
          find.descendant(
            of: find.byKey(SIView.paginationBarKey),
            matching: find.text('Página 1 de 22'),
          ),
          findsOneWidget,
        );
        expect(
          _rowsPerPageSemanticsFinder(SIView.paginationBarKey),
          findsAtLeastNWidgets(1),
        );

        // Altera ordenação clicando no cabeçalho 'Solicitação'
        await tester.tap(find.text('Solicitação'));
        await tester.pumpAndSettle();
        final sortedCall = service.pagedCalls.last;
        expect(sortedCall.orderBy, 'solicitacao');
        expect(sortedCall.ascending, true);

        // Vai para página 2 (limit 50, offset 50)
        await tester.tap(
          _paginationIconButtonFinder(SIView.paginationBarKey, 'Próxima página'),
        );
        await tester.pumpAndSettle();
        final page2With50Call = service.pagedCalls.last;
        expect(page2With50Call.limit, 50);
        expect(page2With50Call.offset, 50);
        _expectEqualSIFilters(sortedCall, page2With50Call);

        // Valida todas as opções (50..1.000 em pt-BR) e troca para 1.000 (int 1000)
        await _selectRowsPerPage(
          tester,
          SIView.paginationBarKey,
          1000,
          verifyOptions: true,
        );
        final page1With1000Call = service.pagedCalls.last;
        expect(page1With1000Call.limit, 1000);
        expect(page1With1000Call.offset, 0);
        _expectEqualSIFilters(page2With50Call, page1With1000Call);
        _expectEqualSIFilters(
          page1With1000Call,
          service.countCalls.last,
          checkSort: false,
        );
        expect(
          find.descendant(
            of: find.byKey(SIView.paginationBarKey),
            matching: find.textContaining('1.000'),
          ),
          findsWidgets,
        );
        expect(
          tester.widget<DataTable>(find.byType(DataTable)).rows.length,
          1000,
        );
        expect(find.text('SI-0001'), findsOneWidget);
        expect(find.text('SI-1000'), findsOneWidget);
        expect(find.text('SI-1001'), findsNothing);
        expect(find.text('1.051 SIs'), findsOneWidget);
        expect(find.text('• 1000 nesta página'), findsOneWidget);
        expect(
          find.descendant(
            of: find.byKey(SIView.paginationBarKey),
            matching: find.text('Página 1 de 2'),
          ),
          findsOneWidget,
        );

        // Avança para página 2 com 1.000 (limit 1000, offset 1000 => 51 itens)
        await tester.tap(
          _paginationIconButtonFinder(SIView.paginationBarKey, 'Próxima página'),
        );
        await tester.pumpAndSettle();
        final page2With1000Call = service.pagedCalls.last;
        expect(page2With1000Call.limit, 1000);
        expect(page2With1000Call.offset, 1000);
        _expectEqualSIFilters(page1With1000Call, page2With1000Call);
        _expectEqualSIFilters(
          page2With1000Call,
          service.countCalls.last,
          checkSort: false,
        );
        expect(tester.widget<DataTable>(find.byType(DataTable)).rows.length, 51);
        expect(find.text('SI-1001'), findsOneWidget);
        expect(find.text('SI-1051'), findsOneWidget);
        expect(find.text('SI-1000'), findsNothing);
        expect(find.text('1.051 SIs'), findsOneWidget);
        expect(find.text('• 51 nesta página'), findsOneWidget);
        expect(
          find.descendant(
            of: find.byKey(SIView.paginationBarKey),
            matching: find.text('Página 2 de 2'),
          ),
          findsOneWidget,
        );
        expect(
          tester
              .widget<IconButton>(
                _paginationIconButtonFinder(
                  SIView.paginationBarKey,
                  'Próxima página',
                ),
              )
              .onPressed,
          isNull,
        );

        // Retorna para 50 preservando ordenação e filtros (página 1 de 22)
        await _selectRowsPerPage(tester, SIView.paginationBarKey, 50);
        final backTo50Call = service.pagedCalls.last;
        expect(backTo50Call.limit, 50);
        expect(backTo50Call.offset, 0);
        _expectEqualSIFilters(page2With1000Call, backTo50Call);
        expect(tester.widget<DataTable>(find.byType(DataTable)).rows.length, 50);
        expect(find.text('SI-0001'), findsOneWidget);
        expect(find.text('SI-0050'), findsOneWidget);
        expect(find.text('SI-0051'), findsNothing);
        expect(
          find.descendant(
            of: find.byKey(SIView.paginationBarKey),
            matching: find.text('Página 1 de 22'),
          ),
          findsOneWidget,
        );

        // Exercita opção intermediária 400 (1.051 => 3 páginas)
        await _selectRowsPerPage(tester, SIView.paginationBarKey, 400);
        expect(service.pagedCalls.last.limit, 400);
        expect(service.pagedCalls.last.offset, 0);
        expect(
          find.descendant(
            of: find.byKey(SIView.paginationBarKey),
            matching: find.text('Página 1 de 3'),
          ),
          findsOneWidget,
        );

        // Troca filtro para 'Concluídas' (65 itens) => 1 página com limit 400
        await tester.tap(
          find.descendant(
            of: find.byKey(SIView.situationFilterSegmentedKey),
            matching: find.text('Concluídas'),
          ),
        );
        await tester.pumpAndSettle();
        final closed400Call = service.pagedCalls.last;
        expect(closed400Call.limit, 400);
        expect(closed400Call.offset, 0);
        expect(closed400Call.filtroStatus, contains('ENCE'));
        expect(closed400Call.orderBy, 'solicitacao');
        expect(closed400Call.ascending, true);
        expect(tester.widget<DataTable>(find.byType(DataTable)).rows.length, 65);
        expect(find.text('65 SIs'), findsOneWidget);
        expect(find.text('• 65 nesta página'), findsOneWidget);
        expect(
          find.descendant(
            of: find.byKey(SIView.paginationBarKey),
            matching: find.text('Página 1 de 1'),
          ),
          findsOneWidget,
        );

        // Troca para 1.000 preservando filtro 'Concluídas' e ordenação 'solicitacao'
        await _selectRowsPerPage(tester, SIView.paginationBarKey, 1000);
        final closed1000Call = service.pagedCalls.last;
        expect(closed1000Call.limit, 1000);
        expect(closed1000Call.offset, 0);
        _expectEqualSIFilters(closed400Call, closed1000Call);
        _expectEqualSIFilters(
          closed1000Call,
          service.countCalls.last,
          checkSort: false,
        );
        expect(tester.widget<DataTable>(find.byType(DataTable)).rows.length, 65);
        expect(find.text('65 SIs'), findsOneWidget);
        expect(find.text('• 65 nesta página'), findsOneWidget);
        expect(find.byKey(SIView.paginationBarKey), findsOneWidget);
      },
    );

    testWidgets(
      'impede que resposta antiga em voo substitua escolha mais nova (500 vs 1.000) com filtros iguais',
      (tester) async {
        tester.view.physicalSize = const Size(1440, 900);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });

        final baseSIs = _buildFakeSIs(1051, prefix: 'BASE');
        final sis500 = _buildFakeSIs(500, prefix: 'L500');
        final sis1000 = _buildFakeSIs(1000, prefix: 'L1000');
        final completer500 = Completer<List<SI>>();
        final completer1000 = Completer<List<SI>>();

        final service = _FakeSIService(dataset: baseSIs)
          ..onPagedQuery = (call, defaultResult) {
            if (call.limit == 500) return completer500.future;
            if (call.limit == 1000) return completer1000.future;
            return Future.value(defaultResult);
          };
        final statusService = _FakeStatusService();
        addTearDown(statusService.dispose);

        await tester.pumpWidget(
          _wrapApp(
            SIView(
              siService: service,
              statusService: statusService,
              initialModoVisualizacao: 'tabela',
              canEditTasksOverride: false,
              enableFilterCache: false,
              calendarViewBuilder: (context, sis, onSITap) => const SizedBox(
                key: Key('fake_si_calendar_view'),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        // Dispara troca para 500 (em voo)
        await _selectRowsPerPage(
          tester,
          SIView.paginationBarKey,
          500,
          settle: false,
        );
        // Enquanto 500 está em voo, dispara troca para 1.000
        await _selectRowsPerPage(
          tester,
          SIView.paginationBarKey,
          1000,
          settle: false,
        );
        expect(
          service.pagedCalls.map((c) => (c.limit, c.offset)).toList(),
          [(50, 0), (500, 0), (1000, 0)],
        );
        _expectEqualSIFilters(service.pagedCalls[1], service.pagedCalls[2]);

        // Completa 1.000 primeiro
        completer1000.complete(sis1000);
        await tester.pumpAndSettle();
        expect(find.text('L1000-0001'), findsOneWidget);
        expect(find.text('• 1000 nesta página'), findsOneWidget);
        expect(
          find.descendant(
            of: find.byKey(SIView.paginationBarKey),
            matching: find.text('Página 1 de 2'),
          ),
          findsOneWidget,
        );

        // Completa 500 depois — resposta antiga deve ser descartada
        completer500.complete(sis500);
        await tester.pumpAndSettle();
        expect(find.text('L1000-0001'), findsOneWidget);
        expect(find.text('L500-0001'), findsNothing);
        expect(find.text('• 1000 nesta página'), findsOneWidget);
        expect(
          find.descendant(
            of: find.byKey(SIView.paginationBarKey),
            matching: find.text('Página 1 de 2'),
          ),
          findsOneWidget,
        );
      },
    );

    testWidgets(
      'volume menor mostra apenas registros disponíveis com total coerente, exibe em Tabela/Cards e oculta em Calendário/Dashboard',
      (tester) async {
        tester.view.physicalSize = const Size(1440, 900);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });

        final service = _FakeSIService(dataset: _buildFakeSIs(10));
        final statusService = _FakeStatusService();
        addTearDown(statusService.dispose);

        await tester.pumpWidget(
          _wrapApp(
            SIView(
              siService: service,
              statusService: statusService,
              initialModoVisualizacao: 'tabela',
              canEditTasksOverride: false,
              enableFilterCache: false,
              calendarViewBuilder: (context, sis, onSITap) => const SizedBox(
                key: Key('fake_si_calendar_view'),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(tester.widget<DataTable>(find.byType(DataTable)).rows.length, 10);
        expect(find.text('10 SIs'), findsOneWidget);
        expect(find.text('• 10 nesta página'), findsOneWidget);
        expect(find.byKey(SIView.paginationBarKey), findsOneWidget);
        expect(
          _rowsPerPageSemanticsFinder(SIView.paginationBarKey),
          findsAtLeastNWidgets(1),
        );

        // Troca para 1.000 -> mostra apenas os 10 disponíveis com total coerente
        await _selectRowsPerPage(tester, SIView.paginationBarKey, 1000);
        expect(service.pagedCalls.last.limit, 1000);
        expect(service.pagedCalls.last.offset, 0);
        expect(tester.widget<DataTable>(find.byType(DataTable)).rows.length, 10);
        expect(find.text('10 SIs'), findsOneWidget);
        expect(find.text('• 10 nesta página'), findsOneWidget);
        expect(
          find.descendant(
            of: find.byKey(SIView.paginationBarKey),
            matching: find.text('Página 1 de 1'),
          ),
          findsOneWidget,
        );
        expect(
          tester
              .widget<IconButton>(
                _paginationIconButtonFinder(
                  SIView.paginationBarKey,
                  'Página anterior',
                ),
              )
              .onPressed,
          isNull,
        );
        expect(
          tester
              .widget<IconButton>(
                _paginationIconButtonFinder(
                  SIView.paginationBarKey,
                  'Próxima página',
                ),
              )
              .onPressed,
          isNull,
        );

        await tester.tap(find.text('Cards'));
        await tester.pumpAndSettle();
        expect(find.byKey(SIView.paginationBarKey), findsOneWidget);

        await tester.tap(find.text('Calendário'));
        await tester.pumpAndSettle();
        expect(find.byKey(const Key('fake_si_calendar_view')), findsOneWidget);
        expect(find.byKey(SIView.paginationBarKey), findsNothing);

        await tester.tap(find.text('Dashboard'));
        await tester.pumpAndSettle();
        expect(find.byKey(SIView.paginationBarKey), findsNothing);
      },
    );
  });

  group('Acessibilidade, teclado e responsividade 320x640 / 200%', () {
    testWidgets(
      'ATView renderiza paginação com seletor até 1.000 sem overflow em 320x640/200%',
      (tester) async {
        tester.view.physicalSize = const Size(320, 640);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });

        final service = _FakeATService(dataset: _buildFakeATs(1051));
        final statusService = _FakeStatusService();
        addTearDown(statusService.dispose);

        await tester.pumpWidget(
          _wrapApp(
            ATView(
              atService: service,
              statusService: statusService,
              initialCanEditTasks: false,
              initialViewMode: 'cards',
              useFilterCache: false,
            ),
            textScale: 2.0,
          ),
        );
        await tester.pumpAndSettle();

        expect(tester.takeException(), isNull);
        expect(find.byKey(ATView.paginationBarKey), findsOneWidget);
        expect(
          _rowsPerPageSemanticsFinder(ATView.paginationBarKey),
          findsAtLeastNWidgets(1),
        );

        await _selectRowsPerPage(tester, ATView.paginationBarKey, 1000);
        expect(tester.takeException(), isNull);
        expect(service.pagedCalls.last.limit, 1000);
        expect(service.pagedCalls.last.offset, 0);
        expect(
          find.descendant(
            of: find.byKey(ATView.paginationBarKey),
            matching: find.text('Página 1 de 2'),
          ),
          findsOneWidget,
        );

        await _selectRowsPerPage(tester, ATView.paginationBarKey, 50);
        expect(tester.takeException(), isNull);
        expect(service.pagedCalls.last.limit, 50);
        expect(service.pagedCalls.last.offset, 0);
      },
    );

    testWidgets(
      'SIView renderiza paginação com seletor até 1.000 sem overflow em 320x640/200%',
      (tester) async {
        tester.view.physicalSize = const Size(320, 640);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });

        final service = _FakeSIService(dataset: _buildFakeSIs(1051));
        final statusService = _FakeStatusService();
        addTearDown(statusService.dispose);

        await tester.pumpWidget(
          _wrapApp(
            SIView(
              siService: service,
              statusService: statusService,
              initialModoVisualizacao: 'cards',
              canEditTasksOverride: false,
              enableFilterCache: false,
            ),
            textScale: 2.0,
          ),
        );
        await tester.pumpAndSettle();

        expect(tester.takeException(), isNull);
        expect(find.byKey(SIView.paginationBarKey), findsOneWidget);
        expect(
          _rowsPerPageSemanticsFinder(SIView.paginationBarKey),
          findsAtLeastNWidgets(1),
        );

        await _selectRowsPerPage(tester, SIView.paginationBarKey, 1000);
        expect(tester.takeException(), isNull);
        expect(service.pagedCalls.last.limit, 1000);
        expect(service.pagedCalls.last.offset, 0);
        expect(
          find.descendant(
            of: find.byKey(SIView.paginationBarKey),
            matching: find.text('Página 1 de 2'),
          ),
          findsOneWidget,
        );

        await _selectRowsPerPage(tester, SIView.paginationBarKey, 50);
        expect(tester.takeException(), isNull);
        expect(service.pagedCalls.last.limit, 50);
        expect(service.pagedCalls.last.offset, 0);
      },
    );

    testWidgets(
      'ATView permite operar seletor Linhas por página (1.000) e navegação de página por teclado',
      (tester) async {
        tester.view.physicalSize = const Size(1440, 900);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });

        final service = _FakeATService(dataset: _buildFakeATs(1051));
        final statusService = _FakeStatusService();
        addTearDown(statusService.dispose);

        await tester.pumpWidget(
          _wrapApp(
            ATView(
              atService: service,
              statusService: statusService,
              initialCanEditTasks: false,
              initialViewMode: 'cards',
              useFilterCache: false,
            ),
          ),
        );
        await tester.pumpAndSettle();

        await _selectRowsPerPageByKeyboard(
          tester,
          ATView.paginationBarKey,
          1000,
        );
        expect(service.pagedCalls.last.limit, 1000);
        expect(service.pagedCalls.last.offset, 0);
        expect(find.text('• 1000 nesta página'), findsOneWidget);

        final nextNode = _findFocusableNodeIn(
          _paginationIconButtonFinder(ATView.paginationBarKey, 'Próxima página'),
        );
        expect(nextNode, isNotNull);
        nextNode!.requestFocus();
        await tester.pump();
        expect(nextNode.hasFocus, isTrue);

        await tester.sendKeyEvent(LogicalKeyboardKey.enter);
        await tester.pumpAndSettle();
        expect(service.pagedCalls.last.limit, 1000);
        expect(service.pagedCalls.last.offset, 1000);
        expect(find.text('• 51 nesta página'), findsOneWidget);
      },
    );

    testWidgets(
      'SIView permite operar seletor Linhas por página (1.000) e navegação de página por teclado',
      (tester) async {
        tester.view.physicalSize = const Size(1440, 900);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });

        final service = _FakeSIService(dataset: _buildFakeSIs(1051));
        final statusService = _FakeStatusService();
        addTearDown(statusService.dispose);

        await tester.pumpWidget(
          _wrapApp(
            SIView(
              siService: service,
              statusService: statusService,
              initialModoVisualizacao: 'cards',
              canEditTasksOverride: false,
              enableFilterCache: false,
            ),
          ),
        );
        await tester.pumpAndSettle();

        await _selectRowsPerPageByKeyboard(
          tester,
          SIView.paginationBarKey,
          1000,
        );
        expect(service.pagedCalls.last.limit, 1000);
        expect(service.pagedCalls.last.offset, 0);
        expect(find.text('• 1000 nesta página'), findsOneWidget);

        final nextNode = _findFocusableNodeIn(
          _paginationIconButtonFinder(SIView.paginationBarKey, 'Próxima página'),
        );
        expect(nextNode, isNotNull);
        nextNode!.requestFocus();
        await tester.pump();
        expect(nextNode.hasFocus, isTrue);

        await tester.sendKeyEvent(LogicalKeyboardKey.enter);
        await tester.pumpAndSettle();
        expect(service.pagedCalls.last.limit, 1000);
        expect(service.pagedCalls.last.offset, 1000);
        expect(find.text('• 51 nesta página'), findsOneWidget);
      },
    );
  });
}
