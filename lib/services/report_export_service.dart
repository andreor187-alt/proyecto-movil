import 'dart:convert';
import 'dart:typed_data';
import 'report_saver_stub.dart'
    if (dart.library.js_interop) 'report_saver_web.dart'
    if (dart.library.io) 'report_saver_io.dart';

class ReportExportService {
  static final ReportExportService _instance = ReportExportService._internal();
  factory ReportExportService() => _instance;
  ReportExportService._internal();

  /// Guarda físicamente un archivo binario (ej. PDF) en el almacenamiento del dispositivo o Web.
  /// Devuelve la ruta física o ubicación de descarga.
  Future<String> saveReportBytes({
    required Uint8List bytes,
    required String extension, // 'pdf', 'csv' o 'txt'
    String? customPrefix,
  }) async {
    final timestamp = DateTime.now().millisecondsSinceEpoch;
    final prefix = customPrefix ?? 'reporte_fleamarket_riobamba';
    final ext = extension.toLowerCase().replaceAll('.', '');
    final fileName = '${prefix}_$timestamp.$ext';

    final mimeType = switch (ext) {
      'pdf' => 'application/pdf',
      'xlsx' =>
        'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet',
      'csv' => 'text/csv;charset=utf-8',
      _ => 'text/plain;charset=utf-8',
    };

    return saveReportBytesPlatform(
      bytes: bytes,
      fileName: fileName,
      mimeType: mimeType,
    );
  }

  /// Guarda físicamente un archivo de texto (CSV o TXT) con codificación UTF-8.
  /// Para CSV agrega BOM UTF-8 para compatibilidad directa con Excel en español.
  Future<String> saveReportText({
    required String content,
    required String extension, // 'csv' o 'txt'
    String? customPrefix,
  }) async {
    final encoded = utf8.encode(content);
    final ext = extension.toLowerCase().replaceAll('.', '');
    final Uint8List bytes;
    if (ext == 'csv') {
      // UTF-8 BOM (0xEF, 0xBB, 0xBF) para que Excel reconozca tildes y ñ
      bytes = Uint8List.fromList([0xEF, 0xBB, 0xBF, ...encoded]);
    } else {
      bytes = Uint8List.fromList(encoded);
    }

    return saveReportBytes(
      bytes: bytes,
      extension: ext,
      customPrefix: customPrefix,
    );
  }
}
