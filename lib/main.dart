import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:firebase_core/firebase_core.dart';
import 'firebase_options.dart';
import 'services/firestore_service.dart';
import 'core/constants/app_constants.dart';
import 'core/theme/app_theme.dart';
import 'models/user_model.dart';
import 'providers/auth_provider.dart';
import 'providers/categories_provider.dart';
import 'providers/offers_provider.dart';
import 'providers/orders_provider.dart';
import 'providers/admin_provider.dart';
import 'providers/notifications_provider.dart';
import 'services/location_service.dart';
import 'screens/auth/login_screen.dart';
import 'screens/client/client_main_screen.dart';
import 'screens/provider/provider_main_screen.dart';
import 'screens/admin/admin_main_screen.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();

  try {
    await Firebase.initializeApp(
      options: DefaultFirebaseOptions.currentPlatform,
    );
    debugPrint('[Firebase] Inicializado con éxito en FleaMarket Riobamba.');

    // Auto-sembrar datos iniciales en Firestore si la base de datos está vacía (Categorías y Ofertas de Riobamba)
    final catProv = CategoriesProvider();
    final offersProv = OffersProvider();
    
    // Ejecutar en segundo plano para no demorar el arranque visual
    FirestoreService().seedInitialDataIfEmpty(
      defaultCategories: catProv.categories,
      defaultOffers: offersProv.allOffers,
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
        ChangeNotifierProvider(create: (_) => OffersProvider()),
        ChangeNotifierProvider(create: (_) => OrdersProvider()),
        ChangeNotifierProvider(create: (_) => AdminProvider()),
        ChangeNotifierProvider(create: (_) => NotificationsProvider()),
        ChangeNotifierProvider(create: (_) => LocationService()),
      ],
      child: MaterialApp(
        title: AppConstants.appName,
        theme: AppTheme.lightTheme,
        debugShowCheckedModeBanner: false,
        home: const AuthWrapper(),
      ),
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
