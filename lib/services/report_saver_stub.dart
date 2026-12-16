import 'dart:typed_data';

Future<String> saveReportBytesPlatform({
  required Uint8List bytes,
  required String fileName,
  required String mimeType,
}) async {
  throw UnsupportedError(
    'La descarga de archivos no está soportada en esta plataforma.',
  );
}
