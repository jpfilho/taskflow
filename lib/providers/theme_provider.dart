import 'dart:async';

import 'package:flutter/material.dart';
import '../design_system/foundations/tf_density.dart';
import '../services/theme_service.dart';

class ThemeProvider extends ChangeNotifier {
  AppTheme _currentTheme = AppTheme.light;
  TFDensityMode _currentDensity = TFDensityMode.comfortable;
  bool _isLoading = true;
  bool _isSavingTheme = false;
  String? _themeError;
  int _themeSaveSeq = 0;
  Future<void> _themeSaveChain = Future<void>.value();
  bool _isSavingDensity = false;
  String? _densityError;
  int _densitySaveSeq = 0;
  Future<void> _densitySaveChain = Future<void>.value();

  AppTheme get currentTheme => _currentTheme;
  TFDensityMode get currentDensity => _currentDensity;
  bool get isLoading => _isLoading;
  bool get isSavingTheme => _isSavingTheme;
  String? get themeError => _themeError;
  bool get isSavingDensity => _isSavingDensity;
  String? get densityError => _densityError;
  ThemeData get themeData => ThemeService.getThemeData(_currentTheme, densityMode: _currentDensity);

  ThemeProvider() {
    _loadTheme();
  }

  void clearThemeError() {
    if (_themeError != null) {
      _themeError = null;
      notifyListeners();
    }
  }

  void clearDensityError() {
    if (_densityError != null) {
      _densityError = null;
      notifyListeners();
    }
  }

  Future<void> _loadTheme() async {
    _isLoading = true;
    notifyListeners();

    final loadedTheme = await ThemeService.loadTheme();
    final loadedDensity = await ThemeService.loadDensity();
    // Evita que uma carga inicial tardia sobrescreva escolha mais recente do usuário.
    if (_themeSaveSeq == 0) {
      _currentTheme = loadedTheme;
    }
    if (_densitySaveSeq == 0) {
      _currentDensity = loadedDensity;
    }
    _isLoading = false;
    notifyListeners();
  }

  Future<bool> setTheme(AppTheme theme) {
    if (_currentTheme == theme && !_isSavingTheme && _themeError == null) {
      return Future<bool>.value(true);
    }

    final mySeq = ++_themeSaveSeq;
    _themeError = null;
    _isSavingTheme = true;
    notifyListeners();

    final resultCompleter = Completer<bool>();
    _themeSaveChain = _themeSaveChain.then((_) async {
      if (mySeq != _themeSaveSeq) {
        resultCompleter.complete(false);
        return;
      }

      final ok = await ThemeService.saveTheme(theme);

      if (mySeq != _themeSaveSeq) {
        resultCompleter.complete(false);
        return;
      }

      if (ok) {
        _currentTheme = theme;
        _themeError = null;
      } else {
        _themeError = 'Não foi possível salvar o tema. Tente novamente.';
      }
      _isSavingTheme = false;
      notifyListeners();
      resultCompleter.complete(ok);
    });

    return resultCompleter.future;
  }

  Future<bool> setDensity(TFDensityMode density) {
    if (_currentDensity == density && !_isSavingDensity && _densityError == null) {
      return Future<bool>.value(true);
    }

    final mySeq = ++_densitySaveSeq;
    _densityError = null;
    _isSavingDensity = true;
    notifyListeners();

    final resultCompleter = Completer<bool>();
    _densitySaveChain = _densitySaveChain.then((_) async {
      if (mySeq != _densitySaveSeq) {
        resultCompleter.complete(false);
        return;
      }

      final ok = await ThemeService.saveDensity(density);

      if (mySeq != _densitySaveSeq) {
        resultCompleter.complete(false);
        return;
      }

      if (ok) {
        _currentDensity = density;
        _densityError = null;
      } else {
        _densityError = 'Não foi possível salvar a densidade. Tente novamente.';
      }
      _isSavingDensity = false;
      notifyListeners();
      resultCompleter.complete(ok);
    });

    return resultCompleter.future;
  }

  String getThemeName(AppTheme theme) {
    switch (theme) {
      case AppTheme.light:
        return 'Claro';
      case AppTheme.dark:
        return 'Escuro';
      case AppTheme.axia:
        return 'Axia';
    }
  }

  String getDensityName(TFDensityMode density) {
    switch (density) {
      case TFDensityMode.comfortable:
        return 'Confortável';
      case TFDensityMode.compact:
        return 'Compacta';
      case TFDensityMode.dense:
        return 'Densa';
    }
  }

  String getDensityDescription(TFDensityMode density) {
    switch (density) {
      case TFDensityMode.comfortable:
        return 'Mais espaçamento. Padrão do sistema.';
      case TFDensityMode.compact:
        return 'Ideal para notebooks (14" a 15.6").';
      case TFDensityMode.dense:
        return 'Máxima informação em telas desktop.';
    }
  }
}
