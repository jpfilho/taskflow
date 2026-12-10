import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// ADD-01 — Divisão redimensionável entre a Tabela e o Gantt de Atividades.
///
/// Regras puras (testáveis) + persistência da preferência individual.
/// Reaproveita o padrão de interação de `ResizablePanel` (cursor de
/// redimensionar coluna, limites mínimos e clamp), que não pode ser usado
/// diretamente aqui porque a Tabela e o Gantt vivem na MESMA linha do
/// ListView (é isso que garante a sincronização vertical).
class ActivitySplitLayout {
  ActivitySplitLayout._();

  /// Largura mínima da tabela ao arrastar (Ações, Status e parte de Local).
  static const double minTable = 320;

  /// Largura mínima absoluta do Gantt ao arrastar.
  static const double minGantt = 240;

  /// Largura de Gantt considerada confortável. Se a configuração original
  /// (tabela com todas as colunas) deixa pelo menos isso para o Gantt, ela é
  /// mantida como padrão — caso dos monitores Full HD.
  static const double comfortGantt = 560;

  static const String prefsKey = 'atividades_split_table_width_v1';

  /// Largura padrão da tabela para a largura disponível.
  static double defaultTableWidth({
    required double available,
    required double fullTable,
  }) {
    if (available - fullTable >= comfortGantt) return fullTable;
    return available - comfortGantt;
  }

  /// Maior largura permitida para a tabela.
  static double maxTableWidth({
    required double available,
    required double fullTable,
  }) {
    final byGantt = available - minGantt;
    final max = fullTable < byGantt ? fullTable : byGantt;
    return max < minTable ? minTable : max;
  }

  /// Largura efetiva da tabela (preferência do usuário ou padrão),
  /// sempre respeitando os limites da tela atual.
  static double resolve({
    required double available,
    required double fullTable,
    double? preferred,
  }) {
    final wanted =
        preferred ?? defaultTableWidth(available: available, fullTable: fullTable);
    final max = maxTableWidth(available: available, fullTable: fullTable);
    if (wanted < minTable) return minTable;
    if (wanted > max) return max;
    return wanted;
  }

  static Future<double?> loadPreferred() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      return prefs.getDouble(prefsKey);
    } catch (e) {
      debugPrint('ActivitySplitLayout: falha ao ler preferência: $e');
      return null;
    }
  }

  /// `null` remove a preferência (volta ao padrão).
  static Future<void> savePreferred(double? width) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      if (width == null) {
        await prefs.remove(prefsKey);
      } else {
        await prefs.setDouble(prefsKey, width.roundToDouble());
      }
    } catch (e) {
      // Preferência visual: falha ao salvar não impede o uso da tela.
      debugPrint('ActivitySplitLayout: falha ao salvar preferência: $e');
    }
  }
}
