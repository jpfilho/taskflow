import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:task2026/services/screen_filter_cache_service.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  test('ScreenFilterCacheService salva, restaura e limpa filtros por tela', () async {
    final service = ScreenFilterCacheService.instance;
    final dataFim = DateTime(2026, 12, 31);

    await service.saveFilters('notas_sap', {
      'filtroTipoNota': null,
      'filtroProgramacao': 'programadas',
      'filtroLocais': ['SE_A', 'SE_B'],
      'filtroComAnexos': true,
      'filtroAnoFim': 2026,
      'dataFim': dataFim.toIso8601String(),
    });

    final loaded = await service.loadFilters('notas_sap');
    expect(loaded, isNotNull);
    expect(loaded!.containsKey('filtroTipoNota'), isTrue);
    expect(
      ScreenFilterCacheService.readNullableString(loaded, 'filtroTipoNota'),
      isNull,
    );
    expect(
      ScreenFilterCacheService.readNullableString(loaded, 'filtroProgramacao'),
      'programadas',
    );
    expect(
      ScreenFilterCacheService.readStringSet(loaded, 'filtroLocais'),
      {'SE_A', 'SE_B'},
    );
    expect(
      ScreenFilterCacheService.readBool(loaded, 'filtroComAnexos'),
      isTrue,
    );
    expect(
      ScreenFilterCacheService.readNullableInt(loaded, 'filtroAnoFim'),
      2026,
    );
    expect(
      ScreenFilterCacheService.readNullableDateTime(loaded, 'dataFim'),
      dataFim,
    );

    await service.clearFilters('notas_sap');
    expect(await service.loadFilters('notas_sap'), isNull);
  });
}

