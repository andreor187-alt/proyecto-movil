import 'package:flutter/material.dart';
import '../services/local_prefs_service.dart';

/// Controla el tema visual (Claro / Oscuro) y el estado persistente del Onboarding.
class ThemeProvider extends ChangeNotifier {
  ThemeMode _themeMode = ThemeMode.light;
  bool _hasSeenOnboarding = false;

  ThemeProvider() {
    _loadOnboardingState();
  }

  ThemeMode get themeMode => _themeMode;
  bool get isDarkMode => _themeMode == ThemeMode.dark;
  bool get hasSeenOnboarding => _hasSeenOnboarding;

  Future<void> _loadOnboardingState() async {
    final seen = await LocalPrefsService().getHasSeenOnboarding();
    if (seen != _hasSeenOnboarding) {
      _hasSeenOnboarding = seen;
      notifyListeners();
    }
  }

  void toggleDarkMode(bool enabled) {
    final next = enabled ? ThemeMode.dark : ThemeMode.light;
    if (_themeMode != next) {
      _themeMode = next;
      notifyListeners();
    }
  }

  void completeOnboarding() {
    if (!_hasSeenOnboarding) {
      _hasSeenOnboarding = true;
      notifyListeners();
    }
    LocalPrefsService().setHasSeenOnboarding(true);
  }

  void resetOnboarding() {
    if (_hasSeenOnboarding) {
      _hasSeenOnboarding = false;
      notifyListeners();
    }
    LocalPrefsService().setHasSeenOnboarding(false);
  }
}
