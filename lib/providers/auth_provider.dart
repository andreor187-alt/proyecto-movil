import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart' as fb;
import '../models/user_model.dart';
import '../services/firestore_service.dart';
import '../services/auth_service.dart';

class AuthProvider extends ChangeNotifier {
  final List<UserModel> _allUsers = [];
  UserModel? _currentUser;
  bool _isLoading = false;
  String? _errorMessage;

  AuthProvider() {
    _initAuthListener();
    _initFirestoreStream();
  }

  void _initAuthListener() {
    // Escuchar el estado de autenticación real de Firebase
    FirebaseAuthService().authStateChanges.listen((fbUser) async {
      if (fbUser != null) {
        _isLoading = true;
        notifyListeners();
        final userFromDb = await FirestoreService().getUser(fbUser.uid);
        if (userFromDb != null) {
          _currentUser = userFromDb;
          final idx = _allUsers.indexWhere((u) => u.id == userFromDb.id);
          if (idx != -1) {
            _allUsers[idx] = userFromDb;
          } else {
            _allUsers.add(userFromDb);
          }
        }
        _isLoading = false;
        notifyListeners();
      } else {
        _currentUser = null;
        notifyListeners();
      }
    });
  }

  void _initFirestoreStream() {
    try {
      FirestoreService().streamUsers().listen((usersFromDb) {
        if (usersFromDb.isNotEmpty) {
          for (final u in usersFromDb) {
            final idx = _allUsers.indexWhere((existing) => existing.id == u.id);
            if (idx != -1) {
              _allUsers[idx] = u;
            } else {
              _allUsers.add(u);
            }
            if (_currentUser?.id == u.id) {
              _currentUser = u;
            }
          }
          notifyListeners();
        }
      }, onError: (e) {
        debugPrint('[AuthProvider] Error en stream de usuarios: $e');
      });
    } catch (e) {
      debugPrint('[AuthProvider] Firestore no disponible: $e');
    }
  }

  UserModel? get currentUser => _currentUser;
  bool get isAuthenticated => _currentUser != null;
  bool get isLoading => _isLoading;
  String? get errorMessage => _errorMessage;
  List<UserModel> get allUsers => List.unmodifiable(_allUsers);

  List<UserModel> get pendingVerifications => _allUsers
      .where((u) => u.identityStatus == IdentityStatus.pendiente)
      .toList();

  /// Switch user helper
  void switchActiveUser(UserModel user) {
    _currentUser = user;
    _errorMessage = null;
    notifyListeners();
  }

  Future<bool> login(String email, String password) async {
    _isLoading = true;
    _errorMessage = null;
    notifyListeners();

    // Autenticación real con Firebase Authentication
    try {
      final credential = await FirebaseAuthService().signIn(
        email: email,
        password: password,
      );

      if (credential?.user != null) {
        final uid = credential!.user!.uid;
        // Buscar el usuario en Cloud Firestore
        final userFromDb = await FirestoreService().getUser(uid);
        if (userFromDb != null) {
          if (userFromDb.isSuspended) {
            _errorMessage = 'Esta cuenta se encuentra suspendida por la administración de FleaMarket.';
            _isLoading = false;
            notifyListeners();
            return false;
          }
          _currentUser = userFromDb;
          final idx = _allUsers.indexWhere((u) => u.id == userFromDb.id);
          if (idx != -1) {
            _allUsers[idx] = userFromDb;
          } else {
            _allUsers.add(userFromDb);
          }
          _isLoading = false;
          notifyListeners();
          return true;
        } else {
          // El usuario existe en Firebase Auth pero aún no tenía documento en Firestore
          final fallbackUser = UserModel(
            id: uid,
            name: credential.user!.displayName ?? email.split('@').first,
            email: email,
            phone: '',
            role: UserRole.cliente,
            createdAt: DateTime.now(),
          );
          await FirestoreService().saveUser(fallbackUser);
          _currentUser = fallbackUser;
          _allUsers.add(fallbackUser);
          _isLoading = false;
          notifyListeners();
          return true;
        }
      }
    } on fb.FirebaseAuthException catch (e) {
      debugPrint('[AuthProvider] Firebase Auth error: ${e.code} - ${e.message}');
      if (e.code == 'user-not-found') {
        _errorMessage = 'No existe una cuenta registrada con este correo.';
      } else if (e.code == 'wrong-password' || e.code == 'invalid-credential') {
        _errorMessage = 'Contraseña o credenciales incorrectas.';
      } else if (e.code == 'invalid-email') {
        _errorMessage = 'El formato del correo electrónico no es válido.';
      } else if (e.code == 'user-disabled') {
        _errorMessage = 'Esta cuenta ha sido deshabilitada.';
      } else {
        _errorMessage = e.message ?? 'Error al iniciar sesión.';
      }
      _isLoading = false;
      notifyListeners();
      return false;
    } catch (e) {
      debugPrint('[AuthProvider] Error general en login: $e');
      _errorMessage = 'Error de conexión. Inténtalo nuevamente.';
      _isLoading = false;
      notifyListeners();
      return false;
    }

    _errorMessage = 'Credenciales no válidas.';
    _isLoading = false;
    notifyListeners();
    return false;
  }

