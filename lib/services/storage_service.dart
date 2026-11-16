import 'dart:io';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:flutter/foundation.dart';
import 'package:image_picker/image_picker.dart';

class StorageService {
  static final StorageService _instance = StorageService._internal();
  factory StorageService() => _instance;
  StorageService._internal();

  final FirebaseStorage _storage = FirebaseStorage.instance;
  final ImagePicker _picker = ImagePicker();

  /// Captura una foto desde la cámara o galería
  Future<XFile?> pickImage({required ImageSource source}) async {
    try {
      final XFile? image = await _picker.pickImage(
        source: source,
        maxWidth: 1600,
        maxHeight: 1600,
        imageQuality: 85, // Compresión automática optimizada
      );
      return image;
    } catch (e) {
      debugPrint('[StorageService] Error al seleccionar imagen: $e');
      return null;
    }
  }

  /// Sube la foto frontal de la cédula a Firebase Storage y retorna la URL pública
  Future<String?> uploadCedulaFront({
    required String userId,
    required String cedulaNumber,
    required XFile file,
  }) async {
    try {
      final fileName = 'cedula_${cedulaNumber}_${DateTime.now().millisecondsSinceEpoch}.jpg';
      final storageRef = _storage.ref().child('cedulas').child(userId).child(fileName);

      UploadTask uploadTask;
      final metadata = SettableMetadata(
        contentType: 'image/jpeg',
        customMetadata: {
          'userId': userId,
          'cedulaNumber': cedulaNumber,
          'uploadedAt': DateTime.now().toIso8601String(),
        },
      );

      if (kIsWeb) {
        final bytes = await file.readAsBytes();
        uploadTask = storageRef.putData(bytes, metadata);
      } else {
        uploadTask = storageRef.putFile(File(file.path), metadata);
      }

      final snapshot = await uploadTask;
      final downloadUrl = await snapshot.ref.getDownloadURL();
      debugPrint('[StorageService] Cédula subida exitosamente: $downloadUrl');
      return downloadUrl;
    } catch (e) {
      debugPrint('[StorageService] Error al subir cédula a Firebase Storage: $e');
      rethrow;
    }
  }

  /// Sube una foto representativa para una oferta de servicio
  Future<String?> uploadOfferImage({
    required String offerId,
    required XFile file,
  }) async {
    try {
      final fileName = 'offer_${offerId}_${DateTime.now().millisecondsSinceEpoch}.jpg';
      final storageRef = _storage.ref().child('offers').child(fileName);

      UploadTask uploadTask;
      final metadata = SettableMetadata(contentType: 'image/jpeg');

      if (kIsWeb) {
        final bytes = await file.readAsBytes();
        uploadTask = storageRef.putData(bytes, metadata);
      } else {
        uploadTask = storageRef.putFile(File(file.path), metadata);
      }

      final snapshot = await uploadTask;
      return await snapshot.ref.getDownloadURL();
    } catch (e) {
      debugPrint('[StorageService] Error al subir foto de oferta: $e');
      return null;
    }
  }

  /// Sube la foto de perfil del usuario a Firebase Storage y retorna la URL pública
  Future<String?> uploadProfilePicture({
    required String userId,
    required XFile file,
  }) async {
    try {
      final fileName = 'avatar_${DateTime.now().millisecondsSinceEpoch}.jpg';
      final storageRef = _storage.ref().child('profiles').child(userId).child(fileName);

      UploadTask uploadTask;
      final metadata = SettableMetadata(
        contentType: 'image/jpeg',
        customMetadata: {
          'userId': userId,
          'uploadedAt': DateTime.now().toIso8601String(),
        },
      );

      if (kIsWeb) {
        final bytes = await file.readAsBytes();
        uploadTask = storageRef.putData(bytes, metadata);
      } else {
        uploadTask = storageRef.putFile(File(file.path), metadata);
      }

      final snapshot = await uploadTask;
      final downloadUrl = await snapshot.ref.getDownloadURL();
      debugPrint('[StorageService] Foto de perfil subida exitosamente: $downloadUrl');
      return downloadUrl;
    } catch (e) {
      debugPrint('[StorageService] Error al subir foto de perfil: $e');
      rethrow;
    }
  }
}
