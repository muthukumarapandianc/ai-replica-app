// lib/routing/app_router.dart
import 'dart:async'; // ⬅️ Needed for StreamSubscription
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:firebase_auth/firebase_auth.dart';

import '../../features/auth/screens/login_screen.dart';
import '../../features/auth/screens/signup_screen.dart';
import '../../features/home/screens/home_screen.dart';

final goRouterProvider = Provider<GoRouter>((ref) {
  final auth = FirebaseAuth.instance;

  return GoRouter(
    initialLocation: '/login',
    debugLogDiagnostics: true,
    refreshListenable: GoRouterAuthNotifier(auth),
    redirect: (context, state) {
      final user = auth.currentUser;
      final isLoggingIn = state.matchedLocation == '/login';
      final isSigningUp = state.matchedLocation == '/signup';

      debugPrint('[Router] user = $user, location = ${state.matchedLocation}');

      if (user == null && !isLoggingIn && !isSigningUp) {
        return '/login';
      } else if (user != null && (isLoggingIn || isSigningUp)) {
        return '/home';
      }
      return null;
    },
    routes: [
      GoRoute(
        path: '/login',
        builder: (context, state) => const LoginScreen(),
      ),
      GoRoute(
        path: '/signup',
        builder: (context, state) => const SignupScreen(),
      ),
      GoRoute(
        path: '/home',
        builder: (context, state) => const HomeScreen(),
      ),
    ],
  );
});

/// ✅ Notifier to refresh router on auth state change
class GoRouterAuthNotifier extends ChangeNotifier {
  late final Stream<User?> _authStream;
  late final StreamSubscription<User?> _sub;

  GoRouterAuthNotifier(FirebaseAuth auth) {
    _authStream = auth.authStateChanges();
    _sub = _authStream.listen((_) => notifyListeners());
  }

  @override
  void dispose() {
    _sub.cancel();
    super.dispose();
  }
}
