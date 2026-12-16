import 'dart:convert';
import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:path_provider/path_provider.dart';

Future<File?> _getPrefsFile() async {
  try {
    final dir = await getApplicationDocumentsDirectory();
    return File('${dir.path}${Platform.pathSeparator}fleamarket_local_prefs.json');
  } catch (e) {
    debugPrint('[LocalPrefsIO] Directorio local no disponible: $e');
    return null;
  }
}

Future<bool> readOnboardingSeenPlatform() async {
  try {
    final file = await _getPrefsFile();
    if (file == null || !await file.exists()) return false;
    final raw = await file.readAsString();
    final data = jsonDecode(raw) as Map<String, dynamic>;
    return data['hasSeenOnboarding'] as bool? ?? false;
  } catch (e) {
    debugPrint('[LocalPrefsIO] Error leyendo preferencias locales: $e');
    return false;
  }
}

Future<void> writeOnboardingSeenPlatform(bool seen) async {
  try {
    final file = await _getPrefsFile();
    if (file == null) return;
    await file.writeAsString(jsonEncode({'hasSeenOnboarding': seen}));
  } catch (e) {
    debugPrint('[LocalPrefsIO] Error guardando preferencias locales: $e');
  }
}
