import 'package:flutter/cupertino.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../features/auth/auth_controller.dart';
import 'registry.dart';

/// The five tabs and where they live.
const tabRoutes = {'Home': '/home', 'Orders': '/orders', 'FamilyHub': '/family', 'Records': '/records', 'Account': '/account'};

/// Opens a screen by name ("Orders", "MedDetail"). Tabs switch the tab bar
/// (closing anything pushed on top); other screens slide in the iOS way,
/// with swipe-from-the-edge to go back.
void go(BuildContext context, String name) {
  final nav = Navigator.of(context, rootNavigator: true);
  final tab = tabRoutes[name];
  if (tab != null) {
    final router = GoRouter.of(context);
    nav.popUntil((r) => r.isFirst);
    router.go(tab);
    return;
  }
  if (name == 'AnimLogin' || name == 'SignOut') {
    final router = GoRouter.of(context);
    final auth = ProviderScope.containerOf(context).read(authStateProvider);
    nav.popUntil((r) => r.isFirst);
    auth.signOut().then((_) => router.go('/login'));
    return;
  }
  final b = nativeScreens[name];
  if (b == null) {
    assert(false, 'No screen named $name');
    return;
  }
  nav.push(CupertinoPageRoute<void>(settings: RouteSettings(name: 'n:$name'), builder: b));
}

void back(BuildContext context) => Navigator.of(context, rootNavigator: true).maybePop();

/// Moves on to [name] in place of the current screen (a flow step you can't
/// go back to, like a finished payment). Fades rather than slides.
void replace(BuildContext context, String name) {
  final b = nativeScreens[name]!;
  Navigator.of(context, rootNavigator: true).pushReplacement(PageRouteBuilder<void>(
    settings: RouteSettings(name: 'n:$name'),
    transitionDuration: const Duration(milliseconds: 420),
    pageBuilder: (c, _, __) => b(c),
    transitionsBuilder: (_, a, __, child) => FadeTransition(
      opacity: CurvedAnimation(parent: a, curve: Curves.easeOut),
      child: ScaleTransition(
          scale: Tween(begin: 1.03, end: 1.0).animate(CurvedAnimation(parent: a, curve: Curves.easeOutCubic)), child: child),
    ),
  ));
}
