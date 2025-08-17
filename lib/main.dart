import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'features/chat/screens/chat_screen.dart';
import 'theme/app_theme.dart';
import 'helpers/go_router_refresh_stream.dart';

// Screens
import 'features/auth/screens/login_screen.dart';
import 'features/home/screens/home_screen.dart';
import 'features/metadata/screens/metadata_screen.dart';
import 'features/account/screens/account_screen.dart';
import 'features/settings/screens/settings_screen.dart';
import 'features/transaction/screens/transaction_screen.dart';  


// Settings controller (defines the providers we watch)
import 'features/settings/controllers/app_settings_controller.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Firebase.initializeApp();

  // Riverpod root
  runApp(const ProviderScope(child: MyApp()));
}

class MyApp extends ConsumerWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // Get current ThemeMode from settings (system / light / dark)
    final themeMode = ref.watch(appThemeModeProvider);

    final router = GoRouter(
      initialLocation: '/',
      refreshListenable: GoRouterRefreshStream(
        FirebaseAuth.instance.authStateChanges(),
      ),
      redirect: (context, state) {
        final user = FirebaseAuth.instance.currentUser;
        final loggingIn = state.matchedLocation == '/';

        if (user == null && !loggingIn) return '/';
        if (user != null && loggingIn) return '/home';
        return null;
      },
      routes: [
        GoRoute(
          path: '/',
          builder: (context, state) => const LoginScreen(),
        ),
        GoRoute(
          path: '/home',
          builder: (context, state) => const HomeScreen(),
        ),
        GoRoute(
          path: '/chat',
          builder: (context, state) => const ChatScreen(),
        ),        
        GoRoute(
          path: '/metadata',
          builder: (context, state) => const MetadataScreen(),
        ),
        GoRoute(
          path: '/account',
          builder: (context, state) => const AccountScreen(),
        ),
        GoRoute(
          path: '/transactions',
          builder: (context, state) => const TransactionScreen(),
        ),
        GoRoute(
          path: '/settings',
          builder: (context, state) => const SettingsScreen(),
        ),
      ],
    );

    return MaterialApp.router(
      title: 'AI Replica App',
      routerConfig: router,
      theme: AppTheme.light(),
      darkTheme: AppTheme.dark(),
      themeMode: themeMode, // ← Riverpod-driven
    );
  }
}
