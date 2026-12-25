import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import 'dart:async';

import '../core/device/push.dart';
import '../features/auth/auth_controller.dart';
import 'data/app_events.dart';
import 'data/app_link.dart';
import 'data/history.dart';
import 'data/records.dart';
import 'kit/kit.dart' show toast;
import 'nav.dart';

/// Opens tapped push notifications: their `sarvamed://` link goes through
/// [resolveAppLink], like a Swara reply's button. A tap before sign-in waits
/// until the person is signed in. Also keeps the push token registered,
/// and the live updates (`/events`) open while the app is in front: a lab
/// report read while the person waits elsewhere brings a banner.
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
  late final AppEventsConnection _events = AppEventsConnection(ref);

  @override
  void initState() {
    super.initState();
    final auth = _auth = ref.read(authStateProvider);
    auth.addListener(_authChanged);
    // Signed in from an earlier launch: make sure the server has this
    // phone's current token.
    if (auth.signedIn) registerPushDevice(ref.read);
    _events.start();
  }

  @override
  void dispose() {
    _auth.removeListener(_authChanged);
    _events.stop();
    super.dispose();
  }

  void _authChanged() {
    _events.refresh();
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
    return ReportReadyBanners(navigatorContext: () => widget.router.routerDelegate.navigatorKey.currentContext, child: widget.child);
  }
}

/// Hears the live updates for lab reports: the report's row in Records
/// changes, and when the person was told "we'll let you know", a banner
/// says it's ready ([showReportReadyBanner]).
class ReportReadyBanners extends ConsumerStatefulWidget {
  const ReportReadyBanners({super.key, required this.child, this.navigatorContext});
  final Widget child;

  /// Where banners go: the app's navigator (this widget sits above it).
  /// Its own context when null.
  final BuildContext? Function()? navigatorContext;

  @override
  ConsumerState<ReportReadyBanners> createState() => _ReportReadyBannersState();
}

class _ReportReadyBannersState extends ConsumerState<ReportReadyBanners> {
  StreamSubscription<AppEvent>? _heard;

  @override
  void initState() {
    super.initState();
    _heard = appEventBus.stream.listen(_onEvent);
  }

  @override
  void dispose() {
    _heard?.cancel();
    super.dispose();
  }

  void _onEvent(AppEvent e) {
    if (e.type != recordAnalysed || !mounted) return;
    ref.invalidate(recordsProvider);
    final member = int.tryParse(e.str('familyMemberId') ?? '');
    if (member != null) ref.invalidate(historyProvider(member));
    final id = e.str('recordId');
    if (id == null || readingScreenWaiting || !awaitedReports.remove(id)) return;
    final ctx = widget.navigatorContext?.call() ?? context;
    if (!ctx.mounted) return;
    showReportReadyBanner(ctx, ref, id, e.str('status'));
  }

  @override
  Widget build(BuildContext context) => widget.child;
}

/// "Your report is ready · View": opens the analysis (or, when it couldn't
/// be read, the record).
void showReportReadyBanner(BuildContext context, WidgetRef ref, String recordId, String? status) {
  final text = switch (status) {
    'done' => 'Your report is ready',
    'unclear' => 'We couldn’t read your report clearly',
    'not_lab_report' => 'Your document is saved in Records',
    _ => 'We couldn’t read your report',
  };
  toast(context, text, action: 'View', onAction: () async {
    final screen = await resolveAppLink(context, ref, link: recordAnalysedLink(recordId, status), type: recordAnalysed);
    if (screen != null && context.mounted) go(context, screen);
  });
}
