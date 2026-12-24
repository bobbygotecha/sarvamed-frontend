import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../core/device/push.dart';
import '../features/auth/auth_controller.dart';
import 'data/app_link.dart';
import 'nav.dart';

/// Opens tapped push notifications: their `sarvamed://` link goes through
/// [resolveAppLink], like a Swara reply's button. A tap before sign-in waits
/// until the person is signed in. Also keeps the push token registered.
class PushLinks extends ConsumerStatefulWidget {
  const PushLinks({super.key, required this.router, required this.child});
  final GoRouter router;
  final Widget child;

  @override
  ConsumerState<PushLinks> createState() => _PushLinksState();
}

class _PushLinksState extends ConsumerState<PushLinks> {
  PushTap? _waiting;
  late final AuthState _auth;

  @override
  void initState() {
    super.initState();
    final auth = _auth = ref.read(authStateProvider);
    auth.addListener(_authChanged);
    // Signed in from an earlier launch: make sure the server has this
    // phone's current token.
    if (auth.signedIn) registerPushDevice(ref.read);
  }

  @override
  void dispose() {
    _auth.removeListener(_authChanged);
    super.dispose();
  }

  void _authChanged() {
    final tap = _waiting;
    if (tap != null && ref.read(authStateProvider).signedIn) {
      _waiting = null;
      _open(tap);
    }
  }

  void _open(PushTap tap) {
    if (!ref.read(authStateProvider).signedIn) {
      _waiting = tap;
      return;
    }
    Future<void> tryOpen([int left = 20]) async {
      final ctx = widget.router.routerDelegate.navigatorKey.currentContext;
      if (ctx == null || !ctx.mounted) {
        if (left > 0) Future.delayed(const Duration(milliseconds: 150), () => tryOpen(left - 1));
        return;
      }
      final screen = await resolveAppLink(ctx, ref, link: tap.link, type: tap.type);
      if (screen != null && ctx.mounted) go(ctx, screen);
    }

    WidgetsBinding.instance.addPostFrameCallback((_) => tryOpen());
  }

  @override
  Widget build(BuildContext context) {
    ref.listen(pushOpenedProvider, (_, next) {
      final tap = next.valueOrNull;
      if (tap != null) _open(tap);
    });
    ref.watch(pushTokenRefreshProvider);
    return widget.child;
  }
}
