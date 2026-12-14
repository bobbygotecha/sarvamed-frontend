import 'dart:async';
import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:home_widget/home_widget.dart';
import 'package:order_activity/order_activity.dart';
import 'package:quick_actions/quick_actions.dart';

import '../../native/data/doses.dart';
import '../../native/data/emergency.dart';
import '../../native/data/family.dart';
import '../../native/data/orders.dart';
import '../../native/nav.dart';
import '../providers.dart';
import '../reporting.dart';
import 'reminders.dart';
import '../i18n.dart';

/// The words the iOS widgets and Live Activity show; written to the shared
/// group in the app's language so they match the app.
const widgetLabels = [
  'Everyone’s doses are done for today',
  'Doses done',
  'Next dose · {0}',
  '{0} of {1} taken today',
  'done',
  '{0} left',
  'Arriving {0}',
  'Being prepared',
  'For {0}',
  'Upload a prescription to order',
  'EMERGENCY',
  'Turn on the lock-screen widget in SarvaMed’s Emergency card',
  '{0} · for {1}',
];

/// Keeps the phone's own surfaces in step with the app: home-screen and
/// lock-screen widgets, Siri answers (both read the same shared snapshot),
/// and the long-press quick actions on the app icon. Opens the right screen
/// when one of them is tapped.
class DeviceSync extends ConsumerStatefulWidget {
  const DeviceSync({super.key, required this.router, required this.child});
  final GoRouter router;
  final Widget child;

  /// Only the real app on iOS turns this on.
  static bool enabled = false;
  static const group = 'group.com.sarvamed.sarvamed';

  @override
  ConsumerState<DeviceSync> createState() => _DeviceSyncState();
}

class _DeviceSyncState extends ConsumerState<DeviceSync> with WidgetsBindingObserver {
  final _subs = <ProviderSubscription<Object?>>[];
  StreamSubscription<Uri?>? _clicks;
  StreamSubscription<(int, String)>? _doseActions;
  Timer? _debounce;
  String? _liveOrder;

  @override
  void initState() {
    super.initState();
    if (!DeviceSync.enabled) return;
    WidgetsBinding.instance.addObserver(this);
    _start();
  }

