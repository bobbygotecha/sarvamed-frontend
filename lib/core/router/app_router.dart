import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../native/kit/fading_tabs.dart';
import '../../native/kit/glass_header.dart';
import '../../native/registry.dart';
import '../../native/screens/login.dart';
import '../../features/auth/auth_controller.dart';
import '../../native/screens/splash.dart';
import '../../features/shell/main_shell.dart';

const _protected = ['/home', '/orders', '/family', '/records', '/account'];

/// Pages a person can open before signing in.
const _open = {'Language', 'Privacy'};

final routerProvider = Provider<GoRouter>((ref) {
  final auth = ref.watch(authStateProvider);
  final router = GoRouter(
    initialLocation: '/',
    observers: [glassHeaderObserver],
    refreshListenable: auth,
    redirect: (context, state) {
      final loc = state.matchedLocation;
      final screen = loc.startsWith('/s/') ? loc.substring(3) : null;
      final needsSignIn = _protected.any(loc.startsWith) || (screen != null && !_open.contains(screen));
      if (needsSignIn && !auth.signedIn) return '/login';
      return null;
    },
    routes: [
      GoRoute(path: '/', builder: (_, __) => const SplashScreen()),
      GoRoute(path: '/welcome', redirect: (_, __) => '/login'),
      GoRoute(path: '/login', builder: (_, __) => const LoginScreen()),
      GoRoute(path: '/otp', redirect: (_, __) => '/login'),
      GoRoute(
        path: '/s/:name',
        builder: (c, state) {
          final name = state.pathParameters['name'] ?? '';
          final n = nativeScreens[name];
          return n != null ? n(c) : const SplashScreen();
        },
      ),
      StatefulShellRoute(
        builder: (_, __, shell) => MainShell(navigationShell: shell),
        // Like indexedStack (every tab keeps its place), with a short fade.
        navigatorContainerBuilder: (_, shell, children) => FadingTabs(index: shell.currentIndex, children: children),
        branches: [
          // preload: ready before you first drag the pill onto it.
          StatefulShellBranch(preload: true, routes: [
            GoRoute(path: '/home', builder: (c, __) => _tab(c, 'Home')),
          ]),
          // preload: ready before you first drag the pill onto it.
          StatefulShellBranch(preload: true, routes: [
            GoRoute(path: '/orders', builder: (c, __) => _tab(c, 'Orders')),
          ]),
          // preload: ready before you first drag the pill onto it.
          StatefulShellBranch(preload: true, routes: [
            GoRoute(path: '/family', builder: (c, __) => _tab(c, 'FamilyHub')),
          ]),
          // preload: ready before you first drag the pill onto it.
          StatefulShellBranch(preload: true, routes: [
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

/// A tab root.
Widget _tab(BuildContext context, String name) => nativeScreens[name]!(context);
