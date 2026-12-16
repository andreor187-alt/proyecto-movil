import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:path_provider/path_provider.dart';

Future<String> saveReportBytesPlatform({
  required Uint8List bytes,
  required String fileName,
  required String mimeType,
}) async {
  final candidates = await _resolveCandidateDirectories();
  Object? lastError;

  for (final dir in candidates) {
    try {
      if (!await dir.exists()) {
        await dir.create(recursive: true);
      }
      final sep = Platform.pathSeparator;
      final filePath = dir.path.endsWith(sep)
          ? '${dir.path}$fileName'
          : '${dir.path}$sep$fileName';
      final file = File(filePath);
      await file.writeAsBytes(bytes, flush: true);
      debugPrint('[ReportExportService] Archivo guardado físicamente en: $filePath');
      return filePath;
    } catch (e) {
      lastError = e;
      debugPrint('[ReportExportService] Falló escritura en ${dir.path}: $e');
    }
  }

  throw Exception(
    'No se pudo escribir el archivo en ninguna carpeta disponible: $lastError',
  );
}

Future<List<Directory>> _resolveCandidateDirectories() async {
  final dirs = <Directory>[];

  void addIfValid(Directory? dir) {
    if (dir != null && !dirs.any((d) => d.path == dir.path)) {
      dirs.add(dir);
    }
  }

  Future<void> tryAdd(Future<Directory?> Function() getter) async {
    try {
      addIfValid(await getter());
    } catch (e) {
      // Captura MissingPluginException u otros errores nativos sin romper el flujo
      debugPrint('[ReportExportService] Directorio opcional omitido: $e');
    }
  }

  if (Platform.isAndroid) {
    addIfValid(Directory('/storage/emulated/0/Download'));
    addIfValid(Directory('/sdcard/Download'));
    await tryAdd(getDownloadsDirectory);
    await tryAdd(getExternalStorageDirectory);
    await tryAdd(getApplicationDocumentsDirectory);
  } else if (Platform.isWindows) {
    await tryAdd(getDownloadsDirectory);
    final userProfile = Platform.environment['USERPROFILE'];
    if (userProfile != null && userProfile.isNotEmpty) {
      addIfValid(Directory('$userProfile\\Downloads'));
      addIfValid(Directory('$userProfile\\Documents'));
    }
    await tryAdd(getApplicationDocumentsDirectory);
  } else if (Platform.isMacOS || Platform.isLinux) {
    await tryAdd(getDownloadsDirectory);
    final home = Platform.environment['HOME'];
    if (home != null && home.isNotEmpty) {
      addIfValid(Directory('$home/Downloads'));
      addIfValid(Directory('$home/Documents'));
    }
    await tryAdd(getApplicationDocumentsDirectory);
  } else {
    await tryAdd(getApplicationDocumentsDirectory);
  }

  // Respaldo universal del sistema si path_provider aún no fue recompilado tras hot-reload
  addIfValid(Directory.systemTemp);
  return dirs;
}
