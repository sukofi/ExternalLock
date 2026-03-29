import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../services/auth_service.dart';
import '../screens/splash_screen.dart';
import '../screens/login_screen.dart';
import '../screens/home_screen.dart';
import '../screens/setup_lock_screen.dart';
import '../screens/share_link_screen.dart';
import '../screens/waiting_screen.dart';
import '../screens/locked_screen.dart';
import '../screens/unlock_screen.dart';
import '../screens/permission_setup_screen.dart';

final routerProvider = Provider<GoRouter>((ref) {
  final authState = ref.watch(authStateProvider);

  return GoRouter(
    initialLocation: '/splash',
    redirect: (context, state) {
      final isLoading = authState.isLoading;
      if (isLoading) return '/splash';

      final isLoggedIn = authState.valueOrNull != null;
      final isOnAuthPage = state.matchedLocation == '/login';
      final isOnSplash = state.matchedLocation == '/splash';

      if (isOnSplash) return null;

      if (!isLoggedIn && !isOnAuthPage) return '/login';
      if (isLoggedIn && isOnAuthPage) return '/permissions';

      return null;
    },
    routes: [
      GoRoute(
        path: '/splash',
        builder: (context, state) => const SplashScreen(),
      ),
      GoRoute(
        path: '/login',
        builder: (context, state) => const LoginScreen(),
      ),
      GoRoute(
        path: '/permissions',
        builder: (context, state) => const PermissionSetupScreen(),
      ),
      GoRoute(
        path: '/home',
        builder: (context, state) => const HomeScreen(),
      ),
      GoRoute(
        path: '/setup',
        builder: (context, state) => const SetupLockScreen(),
      ),
      GoRoute(
        path: '/share/:sessionId',
        builder: (context, state) {
          final sessionId = state.pathParameters['sessionId']!;
          final extra = state.extra as Map<String, dynamic>?;
          final shareToken = extra?['shareToken'] as String? ?? '';
          return ShareLinkScreen(
            sessionId: sessionId,
            shareToken: shareToken,
          );
        },
      ),
      GoRoute(
        path: '/waiting/:sessionId',
        builder: (context, state) {
          final sessionId = state.pathParameters['sessionId']!;
          return WaitingScreen(sessionId: sessionId);
        },
      ),
      GoRoute(
        path: '/locked/:sessionId',
        builder: (context, state) {
          final sessionId = state.pathParameters['sessionId']!;
          return LockedScreen(sessionId: sessionId);
        },
      ),
      GoRoute(
        path: '/unlock/:sessionId',
        builder: (context, state) {
          final sessionId = state.pathParameters['sessionId']!;
          return UnlockScreen(sessionId: sessionId);
        },
      ),
    ],
    errorBuilder: (context, state) => Scaffold(
      body: Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Icon(Icons.error_outline, size: 64, color: Colors.red),
            const SizedBox(height: 16),
            Text(
              'ページが見つかりません',
              style: Theme.of(context).textTheme.headlineSmall,
            ),
            const SizedBox(height: 8),
            Text(state.error?.toString() ?? ''),
            const SizedBox(height: 24),
            ElevatedButton(
              onPressed: () => context.go('/home'),
              child: const Text('ホームに戻る'),
            ),
          ],
        ),
      ),
    ),
  );
});
