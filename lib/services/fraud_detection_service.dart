import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import '../models/security_event_model.dart';
import '../models/user_model.dart';

class QrAttemptAssessment {
  final int recentFailures;
  final int remainingAttempts;
  final bool isLockedOut;
  final Duration? lockoutRemaining;
  final SecurityRiskLevel riskLevel;

  const QrAttemptAssessment({
    required this.recentFailures,
    required this.remainingAttempts,
    required this.isLockedOut,
    required this.lockoutRemaining,
    required this.riskLevel,
  });
}

/// Motor de Detección de Fraude para FleaMarket Riobamba:
/// - Control de intentos fallidos de QR (rate limiting + bloqueo temporal de 15 min)
/// - Captura no bloqueante de IP pública (Android + Web)
/// - Detección de auto-validación QR desde la misma IP (cliente y prestador)
/// - Detección de múltiples cuentas operando desde la misma IP
/// - Detección de ráfagas de inicios de sesión fallidos
class FraudDetectionService {
  static final FraudDetectionService _instance =
      FraudDetectionService._internal();
  factory FraudDetectionService() => _instance;
  FraudDetectionService._internal();

  static const int maxQrFailuresBeforeLockout = 3;
  static const Duration qrAttemptWindow = Duration(minutes: 10);
  static const Duration qrLockoutDuration = Duration(minutes: 15);
  static const int maxLoginFailuresBeforeAlert = 4;

  final Map<String, List<DateTime>> _qrFailureTimestamps = {};
  final Map<String, DateTime> _qrLockoutsUntil = {};
  final Map<String, List<DateTime>> _loginFailureTimestamps = {};

  String? _cachedPublicIp;
  DateTime? _cachedIpAt;

  String get currentPlatformLabel {
    if (kIsWeb) return 'Web';
    switch (defaultTargetPlatform) {
      case TargetPlatform.android:
        return 'Android';
      case TargetPlatform.iOS:
        return 'iOS';
      case TargetPlatform.windows:
        return 'Windows';
      case TargetPlatform.macOS:
        return 'macOS';
      case TargetPlatform.linux:
        return 'Linux';
      case TargetPlatform.fuchsia:
        return 'Fuchsia';
    }
  }

  /// Obtiene la IP pública con timeout corto (2 s) y caché de 10 minutos
  /// para nunca retrasar la experiencia del usuario.
  Future<String> fetchPublicIp({bool forceRefresh = false}) async {
    final now = DateTime.now();
    if (!forceRefresh &&
        _cachedPublicIp != null &&
        _cachedIpAt != null &&
        now.difference(_cachedIpAt!) < const Duration(minutes: 10)) {
      return _cachedPublicIp!;
    }

    try {
      final response = await http
          .get(Uri.parse('https://api.ipify.org?format=json'))
          .timeout(const Duration(seconds: 2));
      if (response.statusCode == 200) {
        final decoded = jsonDecode(response.body);
        if (decoded is Map<String, dynamic>) {
          final ip = (decoded['ip'] as String?)?.trim();
          if (ip != null && ip.isNotEmpty) {
            _cachedPublicIp = ip;
            _cachedIpAt = now;
            return ip;
          }
        }
      }
    } catch (e) {
      debugPrint('[FraudDetection] IP pública no disponible: $e');
    }
    return _cachedPublicIp ?? 'local/offline';
  }

  String get cachedIpOrUnknown => _cachedPublicIp ?? 'local/offline';

  /// Verifica si el usuario tiene el escáner QR bloqueado temporalmente por intentos fallidos.
  Duration? getQrLockoutRemaining(String userId, {DateTime? now}) {
    final current = now ?? DateTime.now();
    final until = _qrLockoutsUntil[userId];
    if (until == null) return null;
    if (current.isAfter(until)) {
      _qrLockoutsUntil.remove(userId);
      return null;
    }
    return until.difference(current);
  }

  /// Registra un intento fallido de validación QR y evalúa si corresponde bloqueo temporal.
  QrAttemptAssessment registerFailedQrAttempt({
    required String userId,
    DateTime? now,
  }) {
    final current = now ?? DateTime.now();
    final list = _qrFailureTimestamps.putIfAbsent(userId, () => []);
    list.removeWhere((t) => current.difference(t) > qrAttemptWindow);
    list.add(current);

    final count = list.length;
    final locked = count >= maxQrFailuresBeforeLockout;
    if (locked) {
      _qrLockoutsUntil[userId] = current.add(qrLockoutDuration);
    }

    final remaining = (maxQrFailuresBeforeLockout - count).clamp(0, maxQrFailuresBeforeLockout);
    final risk = locked
        ? SecurityRiskLevel.high
        : (count >= 2 ? SecurityRiskLevel.medium : SecurityRiskLevel.low);

    return QrAttemptAssessment(
      recentFailures: count,
      remainingAttempts: remaining,
      isLockedOut: locked,
      lockoutRemaining: locked ? qrLockoutDuration : null,
      riskLevel: risk,
    );
  }

  /// Limpia el contador de fallos QR cuando el usuario logra una validación legítima o un admin desbloquea.
  void resetQrFailures(String userId) {
    _qrFailureTimestamps.remove(userId);
    _qrLockoutsUntil.remove(userId);
  }

  /// Registra un intento fallido de login y devuelve `true` si superó el umbral de alerta.
  bool registerFailedLogin(String emailKey, {DateTime? now}) {
    final normalized = emailKey.trim().toLowerCase();
    if (normalized.isEmpty) return false;
    final current = now ?? DateTime.now();
    final list = _loginFailureTimestamps.putIfAbsent(normalized, () => []);
    list.removeWhere((t) => current.difference(t) > const Duration(minutes: 10));
    list.add(current);
    return list.length >= maxLoginFailuresBeforeAlert;
  }

  void resetLoginFailures(String emailKey) {
    _loginFailureTimestamps.remove(emailKey.trim().toLowerCase());
  }

  static bool _isRealIp(String? ip) {
    if (ip == null) return false;
    final clean = ip.trim();
    return clean.isNotEmpty &&
        clean != 'local/offline' &&
        clean != 'desconocida' &&
        clean != 'app';
  }

  /// Detecta posible auto-validación QR cuando cliente y prestador operan desde la misma IP pública.
  bool isSameIpQrSuspected({
    required String? clientIp,
    required String? providerIp,
    required String clientId,
    required String providerId,
  }) {
    if (clientId.isEmpty || providerId.isEmpty || clientId == providerId) {
      return false;
    }
    if (!_isRealIp(clientIp) || !_isRealIp(providerIp)) return false;
    return clientIp!.trim() == providerIp!.trim();
  }

  /// Devuelve usuarios distintos que registraron la misma IP pública.
  List<UserModel> findUsersSharingIp(String ipAddress, List<UserModel> allUsers) {
    if (!_isRealIp(ipAddress)) return const [];
    final clean = ipAddress.trim();
    return allUsers
        .where((u) => u.lastIpAddress?.trim() == clean)
        .toList();
  }

  /// Limpia todo el estado en memoria (útil para tests unitarios).
  @visibleForTesting
  void clearInMemoryState() {
    _qrFailureTimestamps.clear();
    _qrLockoutsUntil.clear();
    _loginFailureTimestamps.clear();
    _cachedPublicIp = null;
    _cachedIpAt = null;
  }
}
