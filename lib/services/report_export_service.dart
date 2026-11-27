import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:path_provider/path_provider.dart';

class ReportExportService {
  static final ReportExportService _instance = ReportExportService._internal();
  factory ReportExportService() => _instance;
  ReportExportService._internal();

  /// Guarda físicamente el archivo de reporte en el almacenamiento del dispositivo
  Future<File> saveReportFile({
    required String content,
    required String extension, // 'csv' o 'txt'
    String? customPrefix,
  }) async {
    try {
      Directory? targetDir;

      // 1. Intentar obtener la carpeta de Descargas del dispositivo
      if (!kIsWeb) {
        if (Platform.isAndroid) {
          // En Android buscar directamente la carpeta pública de Descargas
          final publicDownloadDir = Directory('/storage/emulated/0/Download');
          if (await publicDownloadDir.exists()) {
            targetDir = publicDownloadDir;
          } else {
            targetDir = await getExternalStorageDirectory() ??
                await getApplicationDocumentsDirectory();
          }
        } else if (Platform.isWindows || Platform.isMacOS || Platform.isLinux) {
          targetDir = await getDownloadsDirectory() ??
              await getApplicationDocumentsDirectory();
        } else {
          targetDir = await getApplicationDocumentsDirectory();
        }
      } else {
        targetDir = await getApplicationDocumentsDirectory();
      }

      final timestamp = DateTime.now().millisecondsSinceEpoch;
      final prefix = customPrefix ?? 'reporte_fleamarket_riobamba';
      final fileName = '${prefix}_$timestamp.$extension';
      final filePath = '${targetDir.path}/$fileName';

      final file = File(filePath);
      await file.writeAsString(content, flush: true);

      debugPrint('[ReportExportService] Archivo guardado físicamente en: $filePath');
      return file;
    } catch (e) {
      debugPrint('[ReportExportService] Error al guardar archivo físicamente: $e');
      rethrow;
    }
  }
}
