@TestOn('browser')
library;

// ignore: deprecated_member_use, avoid_web_libraries_in_flutter
import 'dart:html' as html;

import 'package:flutter_test/flutter_test.dart';
import 'package:task2026/utils/file_export_helper.dart';

void main() {
  test('Chrome recebe o blob CSV com uma linha e o nome sugerido', () async {
    final links = <html.AnchorElement>[];
    final listener = html.document.onClick.listen((event) {
      final target = event.target;
      if (target is html.AnchorElement &&
          target.download == 'programacao_teste.csv') {
        links.add(target);
        event.preventDefault();
      }
    });
    addTearDown(listener.cancel);
    const content = 'Tarefa;Status\nInspeção fictícia;PREP\n';
    final resultado = await FileExportHelper.exportString(
      content: content,
      filename: 'programacao_teste.csv',
      mimeType: 'text/csv;charset=utf-8',
    );

    expect(resultado.success, isTrue);
    expect(resultado.browserDownloadRequested, isTrue);
    expect(resultado.pathOrLocation, isEmpty);
    expect(resultado.localFilePath, isNull);
    expect(links, hasLength(1));
    expect(links.single.href, startsWith('blob:'));
    expect(await html.HttpRequest.getString(links.single.href!), content);
  });
}
