import 'dart:convert';
import 'dart:math';
import 'dart:typed_data';
import 'package:crypto/crypto.dart';

/// Servicio criptográfico de FleaMarket Riobamba:
/// - Cifrado autenticado Encrypt-then-MAC (Stream CTR basado en SHA-256 + etiqueta HMAC-SHA256)
///   con IV aleatorio criptográficamente seguro (`Random.secure()`) de 16 bytes.
/// - Cifrado transparente de datos sensibles (cédula ecuatoriana) y binarios (imágenes de identidad).
/// - Huella de integridad SHA-256 para verificar que las imágenes comprimidas no fueron alteradas.
class DataEncryptionService {
  static final DataEncryptionService _instance =
      DataEncryptionService._internal();
  factory DataEncryptionService() => _instance;
  DataEncryptionService._internal();

  static const String _prefix = 'ENC:v1:';
  static const int _ivLength = 16;
  static const int _macLength = 32;

  /// Clave maestra derivada (puede sobreescribirse por `--dart-define=FM_DATA_SECRET=...`).
  static const String _appSecret = String.fromEnvironment(
    'FM_DATA_SECRET',
    defaultValue: 'FM-Riobamba-ESPOCH-Identity-Key-2026-v1',
  );

  late final List<int> _encKey =
      sha256.convert(utf8.encode('enc|$_appSecret')).bytes;
  late final List<int> _macKey =
      sha256.convert(utf8.encode('mac|$_appSecret')).bytes;

  Uint8List _randomIv() {
    final rng = Random.secure();
    return Uint8List.fromList(
      List<int>.generate(_ivLength, (_) => rng.nextInt(256)),
    );
  }

  /// Genera keystream determinístico de longitud `length` para (encKey, iv) en bloques CTR de 32 bytes.
  Uint8List _xorWithKeystream(Uint8List data, Uint8List iv) {
    final out = Uint8List(data.length);
    final blockCount = (data.length + 31) ~/ 32;
    for (int counter = 0; counter < blockCount; counter++) {
      final counterBytes = <int>[
        (counter >> 24) & 0xFF,
        (counter >> 16) & 0xFF,
        (counter >> 8) & 0xFF,
        counter & 0xFF,
      ];
      final keystreamBlock =
          Hmac(sha256, _encKey).convert([...iv, ...counterBytes]).bytes;
      final start = counter * 32;
      final end = min(start + 32, data.length);
      for (int i = start; i < end; i++) {
        out[i] = data[i] ^ keystreamBlock[i - start];
      }
    }
    return out;
  }

  bool _constantTimeEquals(List<int> a, List<int> b) {
    if (a.length != b.length) return false;
    int diff = 0;
    for (int i = 0; i < a.length; i++) {
      diff |= a[i] ^ b[i];
    }
    return diff == 0;
  }

  /// Cifra bytes (p. ej. imagen comprimida o documento) con IV aleatorio + HMAC-SHA256.
  Uint8List encryptBytes(Uint8List plainBytes) {
    final iv = _randomIv();
    final cipher = _xorWithKeystream(plainBytes, iv);
    final mac = Hmac(sha256, _macKey).convert([...iv, ...cipher]).bytes;
    final combined = Uint8List(_ivLength + cipher.length + _macLength);
    combined.setRange(0, _ivLength, iv);
    combined.setRange(_ivLength, _ivLength + cipher.length, cipher);
    combined.setRange(_ivLength + cipher.length, combined.length, mac);
    return combined;
  }

  /// Descifra y verifica integridad HMAC-SHA256 de un bloque cifrado.
  /// Lanza `FormatException` si el contenido fue manipulado.
  Uint8List decryptBytes(Uint8List payload) {
    if (payload.length < _ivLength + _macLength) {
      throw const FormatException('Paquete cifrado incompleto o corrupto.');
    }
    final iv = payload.sublist(0, _ivLength);
    final macStart = payload.length - _macLength;
    final cipher = payload.sublist(_ivLength, macStart);
    final providedMac = payload.sublist(macStart);
    final expectedMac = Hmac(sha256, _macKey).convert([...iv, ...cipher]).bytes;

    if (!_constantTimeEquals(providedMac, expectedMac)) {
      throw const FormatException(
        'Fallo de verificación criptográfica HMAC-SHA256: datos alterados.',
      );
    }
    return _xorWithKeystream(cipher, iv);
  }

  bool isEncryptedText(String? value) =>
      value != null && value.startsWith(_prefix);

  /// Cifra texto sensible (ej. número de cédula) en formato `ENC:v1:<base64>`.
  String encryptText(String plainText) {
    if (plainText.isEmpty) return '';
    if (isEncryptedText(plainText)) return plainText;
    final encrypted = encryptBytes(Uint8List.fromList(utf8.encode(plainText)));
    return '$_prefix${base64Encode(encrypted)}';
  }

  /// Descifra texto `ENC:v1:<base64>`. Si el texto es legado sin cifrar, lo devuelve intacto.
  String decryptText(String value) {
    if (value.isEmpty) return '';
    if (!isEncryptedText(value)) return value;
    try {
      final raw = base64Decode(value.substring(_prefix.length));
      final plainBytes = decryptBytes(Uint8List.fromList(raw));
      return utf8.decode(plainBytes);
    } catch (_) {
      return value;
    }
  }

  /// Calcula la huella criptográfica SHA-256 en hexadecimal de una imagen comprimida o archivo.
  String computeSha256Hex(Uint8List bytes) {
    return sha256.convert(bytes).toString();
  }

  /// Enmascara una cédula ecuatoriana para visualización privada (`0604****55`).
  String maskCedula(String? cedula) {
    if (cedula == null || cedula.trim().isEmpty) return '';
    final clean = cedula.trim();
    if (clean.length < 6) return '****';
    return '${clean.substring(0, 4)}****${clean.substring(clean.length - 2)}';
  }
}
