import 'dart:collection';
import 'dart:convert';
import 'dart:typed_data';
import 'package:flutter/material.dart';

/// Caché acotada en memoria para bytes Base64 ya decodificados.
/// Evita re-decodificar imágenes en cada rebuild del chat/listas y elimina parpadeos.
final LinkedHashMap<String, Uint8List> _decodedBase64Cache =
    LinkedHashMap<String, Uint8List>();
const int _maxCacheEntries = 48;

Uint8List? _decodeDataUriCached(String dataUri) {
  final cached = _decodedBase64Cache.remove(dataUri);
  if (cached != null) {
    // Promoción LRU real: mueve el elemento más usado al final
    _decodedBase64Cache[dataUri] = cached;
    return cached;
  }

  final commaIdx = dataUri.indexOf(',');
  if (commaIdx == -1) return null;
  try {
    final payload = dataUri.substring(commaIdx + 1).replaceAll(RegExp(r'\s+'), '');
    final bytes = base64Decode(payload);
    if (bytes.isEmpty) return null;
    if (_decodedBase64Cache.length >= _maxCacheEntries) {
      _decodedBase64Cache.remove(_decodedBase64Cache.keys.first);
    }
    _decodedBase64Cache[dataUri] = bytes;
    return bytes;
  } catch (_) {
    return null;
  }
}

/// Convierte una URL (`https://...`) o un Data URI (`data:image/...;base64,...`)
/// en un [ImageProvider] compatible con `CircleAvatar`, `DecorationImage`, etc.
ImageProvider? resolveImageProvider(String? source) {
  if (source == null || source.trim().isEmpty) return null;
  final trimmed = source.trim();

  if (trimmed.startsWith('data:image')) {
    final bytes = _decodeDataUriCached(trimmed);
    if (bytes != null) return MemoryImage(bytes);
    return null;
  }

  if (trimmed.startsWith('http://') || trimmed.startsWith('https://')) {
    return NetworkImage(trimmed);
  }

  return null;
}

/// Construye un widget [Image] compatible tanto con URLs remotas (`https://`)
/// como con imágenes codificadas en Base64 (`data:image/...;base64,...`),
/// con caché en memoria, `gaplessPlayback` y fallback adaptado a modo claro/oscuro.
Widget buildSmartImage(
  String? source, {
  double? height,
  double? width,
  BoxFit fit = BoxFit.cover,
  Widget? fallback,
  int? cacheWidth,
}) {
  Widget buildFallback(BuildContext context) {
    if (fallback != null) return fallback;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Container(
      height: height ?? 140,
      width: width,
      color: isDark ? const Color(0xFF153645) : Colors.grey.shade100,
      padding: const EdgeInsets.all(12),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(
            Icons.broken_image_outlined,
            size: 26,
            color: isDark ? const Color(0xFF8AAEB9) : Colors.grey.shade500,
          ),
          const SizedBox(height: 6),
          Text(
            'Imagen no disponible',
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w600,
              color: isDark ? const Color(0xFFAEC5CE) : Colors.grey.shade700,
            ),
          ),
        ],
      ),
    );
  }

  if (source == null || source.trim().isEmpty) {
    return Builder(builder: buildFallback);
  }

  final trimmed = source.trim();

  final int? effectiveCacheWidth =
      cacheWidth ?? ((height != null && height <= 260) ? 720 : null);

  if (trimmed.startsWith('data:image')) {
    final bytes = _decodeDataUriCached(trimmed);
    if (bytes != null) {
      return Image.memory(
        bytes,
        height: height,
        width: width,
        fit: fit,
        cacheWidth: effectiveCacheWidth,
        gaplessPlayback: true,
        errorBuilder: (ctx, _, _) => buildFallback(ctx),
      );
    }
    return Builder(builder: buildFallback);
  }

  if (trimmed.startsWith('http://') || trimmed.startsWith('https://')) {
    return Image.network(
      trimmed,
      height: height,
      width: width,
      fit: fit,
      cacheWidth: effectiveCacheWidth,
      gaplessPlayback: true,
      loadingBuilder: (ctx, child, loadingProgress) {
        if (loadingProgress == null) return child;
        final isDark = Theme.of(ctx).brightness == Brightness.dark;
        return Container(
          height: height ?? 150,
          width: width,
          color: isDark ? const Color(0xFF153645) : Colors.grey.shade100,
          child: const Center(child: CircularProgressIndicator(strokeWidth: 2)),
        );
      },
      errorBuilder: (ctx, _, _) => buildFallback(ctx),
    );
  }

  return Builder(builder: buildFallback);
}

/// Previsualización fotográfica que muestra la imagen COMPLETA (`BoxFit.contain`)
/// centrada sobre un marco elegante, evitando recortes en pantallas anchas o verticales.
class SmartPhotoPreview extends StatelessWidget {
  final String? source;
  final double height;
  final double? maxWidth;
  final double borderRadius;
  final VoidCallback? onTap;
  final bool showZoomBadge;

  const SmartPhotoPreview({
    super.key,
    required this.source,
    this.height = 190,
    this.maxWidth,
    this.borderRadius = 14,
    this.onTap,
    this.showZoomBadge = true,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final frameBg = isDark ? const Color(0xFF0A2029) : const Color(0xFFF1F5F4);
    final borderCol = isDark ? const Color(0xFF214A5C) : const Color(0xFFD8E4E0);

    Widget content = Container(
      height: height,
      width: maxWidth ?? double.infinity,
      decoration: BoxDecoration(
        color: frameBg,
        borderRadius: BorderRadius.circular(borderRadius),
        border: Border.all(color: borderCol),
      ),
      clipBehavior: Clip.antiAlias,
      child: Stack(
        fit: StackFit.expand,
        children: [
          Padding(
            padding: const EdgeInsets.all(4),
            child: buildSmartImage(
              source,
              fit: BoxFit.contain,
            ),
          ),
          if (showZoomBadge && onTap != null)
            Positioned(
              bottom: 8,
              right: 8,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
                decoration: BoxDecoration(
                  color: Colors.black.withValues(alpha: 0.65),
                  borderRadius: BorderRadius.circular(16),
                ),
                child: const Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(Icons.fullscreen_rounded, size: 14, color: Colors.white),
                    SizedBox(width: 4),
                    Text(
                      'Ampliar',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 10.5,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
                ),
              ),
            ),
        ],
      ),
    );

    if (onTap != null) {
      content = GestureDetector(onTap: onTap, child: content);
    }
    return content;
  }
}
