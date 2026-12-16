import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:url_launcher/url_launcher.dart';
import '../core/constants/app_colors.dart';
import '../widgets/brand_widgets.dart';

class AppReleaseConfig {
  final String latestVersion;
  final int latestBuildNumber;
  final String downloadUrl;
  final String releaseNotes;
  final bool forceUpdate;
  final DateTime? updatedAt;

  const AppReleaseConfig({
    required this.latestVersion,
    required this.latestBuildNumber,
    required this.downloadUrl,
    required this.releaseNotes,
    this.forceUpdate = false,
    this.updatedAt,
  });

  bool get isUpdateAvailable =>
      latestBuildNumber > AppUpdateService.currentBuildNumber &&
      downloadUrl.trim().isNotEmpty;

  Map<String, dynamic> toJson() => {
        'latestVersion': latestVersion.trim(),
        'latestBuildNumber': latestBuildNumber,
        'downloadUrl': downloadUrl.trim(),
        'releaseNotes': releaseNotes.trim(),
        'forceUpdate': forceUpdate,
        'updatedAt': (updatedAt ?? DateTime.now()).toIso8601String(),
      };

  factory AppReleaseConfig.fromJson(Map<String, dynamic> json) {
    return AppReleaseConfig(
      latestVersion: (json['latestVersion'] as String?)?.trim() ??
          AppUpdateService.currentVersion,
      latestBuildNumber: (json['latestBuildNumber'] as num?)?.toInt() ??
          AppUpdateService.currentBuildNumber,
      downloadUrl: (json['downloadUrl'] as String?)?.trim() ?? '',
      releaseNotes: (json['releaseNotes'] as String?)?.trim() ?? '',
      forceUpdate: (json['forceUpdate'] as bool?) ?? false,
      updatedAt: json['updatedAt'] != null
          ? DateTime.tryParse(json['updatedAt'].toString())
          : null,
    );
  }
}

/// Servicio de actualización automática OTA para FleaMarket Riobamba (Android APK).
/// Lee la configuración de versión publicada por el Admin en Firestore (`app_config/android_release`)
/// y ofrece descarga directa del nuevo APK dentro de la misma app.
class AppUpdateService {
  static final AppUpdateService _instance = AppUpdateService._internal();
  factory AppUpdateService() => _instance;
  AppUpdateService._internal();

  /// Mantener sincronizado con `version:` en `pubspec.yaml`.
  static const String currentVersion = '1.0.0';
  static const int currentBuildNumber = 1;

  bool _checkedThisSession = false;

  FirebaseFirestore get _firestore {
    try {
      return FirebaseFirestore.instanceFor(
        app: Firebase.app(),
        databaseId: 'default',
      );
    } catch (_) {
      return FirebaseFirestore.instance;
    }
  }

  DocumentReference<Map<String, dynamic>> get _releaseDoc =>
      _firestore.collection('app_config').doc('android_release');

  Future<AppReleaseConfig?> fetchLatestRelease() async {
    try {
      if (Firebase.apps.isEmpty) return null;
      final snap = await _releaseDoc.get().timeout(const Duration(seconds: 5));
      if (!snap.exists || snap.data() == null) return null;
      return AppReleaseConfig.fromJson(snap.data()!);
    } catch (e) {
      debugPrint('[AppUpdateService] No se pudo consultar actualización: $e');
      return null;
    }
  }

  Future<bool> publishRelease(AppReleaseConfig config) async {
    try {
      await _releaseDoc.set(config.toJson(), SetOptions(merge: true));
      return true;
    } catch (e) {
      debugPrint('[AppUpdateService] Error publicando versión: $e');
      return false;
    }
  }

  /// Comprueba si hay una versión más reciente en Firestore y muestra el diálogo de actualización.
  /// En chequeo automático (`manual: false`) solo se ejecuta una vez por sesión y solo en Android.
  Future<void> checkAndPromptUpdate(
    BuildContext context, {
    bool manual = false,
  }) async {
    if (!manual) {
      if (_checkedThisSession) return;
      if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) return;
      _checkedThisSession = true;
    }

    final release = await fetchLatestRelease();
    if (!context.mounted) return;