  Future<bool> register({
    required String name,
    required String email,
    required String password,
    required String phone,
    required UserRole role,
    String? bio,
  }) async {
    _isLoading = true;
    _errorMessage = null;
    notifyListeners();

    String newUserId = 'user_${DateTime.now().millisecondsSinceEpoch}';

    // 1. Crear usuario en Firebase Authentication
    try {
      final credential = await FirebaseAuthService().signUp(
        email: email,
        password: password,
      );
      if (credential?.user != null) {
        newUserId = credential!.user!.uid;
      }
    } on fb.FirebaseAuthException catch (e) {
      debugPrint('[AuthProvider] Firebase Auth SignUp error: ${e.code} - ${e.message}');
      if (e.code == 'email-already-in-use') {
        _errorMessage = 'El correo electrónico ya se encuentra registrado.';
      } else if (e.code == 'weak-password') {
        _errorMessage = 'La contraseña es muy débil. Usa al menos 6 caracteres.';
      } else if (e.code == 'invalid-email') {
        _errorMessage = 'El correo electrónico no tiene un formato válido.';
      } else {
        _errorMessage = e.message ?? 'Error al registrar usuario en Firebase.';
      }
      _isLoading = false;
      notifyListeners();
      return false;
    } catch (e) {
      debugPrint('[AuthProvider] Error al registrar con Firebase: $e');
    }

    // 2. Crear modelo de usuario y persistir en Firestore
    final newUser = UserModel(
      id: newUserId,
      name: name,
      email: email,
      phone: phone,
      role: role,
      bio: bio,
      identityStatus: IdentityStatus.sinSubir,
      createdAt: DateTime.now(),
    );

    _allUsers.add(newUser);
    _currentUser = newUser;
    _isLoading = false;
    notifyListeners();

    try {
      await FirestoreService().saveUser(newUser);
    } catch (e) {
      debugPrint('[AuthProvider] Error al guardar nuevo usuario en Firestore: $e');
    }
    return true;
  }

  void logout() async {
    _currentUser = null;
    notifyListeners();
    try {
      await FirebaseAuthService().signOut();
    } catch (e) {
      debugPrint('[AuthProvider] Error en logout de Firebase: $e');
    }
  }

  /// Envía un correo de recuperación de contraseña con Firebase Authentication
  Future<bool> sendPasswordReset(String email) async {
    _isLoading = true;
    _errorMessage = null;
    notifyListeners();

    try {
      await FirebaseAuthService().sendPasswordResetEmail(email: email.trim());
      _isLoading = false;
      notifyListeners();
      return true;
    } on fb.FirebaseAuthException catch (e) {
      debugPrint('[AuthProvider] Password reset error: ${e.code} - ${e.message}');
      if (e.code == 'user-not-found') {
        _errorMessage = 'No existe una cuenta registrada con este correo electrónico.';
      } else if (e.code == 'invalid-email') {
        _errorMessage = 'El formato del correo electrónico no es válido.';
      } else {
        _errorMessage = e.message ?? 'Error al enviar correo de recuperación.';
      }
      _isLoading = false;
      notifyListeners();
      return false;
    } catch (e) {
      debugPrint('[AuthProvider] Error general en reset de contraseña: $e');
      _errorMessage = 'Error de conexión. Inténtalo nuevamente.';
      _isLoading = false;
      notifyListeners();
      return false;
    }
  }

