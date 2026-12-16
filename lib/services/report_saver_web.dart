import 'dart:js_interop';
import 'dart:typed_data';
import 'package:web/web.dart' as web;

Future<String> saveReportBytesPlatform({
  required Uint8List bytes,
  required String fileName,
  required String mimeType,
}) async {
  final jsUint8Array = bytes.toJS;
  final blobParts = <JSAny>[jsUint8Array].toJS;
  final blob = web.Blob(blobParts, web.BlobPropertyBag(type: mimeType));
  final url = web.URL.createObjectURL(blob);

  final anchor = web.document.createElement('a') as web.HTMLAnchorElement
    ..href = url
    ..download = fileName
    ..style.display = 'none';

  web.document.body?.appendChild(anchor);
  anchor.click();
  anchor.remove();
  web.URL.revokeObjectURL(url);

  return 'Descargas del navegador ($fileName)';
}
