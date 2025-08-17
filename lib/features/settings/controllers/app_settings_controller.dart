import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../services/settings_repository.dart';

/// The 3 theme options users can pick in Settings.
enum ThemeChoice { system, light, dark }

extension ThemeChoiceX on ThemeChoice {
  String get label {
    switch (this) {
      case ThemeChoice.system:
        return 'System (Auto)';
      case ThemeChoice.light:
        return 'Light';
      case ThemeChoice.dark:
        return 'Dark';
    }
  }

  ThemeMode get asThemeMode {
    switch (this) {
      case ThemeChoice.system:
        return ThemeMode.system;
      case ThemeChoice.light:
        return ThemeMode.light;
      case ThemeChoice.dark:
        return ThemeMode.dark;
    }
  }

  static ThemeChoice fromThemeMode(ThemeMode mode) {
    switch (mode) {
      case ThemeMode.system:
        return ThemeChoice.system;
      case ThemeMode.light:
        return ThemeChoice.light;
      case ThemeMode.dark:
        return ThemeChoice.dark;
    }
  }
}

/// App-level settings state
class AppSettingsState {
  final ThemeChoice theme;
  final int ragTopK; // how many chunks/rows to retrieve for chat

  const AppSettingsState({
    required this.theme,
    required this.ragTopK,
  });

  AppSettingsState copyWith({
    ThemeChoice? theme,
    int? ragTopK,
  }) =>
      AppSettingsState(
        theme: theme ?? this.theme,
        ragTopK: ragTopK ?? this.ragTopK,
      );
}

/// Repository provider (so controller can load/save)
final settingsRepositoryProvider =
    Provider<SettingsRepository>((ref) => SettingsRepository());

/// The main settings controller
class AppSettingsController extends StateNotifier<AppSettingsState> {
  final SettingsRepository _repo;

  AppSettingsController(this._repo)
      : super(const AppSettingsState(
          theme: ThemeChoice.system,
          ragTopK: 5,
        )) {
    _load();
  }

  Future<void> _load() async {
    // Load theme
    final savedTheme = await _repo.readThemeChoice();
    if (savedTheme != null) {
      state = state.copyWith(theme: savedTheme);
    }

    // Load Top-K (default 5 if missing or invalid)
    final savedTopK = await _repo.readTopK();
    final safeK = (savedTopK != null && savedTopK >= 1) ? savedTopK : 5;
    state = state.copyWith(ragTopK: safeK);
  }

  Future<void> setTheme(ThemeChoice choice) async {
    state = state.copyWith(theme: choice);
    await _repo.writeThemeChoice(choice);
  }

  Future<void> setTopK(int k) async {
    final safeK = k < 1 ? 1 : k;
    state = state.copyWith(ragTopK: safeK);
    await _repo.writeTopK(safeK);
  }
}

/// Expose controller via Riverpod
final appSettingsProvider =
    StateNotifierProvider<AppSettingsController, AppSettingsState>((ref) {
  final repo = ref.watch(settingsRepositoryProvider);
  return AppSettingsController(repo);
});

/// A derived provider returning current ThemeMode for MaterialApp
final appThemeModeProvider = Provider<ThemeMode>((ref) {
  final settings = ref.watch(appSettingsProvider);
  return settings.theme.asThemeMode;
});
