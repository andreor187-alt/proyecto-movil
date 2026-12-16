import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

class DirectLauncher {
  /// Opens WhatsApp chat directly with predefined message
  static Future<void> openWhatsApp({
    required BuildContext context,
    required String phoneNumber,
    required String message,
  }) async {
    // Format Ecuadorian phone number: ensure country code +593
    String cleanNumber = phoneNumber.replaceAll(RegExp(r'[^0-9]'), '');
    if (cleanNumber.startsWith('0')) {
      cleanNumber = '593${cleanNumber.substring(1)}';
    } else if (!cleanNumber.startsWith('593')) {
      cleanNumber = '593$cleanNumber';
    }

    final Uri whatsappUri = Uri.parse(
      'https://wa.me/$cleanNumber?text=${Uri.encodeComponent(message)}',
    );

    try {
      final launched = await launchUrl(
        whatsappUri,
        mode: LaunchMode.externalApplication,
      );
      if (!launched && context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('No se pudo abrir WhatsApp para el número $phoneNumber'),
            backgroundColor: Colors.redAccent,
          ),
        );
      }
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Error al conectar con WhatsApp: $e'),
            backgroundColor: Colors.redAccent,
          ),
        );
      }
    }
  }

  /// Initiates a standard cellular phone call
  static Future<void> makePhoneCall({
    required BuildContext context,
    required String phoneNumber,
  }) async {
    final Uri phoneUri = Uri(scheme: 'tel', path: phoneNumber);
    try {
      final launched = await launchUrl(phoneUri);
      if (!launched && context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('No se pudo marcar al número $phoneNumber'),
            backgroundColor: Colors.redAccent,
          ),
        );
      }
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Error al iniciar llamada: $e'),
            backgroundColor: Colors.redAccent,
          ),
        );
      }
    }
  }

  /// Abre Google Maps / app de mapas con la ubicación exacta para guiar al prestador.
  static Future<void> openMapsDirections({
    required BuildContext context,
    required double latitude,
    required double longitude,
    String? label,
  }) async {
    final query = '$latitude,$longitude';
    final Uri mapsUri = Uri.parse(
      'https://www.google.com/maps/search/?api=1&query=${Uri.encodeComponent(query)}',
    );
    try {
      final launched = await launchUrl(
        mapsUri,
        mode: LaunchMode.externalApplication,
      );
      if (!launched && context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              'No se pudo abrir el mapa para ${label ?? query}.',
            ),
            backgroundColor: Colors.redAccent,
          ),
        );
      }
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Error al abrir ubicación en mapa: $e'),
            backgroundColor: Colors.redAccent,
          ),
        );
      }
    }
  }
}