    if (release != null && release.isUpdateAvailable) {
      await showUpdateDialog(context, release);
    } else if (manual) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            '¡Ya tienes la última versión instalada (v$currentVersion · Build #$currentBuildNumber)!',
          ),
          backgroundColor: AppColors.success,
        ),
      );
    }
  }

  Future<void> showUpdateDialog(
    BuildContext context,
    AppReleaseConfig release,
  ) async {
    await showDialog<void>(
      context: context,
      barrierDismissible: !release.forceUpdate,
      builder: (dialogCtx) {
        return PopScope(
          canPop: !release.forceUpdate,
          child: Dialog(
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(24),
            ),
            clipBehavior: Clip.antiAlias,
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 380),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 18,
                      vertical: 16,
                    ),
                    decoration: BoxDecoration(
                      gradient: AppColors.brandGradientOf(dialogCtx),
                    ),
                    child: Row(
                      children: [
                        const BrandLogo.compact(size: 44),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                release.forceUpdate
                                    ? 'ACTUALIZACIÓN OBLIGATORIA'
                                    : 'NUEVA VERSIÓN DISPONIBLE',
                                style: const TextStyle(
                                  fontSize: 10,
                                  fontWeight: FontWeight.w800,
                                  letterSpacing: 0.7,
                                  color: Color(0xFFF7B27A),
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                'FleaMarket v${release.latestVersion}',
                                style: const TextStyle(
                                  fontSize: 17,
                                  fontWeight: FontWeight.w900,
                                  color: Colors.white,
                                ),
                              ),
                              Text(
                                'Instalada: v$currentVersion (#$currentBuildNumber) → Nueva: v${release.latestVersion} (#${release.latestBuildNumber})',
                                style: const TextStyle(
                                  fontSize: 11,
                                  color: Colors.white70,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.all(18),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        if (release.releaseNotes.isNotEmpty) ...[
                          Container(
                            padding: const EdgeInsets.all(12),
                            decoration: BoxDecoration(
                              color: AppColors.sandOf(dialogCtx),
                              borderRadius: BorderRadius.circular(14),
                              border: Border.all(
                                color: AppColors.borderOf(dialogCtx),
                              ),
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'NOVEDADES DE ESTA VERSIÓN',
                                  style: TextStyle(
                                    fontSize: 10,
                                    fontWeight: FontWeight.w800,
                                    letterSpacing: 0.5,
                                    color: AppColors.primaryOf(dialogCtx),
                                  ),
                                ),
                                const SizedBox(height: 5),
                                Text(
                                  release.releaseNotes,
                                  style: TextStyle(
                                    fontSize: 12.5,
                                    color: AppColors.textPrimaryOf(dialogCtx),
                                    height: 1.38,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(height: 14),
                        ],
                        Text(
                          'Se descargará el nuevo APK oficial. Al terminar, tócalo para actualizar sin perder tu cuenta ni tus chats.',
                          style: TextStyle(
                            fontSize: 11.5,
                            color: AppColors.textSecondaryOf(dialogCtx),
                            height: 1.35,
                          ),
                        ),
                        const SizedBox(height: 14),
                        DecoratedBox(
                          decoration: BoxDecoration(
                            gradient: AppColors.terracottaGradient,
                            borderRadius: BorderRadius.circular(14),
                          ),
                          child: ElevatedButton.icon(
                            onPressed: () async {
                              final uri = Uri.tryParse(release.downloadUrl);
                              if (uri != null) {
                                final ok = await launchUrl(
                                  uri,
                                  mode: LaunchMode.externalApplication,
                                );
                                if (!ok && dialogCtx.mounted) {
                                  await Clipboard.setData(
                                    ClipboardData(text: release.downloadUrl),
                                  );
                                  if (!dialogCtx.mounted) return;
                                  ScaffoldMessenger.of(dialogCtx).showSnackBar(
                                    const SnackBar(
                                      content: Text(
                                        'Enlace del APK copiado al portapapeles. Pégalo en tu navegador.',
                                      ),
                                    ),
                                  );
                                }
                              }
                            },
                            icon: const Icon(
                              Icons.system_update_alt_rounded,
                              color: Colors.white,
                              size: 19,
                            ),
                            label: const Text(
                              'Descargar e Instalar',
                              style: TextStyle(
                                fontWeight: FontWeight.w800,
                                color: Colors.white,
                              ),
                            ),
                            style: ElevatedButton.styleFrom(
                              backgroundColor: Colors.transparent,
                              shadowColor: Colors.transparent,
                              padding: const EdgeInsets.symmetric(vertical: 13),
                            ),
                          ),
                        ),
                        if (!release.forceUpdate) ...[
                          const SizedBox(height: 8),
                          TextButton(
                            onPressed: () => Navigator.pop(dialogCtx),
                            child: Text(
                              'Más tarde',
                              style: TextStyle(
                                fontWeight: FontWeight.w700,
                                color: AppColors.textSecondaryOf(dialogCtx),
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}
