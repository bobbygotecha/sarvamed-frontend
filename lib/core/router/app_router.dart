import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../dc/dc_screen.dart';
import '../../features/auth/auth_controller.dart';
import '../../features/auth/login_screen.dart';
import '../../features/auth/otp_screen.dart';
import '../../features/home/home_screen.dart';
import '../../features/onboarding/walkthrough_screen.dart';
import '../../features/shell/main_shell.dart';
import '../../features/splash/splash_screen.dart';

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
      GoRoute(
        path: '/s/:name',
        builder: (_, state) => DcScreen(name: state.pathParameters['name'] ?? ''),
      ),
      StatefulShellRoute.indexedStack(
        builder: (_, __, shell) => MainShell(navigationShell: shell),
        branches: [
          StatefulShellBranch(routes: [
            GoRoute(path: '/home', builder: (_, __) => const HomeScreen()),
          ]),
          StatefulShellBranch(routes: [
            GoRoute(path: '/orders', builder: (_, __) => const DcScreen(name: 'Orders', tab: true)),
          ]),
          StatefulShellBranch(routes: [
            GoRoute(path: '/family', builder: (_, __) => const DcScreen(name: 'FamilyHub', tab: true)),
          ]),
          StatefulShellBranch(routes: [
            GoRoute(path: '/records', builder: (_, __) => const DcScreen(name: 'Records', tab: true)),
          ]),
          StatefulShellBranch(routes: [
            GoRoute(path: '/account', builder: (_, __) => const DcScreen(name: 'Account', tab: true)),
          ]),
        ],
      ),
    ],
  );
  ref.onDispose(router.dispose);
  return router;
});
