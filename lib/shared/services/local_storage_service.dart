import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

final localStorageServiceProvider = Provider<LocalStorageService>(
  (_) => throw UnimplementedError(),
);

class LocalStorageService {
  static const String _onboardingKey = 'has_seen_onboarding';

  final SharedPreferences _prefs;

  LocalStorageService(this._prefs);

  bool get hasCompletedOnboarding =>
      _prefs.getBool(_onboardingKey) ?? false;

  Future<void> setOnboardingComplete() async {
    await _prefs.setBool(_onboardingKey, true);
  }

  bool? getBool(String key) => _prefs.getBool(key);

  Future<void> setBool(String key, bool value) async {
    await _prefs.setBool(key, value);
  }

  Future<void> resetOnboarding() async {
    await _prefs.remove(_onboardingKey);
  }
}
