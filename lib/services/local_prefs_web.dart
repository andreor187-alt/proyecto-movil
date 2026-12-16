import 'package:web/web.dart' as web;

const String _kOnboardingKey = 'fleamarket_has_seen_onboarding';

Future<bool> readOnboardingSeenPlatform() async {
  try {
    return web.window.localStorage.getItem(_kOnboardingKey) == 'true';
  } catch (_) {
    return false;
  }
}

Future<void> writeOnboardingSeenPlatform(bool seen) async {
  try {
    web.window.localStorage.setItem(_kOnboardingKey, seen ? 'true' : 'false');
  } catch (_) {}
}
