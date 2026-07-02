import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Theme settings model
class ThemeSettings {
  final ThemeMode themeMode;
  final Color accentColor;

  const ThemeSettings({
    this.themeMode = ThemeMode.system,
    this.accentColor = const Color(0xFF1D9E75), // M-Pesa green default
  });

  ThemeSettings copyWith({
    ThemeMode? themeMode,
    Color? accentColor,
  }) {
    return ThemeSettings(
      themeMode: themeMode ?? this.themeMode,
      accentColor: accentColor ?? this.accentColor,
    );
  }
}

/// Theme settings notifier with SharedPreferences persistence
class ThemeSettingsNotifier extends StateNotifier<ThemeSettings> {
  static const String _themeModeKey = 'theme_mode';
  static const String _accentColorKey = 'accent_color';

  final SharedPreferences _prefs;

  ThemeSettingsNotifier(this._prefs) : super(ThemeSettings()) {
    _loadSettings();
  }

  void _loadSettings() {
    final themeModeIndex = _prefs.getInt(_themeModeKey);
    final accentColorValue = _prefs.getInt(_accentColorKey);

    state = ThemeSettings(
      themeMode: themeModeIndex != null
          ? ThemeMode.values[themeModeIndex]
          : ThemeMode.system,
      accentColor: accentColorValue != null
          ? Color(accentColorValue)
          : const Color(0xFF1D9E75),
    );
  }

  Future<void> setThemeMode(ThemeMode mode) async {
    await _prefs.setInt(_themeModeKey, mode.index);
    state = state.copyWith(themeMode: mode);
  }

  Future<void> setAccentColor(Color color) async {
    await _prefs.setInt(_accentColorKey, color.value);
    state = state.copyWith(accentColor: color);
  }
}

/// Provider for SharedPreferences instance
final sharedPreferencesProvider = Provider<SharedPreferences>((ref) {
  throw UnimplementedError('SharedPreferences must be overridden in main()');
});

/// Provider for theme settings
final themeSettingsProvider =
    StateNotifierProvider<ThemeSettingsNotifier, ThemeSettings>((ref) {
  final prefs = ref.watch(sharedPreferencesProvider);
  return ThemeSettingsNotifier(prefs);
});
