import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../dc/dc_screen.dart';
import '../../native/registry.dart';
import '../../native/screens/login.dart';
import '../../features/auth/auth_controller.dart';
import '../../features/auth/entry_screens.dart';
import '../../features/shell/main_shell.dart';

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
      GoRoute(path: '/', builder: (_, __) => const SplashGate()),
      GoRoute(path: '/welcome', redirect: (_, __) => '/login'),
      GoRoute(path: '/login', builder: (_, __) => const LoginScreen()),
      GoRoute(path: '/otp', redirect: (_, __) => '/login'),
      GoRoute(
        path: '/s/:name',
        builder: (c, state) {
          final name = state.pathParameters['name'] ?? '';
          final n = nativeScreens[name];
          return n != null ? n(c) : DcScreen(name: name);
        },
      ),
      StatefulShellRoute.indexedStack(
        builder: (_, __, shell) => MainShell(navigationShell: shell),
        branches: [
          StatefulShellBranch(routes: [
            GoRoute(path: '/home', builder: (c, __) => _tab(c, 'Home')),
          ]),
          StatefulShellBranch(routes: [
            GoRoute(path: '/orders', builder: (c, __) => _tab(c, 'Orders')),
          ]),
          StatefulShellBranch(routes: [
            GoRoute(path: '/family', builder: (c, __) => _tab(c, 'FamilyHub')),
          ]),
          StatefulShellBranch(routes: [
            GoRoute(path: '/records', builder: (c, __) => _tab(c, 'Records')),
          ]),
          StatefulShellBranch(routes: [
            GoRoute(path: '/account', builder: (c, __) => _tab(c, 'Account')),
          ]),
        ],
      ),
    ],
  );
  ref.onDispose(router.dispose);
  return router;
});

/// A tab root: the native screen when it has been rebuilt, else the design.
Widget _tab(BuildContext context, String name) {
  final n = nativeScreens[name];
  return n != null ? n(context) : DcScreen(name: name, tab: true);
}
