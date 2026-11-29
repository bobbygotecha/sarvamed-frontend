import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../features/auth/auth_controller.dart';
import '../../features/auth/login_screen.dart';
import '../../features/auth/otp_screen.dart';
import '../../features/home/home_screen.dart';
import '../../features/onboarding/walkthrough_screen.dart';
import '../../features/shell/account_tab.dart';
import '../../features/shell/main_shell.dart';
import '../../features/shell/placeholder_tab.dart';
import '../../features/splash/splash_screen.dart';
import '../widgets/swara.dart';

const _protected = ['/home', '/orders', '/family', '/records', '/account'];

final routerProvider = Provider<GoRouter>((ref) {
  final auth = ref.watch(authStateProvider);
  final router = GoRouter(
    initialLocation: '/',
    refreshListenable: auth,
    redirect: (context, state) {
      final loc = state.matchedLocation;
      final needsSignIn = _protected.any(loc.startsWith);
      if (needsSignIn && !auth.signedIn) return '/login';
      return null;
    },
    routes: [
      GoRoute(path: '/', builder: (_, __) => const SplashScreen()),
      GoRoute(path: '/welcome', builder: (_, __) => const WalkthroughScreen()),
      GoRoute(path: '/login', builder: (_, __) => const LoginScreen()),
      GoRoute(
        path: '/otp',
        builder: (_, state) => OtpScreen(mobile: state.extra as String? ?? ''),
      ),
      StatefulShellRoute.indexedStack(
        builder: (_, __, shell) => MainShell(navigationShell: shell),
        branches: [
          StatefulShellBranch(routes: [
            GoRoute(path: '/home', builder: (_, __) => const HomeScreen()),
          ]),
          StatefulShellBranch(routes: [
            GoRoute(
              path: '/orders',
              builder: (_, __) => const PlaceholderTab(
                title: 'Orders',
                message: 'Your medicine orders will show up here.',
              ),
            ),
          ]),
          StatefulShellBranch(routes: [
            GoRoute(
              path: '/family',
              builder: (_, __) => const PlaceholderTab(
                title: 'Family',
                message: 'Add the people you care for.',
                mood: SwaraMood.happy,
              ),
            ),
          ]),
          StatefulShellBranch(routes: [
            GoRoute(
              path: '/records',
              builder: (_, __) => const PlaceholderTab(
                title: 'Records',
                message: 'Prescriptions and lab reports will be kept here.',
              ),
            ),
          ]),
          StatefulShellBranch(routes: [
            GoRoute(path: '/account', builder: (_, __) => const AccountTab()),
          ]),
        ],
      ),
    ],
  );
  ref.onDispose(router.dispose);
  return router;
});
