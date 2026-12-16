import 'local_prefs_stub.dart'
    if (dart.library.io) 'local_prefs_io.dart'
    if (dart.library.js_interop) 'local_prefs_web.dart';

/// Persistencia local ligera y multiplataforma (Android, Windows y Web)
/// sin dependencias externas adicionales.
class LocalPrefsService {
  static final LocalPrefsService _instance = LocalPrefsService._internal();
  factory LocalPrefsService() => _instance;
  LocalPrefsService._internal();

  Future<bool> getHasSeenOnboarding() => readOnboardingSeenPlatform();

  Future<void> setHasSeenOnboarding(bool seen) =>
      writeOnboardingSeenPlatform(seen);
}
