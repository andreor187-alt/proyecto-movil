import 'dart:async';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:firebase_app_check/firebase_app_check.dart';
import 'package:firebase_core/firebase_core.dart';
import 'firebase_options.dart';
import 'services/fcm_push_service.dart';
import 'services/firestore_service.dart';
import 'core/constants/app_constants.dart';
import 'core/theme/app_theme.dart';
import 'models/user_model.dart';
import 'providers/auth_provider.dart';
import 'providers/categories_provider.dart';
import 'providers/offers_provider.dart';
import 'providers/orders_provider.dart';
import 'providers/job_requests_provider.dart';
import 'providers/admin_provider.dart';
import 'providers/notifications_provider.dart';
import 'providers/theme_provider.dart';
import 'services/location_service.dart';
import 'screens/auth/login_screen.dart';
import 'screens/client/client_main_screen.dart';
import 'screens/provider/provider_main_screen.dart';
import 'screens/admin/admin_main_screen.dart';
import 'screens/common/onboarding_screen.dart';
import 'screens/common/splash_screen.dart';
import 'screens/common/suspended_account_screen.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // Limita la caché de imágenes decodificadas en RAM para evitar picos de memoria en Android
  PaintingBinding.instance.imageCache.maximumSize = 80;
  PaintingBinding.instance.imageCache.maximumSizeBytes = 60 << 20; // 60 MB

  try {
    await Firebase.initializeApp(
      options: DefaultFirebaseOptions.currentPlatform,
    );
    FcmPushService.registerBackgroundHandler();
    debugPrint('[Firebase] Inicializado con éxito en FleaMarket Riobamba.');

    // Caché local acotada de Firestore (40 MB) para arranques instantáneos y menor consumo de datos
    try {
      FirebaseFirestore.instanceFor(
        app: Firebase.app(),
        databaseId: 'default',
      ).settings = const Settings(
        persistenceEnabled: true,
        cacheSizeBytes: 40 * 1024 * 1024,
      );
    } catch (_) {}

    // Activa Firebase App Check en segundo plano sin bloquear el primer frame del Splash.
    // En compilaciones debug usa proveedor de depuración; en APK release usa Play Integrity
    // para evitar el error "Too many attempts" de tokens debug no registrados en otros teléfonos.
    unawaited(
      FirebaseAppCheck.instance
          .activate(
            androidProvider: kDebugMode
                ? AndroidProvider.debug
                : AndroidProvider.playIntegrity,
            appleProvider: kDebugMode
                ? AppleProvider.debug
                : AppleProvider.deviceCheck,
            webProvider: ReCaptchaV3Provider('recaptcha-v3-debug-mode'),
          )
          .then((_) => debugPrint('[Firebase App Check] Activado correctamente.'))
          .catchError((Object e) =>
              debugPrint('[Firebase App Check] Aviso de activación: $e')),
    );

    // Sembrar datos iniciales sin abrir streams duplicados de Firestore
    final seedCats = CategoriesProvider(listenToFirestore: false).categories;
    final seedOffers = OffersProvider(listenToFirestore: false).allOffers;

    unawaited(
      FirestoreService().seedInitialDataIfEmpty(
        defaultCategories: seedCats,
        defaultOffers: seedOffers,
      ),
    );
  } catch (e) {
    debugPrint('[Firebase] Aviso de inicialización: $e');
  }

  runApp(const FleaMarketApp());
}

class FleaMarketApp extends StatelessWidget {
  const FleaMarketApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MultiProvider(
      providers: [
        ChangeNotifierProvider(create: (_) => AuthProvider()),
        ChangeNotifierProvider(create: (_) => CategoriesProvider()),
        ChangeNotifierProxyProvider<AuthProvider, OffersProvider>(
          create: (_) => OffersProvider(),
          update: (_, auth, offers) {
            final prov = offers ?? OffersProvider();
            prov.syncFavoritesForUser(
              auth.currentUser?.favoriteOfferIds ?? const [],
              userId: auth.currentUser?.id,
            );
            return prov;
          },
        ),
        ChangeNotifierProvider(create: (_) => OrdersProvider()),
        ChangeNotifierProvider(create: (_) => JobRequestsProvider()),
        ChangeNotifierProvider(create: (_) => AdminProvider()),
        ChangeNotifierProvider(create: (_) => NotificationsProvider()),
        ChangeNotifierProvider(create: (_) => LocationService()),
        ChangeNotifierProvider(create: (_) => ThemeProvider()),
      ],
      child: Consumer<ThemeProvider>(
        builder: (context, themeProv, _) {
          return MaterialApp(
            title: AppConstants.appName,
            theme: AppTheme.lightTheme,
            darkTheme: AppTheme.darkTheme,
            themeMode: themeProv.themeMode,
            debugShowCheckedModeBanner: false,
            home: const _AppStartupGate(),
          );
        },
      ),
    );
  }
}

class _AppStartupGate extends StatefulWidget {
  const _AppStartupGate();

  @override
  State<_AppStartupGate> createState() => _AppStartupGateState();
}

class _AppStartupGateState extends State<_AppStartupGate> {
  bool _showSplash = true;

  @override
  Widget build(BuildContext context) {
    final themeProv = Provider.of<ThemeProvider>(context);

    Widget nextScreen;
    if (_showSplash) {
      nextScreen = SplashScreen(
        key: const ValueKey('splash'),
        onFinished: () {
          if (mounted) {
            setState(() => _showSplash = false);
          }
        },
      );
    } else if (!themeProv.hasSeenOnboarding) {
      nextScreen = OnboardingScreen(
        key: const ValueKey('onboarding'),
        onComplete: () => themeProv.completeOnboarding(),
      );
    } else {
      nextScreen = const AuthWrapper(key: ValueKey('auth'));
    }

    return AnimatedSwitcher(
      duration: const Duration(milliseconds: 420),
      switchInCurve: Curves.easeOut,
      switchOutCurve: Curves.easeIn,
      child: nextScreen,
    );
  }
}

class AuthWrapper extends StatelessWidget {
  const AuthWrapper({super.key});

  @override
  Widget build(BuildContext context) {
    final auth = Provider.of<AuthProvider>(context);
    final user = auth.currentUser;

    if (user == null) {
      return const LoginScreen();
    }

    // Si el usuario se encuentra suspendido, bloquear acceso a la app
    if (user.isCurrentlySuspended) {
      return const SuspendedAccountScreen();
    }

    switch (user.role) {
      case UserRole.admin:
        return const AdminMainScreen();
      case UserRole.prestador:
        return const ProviderMainScreen();
      case UserRole.cliente:
        return const ClientMainScreen();
    }
  }
}