  /// Actualiza los datos del perfil del usuario (nombre, teléfono, biografía, foto)
  Future<bool> updateProfile({
    required String name,
    required String phone,
    String? bio,
    String? photoUrl,
  }) async {
    if (_currentUser == null) return false;

    _isLoading = true;
    _errorMessage = null;
    notifyListeners();

    try {
      final updated = _currentUser!.copyWith(
        name: name,
        phone: phone,
        bio: bio,
        photoUrl: photoUrl ?? _currentUser!.photoUrl,
      );

      _updateUserInList(updated);
      _currentUser = updated;

      // Guardar en Cloud Firestore
      await FirestoreService().saveUser(updated);

      // Actualizar información en Firebase Auth si corresponde
      final fbAuthUser = fb.FirebaseAuth.instance.currentUser;
      if (fbAuthUser != null) {
        if (fbAuthUser.displayName != name) {
          await fbAuthUser.updateDisplayName(name);
        }
        if (photoUrl != null && photoUrl != fbAuthUser.photoURL) {
          await fbAuthUser.updatePhotoURL(photoUrl);
        }
      }

      _isLoading = false;
      notifyListeners();
      return true;
    } catch (e) {
      debugPrint('[AuthProvider] Error al actualizar perfil: $e');
      _errorMessage = 'Error al actualizar perfil: $e';
      _isLoading = false;
      notifyListeners();
      return false;
    }
  }

  /// Upload cedula for verification
  void submitCedulaVerification({
    required String cedulaNumber,
    required String frontImagePath,
    String? backImagePath,
  }) {
    if (_currentUser == null) return;

    final updated = _currentUser!.copyWith(
      cedulaNumber: cedulaNumber,
      cedulaFrontUrl: frontImagePath,
      cedulaBackUrl: backImagePath,
      identityStatus: IdentityStatus.pendiente,
    );

    _updateUserInList(updated);
    _currentUser = updated;
    notifyListeners();
    try {
      FirestoreService().saveUser(updated);
    } catch (e) {
      debugPrint('[AuthProvider] Error al actualizar cédula en Firestore: $e');
    }
  }

  /// Admin approval or rejection of identity
  void resolveIdentityVerification({
    required String userId,
    required bool isApproved,
  }) {
    final index = _allUsers.indexWhere((u) => u.id == userId);
    if (index != -1) {
      final target = _allUsers[index];
      final newStatus =
          isApproved ? IdentityStatus.verificado : IdentityStatus.rechazado;
      final updated = target.copyWith(identityStatus: newStatus);
      _allUsers[index] = updated;

      if (_currentUser?.id == userId) {
        _currentUser = updated;
      }
      notifyListeners();
      try {
        FirestoreService().saveUser(updated);
      } catch (e) {
        debugPrint('[AuthProvider] Error al guardar verificación en Firestore: $e');
      }
    }
  }

  /// Admin suspends or unsuspends account
  void toggleAccountSuspension(String userId, bool suspend) {
    final index = _allUsers.indexWhere((u) => u.id == userId);
    if (index != -1) {
      final updated = _allUsers[index].copyWith(isSuspended: suspend);
      _allUsers[index] = updated;
      if (_currentUser?.id == userId) {
        _currentUser = updated;
      }
      notifyListeners();
      try {
        FirestoreService().saveUser(updated);
      } catch (e) {
        debugPrint('[AuthProvider] Error al suspender usuario en Firestore: $e');
      }
    }
  }

  /// Update worker aggregate rating
  void updateProviderRating(String providerId, double newRatingScore) {
    final index = _allUsers.indexWhere((u) => u.id == providerId);
    if (index != -1) {
      final u = _allUsers[index];
      final newCount = u.reviewsCount + 1;
      final newAverage = ((u.rating * u.reviewsCount) + newRatingScore) / newCount;
      final updated = u.copyWith(
        rating: double.parse(newAverage.toStringAsFixed(1)),
        reviewsCount: newCount,
      );
      _allUsers[index] = updated;
      if (_currentUser?.id == providerId) {
        _currentUser = updated;
      }
      notifyListeners();
      try {
        FirestoreService().saveUser(updated);
      } catch (e) {
        debugPrint('[AuthProvider] Error al guardar rating en Firestore: $e');
      }
    }
  }

  void _updateUserInList(UserModel updated) {
    final index = _allUsers.indexWhere((u) => u.id == updated.id);
    if (index != -1) {
      _allUsers[index] = updated;
    }
  }
}
