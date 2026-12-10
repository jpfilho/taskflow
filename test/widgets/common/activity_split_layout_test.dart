import 'package:flutter_test/flutter_test.dart';
import 'package:task2026/widgets/common/activity_split_layout.dart';

void main() {
  // Largura total das colunas padrão da tabela de Atividades (desktop).
  const full = 1224.0;

  group('ActivitySplitLayout.defaultTableWidth', () {
    test('1920 px (Full HD): preserva a configuração original', () {
      // 1920 - 60 (sidebar) - 1 (divisor)
      expect(ActivitySplitLayout.defaultTableWidth(available: 1859, fullTable: full), full);
    });

    test('1366 px: reserva espaço confortável para o Gantt', () {
      final w = ActivitySplitLayout.defaultTableWidth(available: 1305, fullTable: full);
      expect(1305 - w, ActivitySplitLayout.comfortGantt);
    });
  });

  group('ActivitySplitLayout.resolve', () {
    test('usa a preferência do usuário quando cabe na tela', () {
      expect(ActivitySplitLayout.resolve(available: 1859, fullTable: full, preferred: 900), 900);
    });

    test('nunca deixa a tabela menor que o mínimo', () {
      expect(ActivitySplitLayout.resolve(available: 1859, fullTable: full, preferred: 100),
          ActivitySplitLayout.minTable);
    });

    test('nunca deixa o Gantt menor que o mínimo', () {
      final w = ActivitySplitLayout.resolve(available: 1305, fullTable: full, preferred: 1200);
      expect(1305 - w, ActivitySplitLayout.minGantt);
    });

    test('nunca deixa a tabela maior que o conjunto de colunas', () {
      expect(ActivitySplitLayout.resolve(available: 3000, fullTable: full, preferred: 2500), full);
    });

    test('preferência salva em monitor grande é ajustada em monitor menor', () {
      final w = ActivitySplitLayout.resolve(available: 1305, fullTable: full, preferred: full);
      expect(w, 1305 - ActivitySplitLayout.minGantt);
    });
  });
}
