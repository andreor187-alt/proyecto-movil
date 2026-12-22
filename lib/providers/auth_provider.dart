import 'dart:async';
import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart' as fb;
import '../core/utils/password_validator.dart';
import '../models/security_event_model.dart';
import '../models/user_model.dart';
import '../services/firestore_service.dart';
import '../services/auth_service.dart';
import '../services/fraud_detection_service.dart';
import '../services/realtime_push_service.dart';

class AuthProvider extends ChangeNotifier {
  final List<UserModel> _allUsers = [];
  UserModel? _currentUser;
  bool _isLoading = false;
  String? _errorMessage;

  StreamSubscription<fb.User?>? _authSub;
  StreamSubscription<List<UserModel>>? _usersSub;

  AuthProvider() {
    _initAuthListener();
    _initFirestoreStream();
  }

  void _initAuthListener() {
    try {
      // Escuchar el estado de autenticación real de Firebase
      _authSub = FirebaseAuthService().authStateChanges.listen((fbUser) async {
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
    } catch (e) {
      debugPrint('[AuthProvider] Firebase Auth aún no inicializado: $e');
    }
  }

  void _initFirestoreStream() {
    try {
      _usersSub = FirestoreService().streamUsers().listen((usersFromDb) {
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
          var effectiveUser = userFromDb;
          // Si una suspensión temporal ya expiró, reactiva automáticamente
          if (effectiveUser.isSuspended && !effectiveUser.isCurrentlySuspended) {
            effectiveUser = effectiveUser.copyWith(
              isSuspended: false,
              clearSuspensionMeta: true,
            );
            try {
              await FirestoreService().saveUser(effectiveUser);
            } catch (_) {}
          }
          if (effectiveUser.isCurrentlySuspended) {
            final reasonPart = (effectiveUser.suspensionReason != null &&
                    effectiveUser.suspensionReason!.trim().isNotEmpty)
                ? ' Motivo: ${effectiveUser.suspensionReason!.trim()}'
                : '';
            _errorMessage =
                'Esta cuenta se encuentra suspendida por la administración de FleaMarket.$reasonPart';
            _isLoading = false;
            notifyListeners();
            return false;
          }
          FraudDetectionService().resetLoginFailures(email);
          _currentUser = effectiveUser;
          final idx = _allUsers.indexWhere((u) => u.id == effectiveUser.id);
          if (idx != -1) {
            _allUsers[idx] = effectiveUser;
          } else {
            _allUsers.add(effectiveUser);
          }
          _captureLoginSecurityMeta(effectiveUser);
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
      if (FraudDetectionService().registerFailedLogin(email)) {
        final fraud = FraudDetectionService();
        fraud.fetchPublicIp().then((ip) {
          FirestoreService()
              .saveSecurityEvent(
                SecurityEventModel(
                  id: 'sec_login_${DateTime.now().millisecondsSinceEpoch}',
                  eventType: SecurityEventType.loginFailed,
                  riskLevel: SecurityRiskLevel.high,
                  userId: email.trim().toLowerCase(),
                  userName: email.trim(),
                  ipAddress: ip,
                  platform: fraud.currentPlatformLabel,
                  details:
                      'Múltiples intentos fallidos consecutivos de inicio de sesión (${e.code}) para $email.',
                  createdAt: DateTime.now(),
                ),
              )
              .catchError((_) {});
        });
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
    final passEval = PasswordStrengthValidator.evaluate(password);
    if (!passEval.isValid) {
      _errorMessage = passEval.errorMessage ??
          'La contraseña debe tener al menos 8 caracteres, mayúscula, minúscula, número y símbolo.';
      notifyListeners();
      return false;
    }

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

  @override
  void dispose() {
    _authSub?.cancel();
    _usersSub?.cancel();
    super.dispose();
  }

  void logout() async {
    _currentUser = null;
    notifyListeners();
    RealtimePushService.cancelOngoingJob();
    try {
      await FirebaseAuthService().signOut();
    } catch (e) {
      debugPrint('[AuthProvider] Error en logout de Firebase: $e');
    }
  }

  /// Autenticación OAuth 2.0 con Google (Android / iOS / Web).
  /// Si es la primera vez que ingresa la cuenta Google, crea automáticamente su perfil en Firestore.
  Future<bool> loginWithGoogle({
    UserRole defaultRole = UserRole.cliente,
  }) async {
    _isLoading = true;
    _errorMessage = null;
    notifyListeners();

    try {
      final credential = await FirebaseAuthService().signInWithGoogle();
      final fbUser = credential?.user;
      if (fbUser == null) {
        _errorMessage = 'Inicio de sesión con Google cancelado.';
        _isLoading = false;
        notifyListeners();
        return false;
      }

      final uid = fbUser.uid;
      final userFromDb = await FirestoreService().getUser(uid);
      if (userFromDb != null) {
        var effectiveUser = userFromDb;
        if (effectiveUser.isSuspended && !effectiveUser.isCurrentlySuspended) {
          effectiveUser = effectiveUser.copyWith(
            isSuspended: false,
            clearSuspensionMeta: true,
          );
          try {
            await FirestoreService().saveUser(effectiveUser);
          } catch (_) {}
        }
        if (effectiveUser.isCurrentlySuspended) {
          final reasonPart = (effectiveUser.suspensionReason != null &&
                  effectiveUser.suspensionReason!.trim().isNotEmpty)
              ? ' Motivo: ${effectiveUser.suspensionReason!.trim()}'
              : '';
          _errorMessage =
              'Esta cuenta se encuentra suspendida por la administración de FleaMarket.$reasonPart';
          _isLoading = false;
          notifyListeners();
          return false;
        }
        _currentUser = effectiveUser;
        _updateUserInList(effectiveUser);
        _captureLoginSecurityMeta(effectiveUser);
      } else {
        final newUser = UserModel(
          id: uid,
          name: (fbUser.displayName != null &&
                  fbUser.displayName!.trim().isNotEmpty)
              ? fbUser.displayName!.trim()
              : (fbUser.email?.split('@').first ?? 'Usuario Google'),
          email: fbUser.email ?? '',
          phone: fbUser.phoneNumber ?? '',
          role: defaultRole,
          photoUrl: fbUser.photoURL,
          createdAt: DateTime.now(),
        );
        await FirestoreService().saveUser(newUser);
        _currentUser = newUser;
        _allUsers.add(newUser);
        _captureLoginSecurityMeta(newUser);
      }

      _isLoading = false;
      notifyListeners();
      return true;
    } on fb.FirebaseAuthException catch (e) {
      debugPrint('[AuthProvider] Google OAuth error: ${e.code} - ${e.message}');
      if (e.code == 'popup-closed-by-user' ||
          e.code == 'canceled' ||
          e.code == 'web-context-canceled') {
        _errorMessage = 'Inicio de sesión con Google cancelado.';
      } else if (e.code == 'operation-not-allowed') {
        _errorMessage =
            'El acceso con Google OAuth debe habilitarse en Firebase Console → Authentication → Métodos de acceso → Google.';
      } else if (e.code == 'account-exists-with-different-credential') {
        _errorMessage =
            'Este correo ya está registrado con correo y contraseña. Ingresa con tu clave habitual.';
      } else if (e.code == 'unauthorized-domain') {
        _errorMessage =
            'Dominio no autorizado en Firebase Auth. Agrégalo en Authentication → Configuración → Dominios autorizados.';
      } else {
        _errorMessage = e.message ?? 'Error al autenticar con Google.';
      }
      _isLoading = false;
      notifyListeners();
      return false;
    } catch (e) {
      debugPrint('[AuthProvider] Error general en Google OAuth: $e');
      _errorMessage = 'No se pudo completar el acceso con Google. Verifica tu conexión.';
      _isLoading = false;
      notifyListeners();
      return false;
    }
  }

  /// Cambia la contraseña actual validando las reglas estrictas de contraseña segura.
  Future<bool> changePassword({
    required String currentPassword,
    required String newPassword,
  }) async {
    final passEval = PasswordStrengthValidator.evaluate(newPassword);
    if (!passEval.isValid) {
      _errorMessage = passEval.errorMessage ?? 'La nueva contraseña no es suficientemente segura.';
      notifyListeners();
      return false;
    }

    _isLoading = true;
    _errorMessage = null;
    notifyListeners();

    try {
      await FirebaseAuthService().changePassword(
        currentPassword: currentPassword,
        newPassword: newPassword,
      );
      _isLoading = false;
      notifyListeners();
      return true;
    } on fb.FirebaseAuthException catch (e) {
      if (e.code == 'wrong-password' || e.code == 'invalid-credential') {
        _errorMessage = 'La contraseña actual ingresada no es correcta.';
      } else if (e.code == 'weak-password') {
        _errorMessage = 'La nueva contraseña es muy débil según Firebase Auth.';
      } else if (e.code == 'requires-recent-login') {
        _errorMessage = 'Por seguridad, vuelve a iniciar sesión antes de cambiar tu contraseña.';
      } else {
        _errorMessage = e.message ?? 'No se pudo cambiar la contraseña.';
      }
      _isLoading = false;
      notifyListeners();
      return false;
    } catch (e) {
      _errorMessage = 'Error de conexión al actualizar la contraseña.';
      _isLoading = false;
      notifyListeners();
      return false;
    }
  }

  /// Envía un correo de recuperación de contraseña en español con Firebase Authentication
  Future<bool> sendPasswordReset(String email) async {
    final cleanEmail = email.trim();
    if (cleanEmail.isEmpty ||
        !RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(cleanEmail)) {
      _errorMessage = 'Ingresa un correo electrónico con formato válido.';
      notifyListeners();
      return false;
    }

    _isLoading = true;
    _errorMessage = null;
    notifyListeners();

    try {
      await FirebaseAuthService().sendPasswordResetEmail(email: cleanEmail);
      _isLoading = false;
      notifyListeners();
      return true;
    } on fb.FirebaseAuthException catch (e) {
      debugPrint('[AuthProvider] Password reset error: ${e.code} - ${e.message}');
      if (e.code == 'user-not-found') {
        _errorMessage = 'No existe una cuenta registrada con este correo electrónico.';
      } else if (e.code == 'invalid-email' || e.code == 'missing-email') {
        _errorMessage = 'El formato del correo electrónico no es válido.';
      } else if (e.code == 'too-many-requests') {
        _errorMessage =
            'Demasiadas solicitudes seguidas. Espera unos minutos antes de volver a solicitar el correo.';
      } else if (e.code == 'network-request-failed') {
        _errorMessage = 'Sin conexión a internet. Verifica tu red e inténtalo de nuevo.';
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
        if (photoUrl != null &&
            photoUrl.startsWith('http') &&
            photoUrl != fbAuthUser.photoURL) {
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

  /// Upload cedula for verification (con cédula cifrada en Firestore + huella SHA-256)
  Future<bool> submitCedulaVerification({
    required String cedulaNumber,
    required String frontImagePath,
    String? backImagePath,
    String? imageSha256,
  }) async {
    if (_currentUser == null) return false;

    final updated = _currentUser!.copyWith(
      cedulaNumber: cedulaNumber,
      cedulaFrontUrl: frontImagePath,
      cedulaBackUrl: backImagePath,
      cedulaImageSha256: imageSha256,
      identityStatus: IdentityStatus.pendiente,
    );

    _updateUserInList(updated);
    _currentUser = updated;
    notifyListeners();
    try {
      await FirestoreService().saveUser(updated);
      return true;
    } catch (e) {
      debugPrint('[AuthProvider] Error al actualizar cédula en Firestore: $e');
      _errorMessage = 'No se pudo guardar en Firestore: $e';
      notifyListeners();
      return false;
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

  /// Registra la IP pública de acceso sin bloquear el login y detecta multi-cuentas por IP.
  Future<void> _captureLoginSecurityMeta(UserModel user) async {
    try {
      final fraud = FraudDetectionService();
      final ip = await fraud.fetchPublicIp();
      final updated = user.copyWith(
        lastIpAddress: ip,
        lastLoginAt: DateTime.now(),
      );
      final idx = _allUsers.indexWhere((u) => u.id == user.id);
      if (idx != -1) _allUsers[idx] = updated;
      if (_currentUser?.id == user.id) _currentUser = updated;
      await FirestoreService().updateUserSecurityMeta(
        userId: user.id,
        ipAddress: ip,
      );

      final sharing = fraud.findUsersSharingIp(ip, _allUsers);
      if (sharing.length >= 3) {
        final evt = SecurityEventModel(
          id: 'sec_ip_${DateTime.now().millisecondsSinceEpoch}',
          eventType: SecurityEventType.multiAccountIp,
          riskLevel: SecurityRiskLevel.medium,
          userId: user.id,
          userName: user.name,
          ipAddress: ip,
          platform: fraud.currentPlatformLabel,
          details:
              '${sharing.length} cuentas distintas (${sharing.map((u) => u.name).take(4).join(", ")}) operan desde la IP $ip.',
          createdAt: DateTime.now(),
        );
        await FirestoreService().saveSecurityEvent(evt);
      }
    } catch (e) {
      debugPrint('[AuthProvider] Aviso al registrar metadatos de IP: $e');
    }
  }

  /// Admin suspends or unsuspends account (with optional reason & duration)
  void toggleAccountSuspension(
    String userId,
    bool suspend, {
    String? reason,
    Duration? duration,
  }) {
    final index = _allUsers.indexWhere((u) => u.id == userId);
    if (index != -1) {
      final updated = suspend
          ? _allUsers[index].copyWith(
              isSuspended: true,
              suspensionReason: (reason != null && reason.trim().isNotEmpty)
                  ? reason.trim()
                  : 'Suspensión preventiva por revisión administrativa.',
              suspendedUntil:
                  duration != null ? DateTime.now().add(duration) : null,
            )
          : _allUsers[index].copyWith(
              isSuspended: false,
              clearSuspensionMeta: true,
            );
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

  /// Permite a un administrador asignar o cambiar el rol de otro usuario
  /// registrado (`cliente`, `prestador` o `admin`) sin editar Firestore manualmente.
  /// Bloquea el cambio del propio rol activo para evitar bloqueos accidentales.
  bool updateUserRole(String userId, UserRole newRole) {
    if (userId.isEmpty || _currentUser?.id == userId) {
      return false;
    }
    final index = _allUsers.indexWhere((u) => u.id == userId);
    if (index == -1) return false;

    final current = _allUsers[index];
    if (current.role == newRole) return false;

    final updated = current.copyWith(role: newRole);
    _allUsers[index] = updated;
    notifyListeners();
    try {
      unawaited(
        FirestoreService().saveUser(updated).catchError((Object e) {
          debugPrint('[AuthProvider] Error al actualizar rol en Firestore: $e');
        }),
      );
    } catch (e) {
      debugPrint('[AuthProvider] Error al actualizar rol en Firestore: $e');
    }
    return true;
  }

  /// Carga usuarios en memoria únicamente para pruebas unitarias.
  @visibleForTesting
  void seedUsersForTest(List<UserModel> users, {UserModel? currentUser}) {
    _allUsers
      ..clear()
      ..addAll(users);
    if (currentUser != null) {
      _currentUser = currentUser;
    }
    notifyListeners();
  }

  /// Update worker aggregate rating (usa promedio exacto si se pasan las reseñas reales)
  void updateProviderRating(
    String providerId,
    double newRatingScore, {
    double? exactAverage,
    int? exactCount,
  }) {
    final index = _allUsers.indexWhere((u) => u.id == providerId);
    if (index != -1) {
      final u = _allUsers[index];
      final newCount = exactCount ?? (u.reviewsCount + 1);
      final newAverage = exactAverage ??
          (((u.rating * u.reviewsCount) + newRatingScore) / newCount);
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

  /// Agrega una foto de trabajo terminado a la galería del portafolio del prestador (máx. 6).
  Future<bool> addPortfolioPhoto(String imageUrl) async {
    if (_currentUser == null) return false;
    final current = List<String>.from(_currentUser!.portfolioUrls);
    if (current.length >= 6) return false;
    current.add(imageUrl);
    final updated = _currentUser!.copyWith(portfolioUrls: current);
    _currentUser = updated;
    _updateUserInList(updated);
    notifyListeners();
    try {
      await FirestoreService().saveUser(updated);
    } catch (e) {
      debugPrint('[AuthProvider] Error guardando galería en Firestore: $e');
    }
    return true;
  }

  /// Elimina una foto de la galería del portafolio del prestador.
  Future<void> removePortfolioPhoto(String imageUrl) async {
    if (_currentUser == null) return;
    final current = List<String>.from(_currentUser!.portfolioUrls)
      ..remove(imageUrl);
    final updated = _currentUser!.copyWith(portfolioUrls: current);
    _currentUser = updated;
    _updateUserInList(updated);
    notifyListeners();
    try {
      await FirestoreService().saveUser(updated);
    } catch (e) {
      debugPrint('[AuthProvider] Error eliminando foto de galería: $e');
    }
  }

  /// Agrega o quita una oferta de los favoritos de la cuenta actual y persiste en Firestore (`users/{userId}`).
  Future<bool> toggleFavoriteOffer(String offerId) async {
    if (_currentUser == null) return false;
    final current = List<String>.from(_currentUser!.favoriteOfferIds);
    final bool isNowFavorite;
    if (current.contains(offerId)) {
      current.remove(offerId);
      isNowFavorite = false;
    } else {
      current.add(offerId);
      isNowFavorite = true;
    }
    final updated = _currentUser!.copyWith(favoriteOfferIds: current);
    _currentUser = updated;
    _updateUserInList(updated);
    notifyListeners();
    try {
      await FirestoreService().saveUser(updated);
    } catch (e) {
      debugPrint('[AuthProvider] Error guardando favoritos en Firestore: $e');
    }
    return isNowFavorite;
  }
}
