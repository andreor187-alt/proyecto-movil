import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';

class FirebaseAuthService {
  static final FirebaseAuthService _instance = FirebaseAuthService._internal();
  factory FirebaseAuthService() => _instance;
  FirebaseAuthService._internal();

  final FirebaseAuth _auth = FirebaseAuth.instance;

  User? get currentFirebaseUser => _auth.currentUser;
  Stream<User?> get authStateChanges => _auth.authStateChanges();

  Future<UserCredential?> signIn({
    required String email,
    required String password,
  }) async {
    try {
      return await _auth.signInWithEmailAndPassword(
        email: email.trim(),
        password: password.trim(),
      );
    } catch (e) {
      debugPrint('[FirebaseAuthService] Error en login: $e');
      rethrow;
    }
  }

  Future<UserCredential?> signUp({
    required String email,
    required String password,
  }) async {
    try {
      return await _auth.createUserWithEmailAndPassword(
        email: email.trim(),
        password: password.trim(),
      );
    } catch (e) {
      debugPrint('[FirebaseAuthService] Error en registro: $e');
      rethrow;
    }
  }

  /// Autenticación OAuth 2.0 con Google usando Firebase Auth (`signInWithPopup` en Web
  /// y `signInWithProvider` nativo en Android/iOS).
  Future<UserCredential?> signInWithGoogle() async {
    try {
      await _auth.setLanguageCode('es');
      final googleProvider = GoogleAuthProvider()
        ..addScope('email')
        ..addScope('profile')
        ..setCustomParameters({'prompt': 'select_account'});

      if (kIsWeb) {
        return await _auth.signInWithPopup(googleProvider);
      }
      return await _auth.signInWithProvider(googleProvider);
    } catch (e) {
      debugPrint('[FirebaseAuthService] Error en Google OAuth: $e');
      rethrow;
    }
  }

  Future<void> signOut() async {
    try {
      await _auth.signOut();
    } catch (e) {
      debugPrint('[FirebaseAuthService] Error en signOut: $e');
    }
  }

  /// Envía un correo electrónico en español para restablecer la contraseña.
  Future<void> sendPasswordResetEmail({required String email}) async {
    try {
      await _auth.setLanguageCode('es');
      await _auth.sendPasswordResetEmail(email: email.trim());
      debugPrint('[FirebaseAuthService] Correo de recuperación enviado a: $email');
    } catch (e) {
      debugPrint('[FirebaseAuthService] Error al enviar recuperación de contraseña: $e');
      rethrow;
    }
  }

  /// Reautentica con la contraseña actual y actualiza a una nueva contraseña segura.
  Future<void> changePassword({
    required String currentPassword,
    required String newPassword,
  }) async {
    final user = _auth.currentUser;
    if (user == null || user.email == null) {
      throw FirebaseAuthException(
        code: 'no-current-user',
        message: 'Debes iniciar sesión con correo y contraseña para cambiar tu clave.',
      );
    }
    final credential = EmailAuthProvider.credential(
      email: user.email!,
      password: currentPassword.trim(),
    );
    await user.reauthenticateWithCredential(credential);
    await user.updatePassword(newPassword.trim());
  }
}
