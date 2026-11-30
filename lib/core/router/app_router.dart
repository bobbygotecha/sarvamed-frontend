import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../dc/dc_screen.dart';
import '../../features/auth/auth_controller.dart';
import '../../features/auth/entry_screens.dart';
import '../../features/home/home_screen.dart';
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
      GoRoute(path: '/login', builder: (_, __) => const LoginGate()),
      GoRoute(
        path: '/otp',
        pageBuilder: (_, state) => CustomTransitionPage<void>(
          key: state.pageKey,
          child: const OtpGate(),
          transitionDuration: const Duration(milliseconds: 420),
          reverseTransitionDuration: const Duration(milliseconds: 320),
          // the walkthrough above stays put; the sheet glides up into place
          transitionsBuilder: (_, anim, __, child) {
            final c = CurvedAnimation(parent: anim, curve: const Cubic(.2, .8, .2, 1));
            return FadeTransition(
              opacity: c,
              child: SlideTransition(
                position: Tween<Offset>(begin: const Offset(0, 0.06), end: Offset.zero).animate(c),
                child: child,
              ),
            );
          },
        ),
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