  Future<void> _start() async {
    try {
      await HomeWidget.setAppGroupId(DeviceSync.group);
      const quick = QuickActions();
      await quick.initialize((type) => _open(type));
      await _shortcuts();
      // A new language redraws the quick actions and widgets in it.
      appLang.addListener(_languageChanged);
      _clicks = HomeWidget.widgetClicked.listen(_openUri);
      // "Taken" or "Snooze" pressed on a dose reminder.
      _doseActions = Reminders.actions.listen(_doseAction);
      _openUri(await HomeWidget.initiallyLaunchedFromHomeWidget());
      await _pending();
    } catch (e, s) {
      reportError(e, s, 'device sync');
    }
    _subs
      ..add(ref.listenManual(dosesProvider, (_, __) => _schedule(), fireImmediately: true))
      ..add(ref.listenManual(ordersProvider, (_, __) => _schedule(), fireImmediately: true))
      ..add(ref.listenManual(familyProvider, (_, __) => _schedule(), fireImmediately: true))
      ..add(ref.listenManual(lockScreenEmergencyProvider, (_, __) => _schedule(), fireImmediately: true));
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) _pending();
  }

  /// A Siri shortcut that opens the app leaves the screen to show here.
  Future<void> _pending() async {
    final screen = await HomeWidget.getWidgetData<String>('openScreen');
    if (screen != null && screen.isNotEmpty) {
      await HomeWidget.saveWidgetData<String>('openScreen', null);
      _open(screen);
    }
  }

  Future<void> _doseAction((int, String) a) async {
    final (id, what) = a;
    try {
      final list = await ref.read(dosesProvider.future);
      final d = list.where((x) => x.id == id).firstOrNull;
      if (d == null || d.done) return;
      // Snoozing from the notification already set the next ring.
      if (what == 'snooze') {
        await ref.read(apiClientProvider).send('POST', '/doses/$id/snooze', body: {'minutes': 10});
        ref.invalidate(dosesProvider);
      } else {
        await ref.read(dosesProvider.notifier).act(d, what);
      }
      HapticFeedback.mediumImpact();
    } catch (e, s) {
      reportError(e, s, 'dose reminder action'); // i18n: keep
    }
  }

  void _openUri(Uri? uri) {
    if (uri == null) return;
    final screen = switch (uri.pathSegments.lastOrNull) { 'doses' => 'DoseTracker', 'order' => 'RxTrack', 'emergency' => 'EmergencyCard', _ => null };
    if (screen != null) _open(screen);
  }

  void _open(String screen) {
    void tryOpen([int left = 20]) {
      final ctx = widget.router.routerDelegate.navigatorKey.currentContext;
      if (ctx == null || !ctx.mounted) {
        if (left > 0) Future.delayed(const Duration(milliseconds: 150), () => tryOpen(left - 1));
        return;
      }
      go(ctx, screen);
    }

    WidgetsBinding.instance.addPostFrameCallback((_) => tryOpen());
  }

  void _schedule() {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 400), _push);
  }

  /// Writes what the widgets and Siri show, then asks iOS to redraw.
  Future<void> _push() async {
    try {
      final doses = ref.read(dosesProvider).valueOrNull;
      final family = ref.read(familyProvider).valueOrNull ?? const <Member>[];
      final orders = ref.read(ordersProvider).valueOrNull;
      final emergency = ref.read(lockScreenEmergencyProvider);
      if (doses == null && emergency == null) return;
      final list = doses ?? const <Dose>[];
      String who(int id) => tr(family.where((m) => m.id == id).firstOrNull?.short ?? 'Someone');
      final waiting = list.where((d) => !d.done).toList()..sort((a, b) => a.at.compareTo(b.at));
      final next = waiting.firstOrNull;
      final ids = <int>{for (final d in list) d.memberId};
      final active = orders?.active;
      final snap = {
        'next': next == null ? null : {'who': who(next.memberId), 'name': next.name, 'time': next.time, 'at': next.at.toIso8601String()},
        'taken': list.where((d) => d.status == 'taken').length,
        'total': list.length,
        'people': [
          for (final id in ids)
            {
              'who': who(id),
              'left': list.where((d) => d.memberId == id && !d.done).length,
              'total': list.where((d) => d.memberId == id).length,
            }
        ],
        'order': active == null
            ? null
            : {
                'status': tr(active.status == 'out_for_delivery' ? 'On the way' : 'Being packed'),
                'eta': active.status == 'out_for_delivery' ? '7:30 PM' : null,
                'who': tr(orderFor(active)),
              },
        'emergency': emergency == null ? null : {...emergency, 'allergies': tr('${emergency['allergies']}')},
      };
      // The active order also shows as a Live Activity.
      if (active != null) {
        _liveOrder = active.id;
        final onTheWay = active.status == 'out_for_delivery';
        await OrderActivity.show(
          orderId: active.id,
          who: tr(orderFor(active)),
          status: tr(onTheWay ? 'On the way' : 'Being packed'),
          eta: onTheWay ? '7:30 PM' : null,
          progress: onTheWay ? 0.62 : 0.2,
        );
      } else if (_liveOrder != null && orders != null) {
        _liveOrder = null;
        await OrderActivity.end(delivered: true);
      }
      await HomeWidget.saveWidgetData<String>('snapshot', jsonEncode(snap));
      await HomeWidget.saveWidgetData<String>('labels', jsonEncode({for (final en in widgetLabels) en: tr(en)}));
      await HomeWidget.updateWidget(iOSName: 'SarvaMedWidget');
      await HomeWidget.updateWidget(iOSName: 'SarvaMedOrderWidget');
      await HomeWidget.updateWidget(iOSName: 'SarvaMedEmergencyWidget');
    } catch (e, s) {
      reportError(e, s, 'widgets');
    }
  }

  Future<void> _shortcuts() => const QuickActions().setShortcutItems([
        ShortcutItem(type: 'DoseTracker', localizedTitle: tr('Today’s doses')),
        ShortcutItem(type: 'RxUpload', localizedTitle: tr('Upload prescription')),
        ShortcutItem(type: 'RxTrack', localizedTitle: tr('Track order')),
        ShortcutItem(type: 'Search', localizedTitle: tr('Search medicines')),
      ]);

  void _languageChanged() {
    _shortcuts().ignore();
    _schedule();
  }

  @override
  void dispose() {
    appLang.removeListener(_languageChanged);
    WidgetsBinding.instance.removeObserver(this);
    for (final s in _subs) {
      s.close();
    }
    _clicks?.cancel();
    _doseActions?.cancel();
    _debounce?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
