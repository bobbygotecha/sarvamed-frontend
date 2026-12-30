import 'dart:async';

import 'package:flutter/cupertino.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/providers.dart';
import '../../native/kit/kit.dart';
import '../order_alert.dart';
import '../partner_providers.dart';
import '../push.dart';
import 'delivery_screen.dart';
import 'rider_api.dart';
import 'rider_links.dart';
import 'rider_location.dart';
import 'rider_offer.dart';
import 'rider_outbox.dart';
import 'rider_providers.dart';
import 'rider_sheets.dart';
import 'rider_theme.dart';
import 'rider_ui.dart';

export 'rider_menu.dart' show RiderMenuItem, riderMenuItems, riderMenuButton, showRiderMenu;
export 'rider_theme.dart' show RiderAppearance;

/// Signs the rider out, from the Partner shell's header: asks first, goes off
/// duty (waiting at most 8 s for the server), stops sharing the position for
/// good, then [partnerSignOut] (this phone stops getting pushes, then the
/// session ends).
Future<void> riderSignOut(BuildContext context, WidgetRef ref) async {
  final duty = ref.read(riderDutyProvider);
  if (duty.signingOut) return;
  final ok = await confirm(
    context,
    'Sign out?',
    duty.carrying > 0 ? 'You still have deliveries to finish. They stay assigned to you.' : 'You’ll go off duty and stop getting deliveries.',
    ok: 'Sign out',
    destructive: true,
  );
  if (!ok || duty.signingOut || !context.mounted) return;
  duty.signingOut = true;
  duty.tracker?.stopForSignOut();
  if (duty.online) {
    try {
      await ref.read(riderApiProvider).setAvailable(false).timeout(const Duration(seconds: 8));
      duty.online = false;
    } catch (_) {}
  }
  if (!context.mounted) return;
  await partnerSignOut(ref);
}

/// The rider's Deliveries tab in the SarvaMed Partner app: the Available
/// switch, today's totals in brief, offers and the deliveries assigned to
/// them. A page body: the Partner shell gives it the title, the glass header
/// and the footer tabs; it scrolls under them like the customer app's tab
/// pages (it keeps the shell's top and bottom padding clear).
///
/// Push: a tapped notification ([pushOpenedOrderProvider]) opens its
/// delivery, or brings its offer up here; a push while the app is open
/// ([partnerPushMessagesProvider]) reloads the list at once, and a new offer
/// rings ([orderAlertProvider]: sound and vibration, no second notification).
class RiderHome extends ConsumerStatefulWidget {
  const RiderHome({super.key});

  @override
  ConsumerState<RiderHome> createState() => _RiderHomeState();
}

class _RiderHomeState extends ConsumerState<RiderHome> with WidgetsBindingObserver {
  late final RiderLocationTracker _tracker;
  late final RiderDuty _duty;
  late final RiderOutbox _outbox;
  bool? _online;
  bool _switching = false;
  Timer? _poll;

  /// Offers that ran out or were answered here, hidden until the list reloads without them.
  final Set<String> _gone = {};
  String? _accepting;

  /// Offers already rung for (null until the first list came: no ring then).
  Set<String>? _offersSeen;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    final api = ref.read(riderApiProvider);
    _tracker = RiderLocationTracker(
      source: ref.read(riderLocationSourceProvider),
      send: api.sendLocation,
      interval: ref.read(riderLocationIntervalProvider),
    );
    // A new home is a new session: riderSignOut stops this tracker.
    _duty = ref.read(riderDutyProvider)
      ..tracker = _tracker
      ..signingOut = false;
    // Something marked offline got through: the lists change.
    _outbox = ref.read(riderOutboxProvider)
      ..onSent = _refresh
      ..addListener(_onOutbox);
    // Live events bring new offers at once; this slow look is the backup.
    _poll = Timer.periodic(ref.read(riderPollIntervalProvider), (_) {
      if (mounted) ref.invalidate(riderJobsProvider);
    });
    // A notification tapped before this screen was up (it opened the app).
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final pending = ref.read(pushOpenedOrderProvider);
      if (pending != null) unawaited(_openFromPush(pending));
    });
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _poll?.cancel();
    if (_outbox.onSent == _refresh) _outbox.onSent = null;
    _outbox.removeListener(_onOutbox);
    if (identical(_duty.tracker, _tracker)) _duty.tracker = null;
    _tracker.dispose();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _refresh();
      unawaited(_tracker.retry()); // back from Settings
      if (_outbox.waiting.isNotEmpty) unawaited(_outbox.flush());
    }
  }

  void _onOutbox() {
    if (mounted) setState(() {});
  }

  void _refresh() {
    ref.invalidate(riderJobsProvider);
    ref.invalidate(riderTodayProvider);
    ref.invalidate(riderRecentProvider);
  }

  Future<void> _setOnline(bool v) async {
    if (_switching) return;
    final before = _online;
    setState(() {
      _online = v;
      _switching = true;
    });
    try {
      await ref.read(riderApiProvider).setAvailable(v);
      if (!mounted) return;
      toast(context, v ? 'You’re available for deliveries' : 'You’re off duty');
      _refresh();
      if (v) unawaited(_batteryTipOnce());
    } catch (e) {
      if (!mounted) return;
      setState(() => _online = before);
      toast(context, riderErrorText(e));
    } finally {
      if (mounted) setState(() => _switching = false);
    }
  }

  /// Android may stop the app in the background to save battery; say once
  /// how to allow it.
  Future<void> _batteryTipOnce() async {
    if (defaultTargetPlatform != TargetPlatform.android) return;
    final store = ref.read(keyValueStoreProvider);
    if (store.getString(kRiderBatteryTipKey) != null) return;
    await store.setString(kRiderBatteryTipKey, '1');
    if (!mounted) return;
    await showBatteryTip(context);
  }

  Future<void> _accept(RiderJob job) async {
    if (_accepting != null) return;
    setState(() => _accepting = job.id);
    try {
      await ref.read(riderApiProvider).accept(job.id);
      if (!mounted) return;
      toast(context, 'Delivery accepted. Go to the pharmacy.');
    } catch (e) {
      if (!mounted) return;
      toast(context, riderErrorText(e));
    } finally {
      if (mounted) {
        setState(() => _accepting = null);
        _refresh();
      }
    }
  }

  Future<void> _decline(RiderJob job) async {
    final answer = await askDeclineReason(context);
    if (answer == null || !mounted) return;
    try {
      await ref.read(riderApiProvider).decline(job.id, answer.$1, note: answer.$2);
      if (!mounted) return;
      setState(() => _gone.add(job.id));
      toast(context, 'Delivery declined');
    } catch (e) {
      if (!mounted) return;
      toast(context, riderErrorText(e));
    }
    _refresh();
  }

  void _expired(RiderJob job) {
    if (!mounted || _gone.contains(job.id)) return;
    setState(() => _gone.add(job.id));
    toast(context, 'The offer ran out of time');
    _refresh();
  }

  /// A tapped notification: its delivery opens; its offer shows at the top
  /// of the list (offers come first).
  Future<void> _openFromPush(String id) async {
    ref.read(pushOpenedOrderProvider.notifier).state = null;
    // Over the shell: the delivery opens as a full page (footer hidden).
    Navigator.of(context, rootNavigator: true).popUntil((r) => r.isFirst);
    ref.invalidate(riderJobsProvider);
    List<RiderJob> jobs;
    try {
      jobs = await ref.read(riderJobsProvider.future);
    } catch (_) {
      return; // the list shows the error and a retry
    }
    if (!mounted) return;
    RiderJob? job;
    for (final j in jobs) {
      if (j.id == id) job = j;
    }
    if (job == null) {
      toast(context, 'This delivery is no longer open.');
      return;
    }
    if (job.isOffer) {
      setState(() => _gone.remove(id));
      return;
    }
    if (job.stage != RiderStage.done) await _open(job);
  }

  /// Rings for offers that were not in the list before (never on the first
  /// load: a tapped notification has rung already).
  void _ringForNewOffers(List<RiderJob> jobs) {
    final offers = {for (final j in jobs) if (j.isOffer) j.id};
    final seen = _offersSeen;
    _offersSeen = {...?seen, ...offers};
    if (seen == null) return;
    final fresh = [for (final j in jobs) if (j.isOffer && !seen.contains(j.id)) j];
    if (fresh.isEmpty) return;
    final j = fresh.first;
    unawaited(ref.read(orderAlertProvider).ring(
          title: tr('New delivery'),
          body: [j.storeName, j.drop.area].where((s) => s.isNotEmpty).join(' · '),
        ));
  }

  Future<void> _navigate(RiderJob job) async {
    final ok = await startNavigation(ref.read(riderLinksProvider), job.nextStop);
    if (!ok && mounted) toast(context, 'Couldn’t open Maps on this phone.');
  }

  Future<void> _open(RiderJob job) async {
    await Navigator.of(context, rootNavigator: true).push(CupertinoPageRoute<void>(builder: (_) => DeliveryScreen(job: job, tracker: _tracker)));
    if (mounted) _refresh();
  }

  @override
  Widget build(BuildContext context) {
    // A live update about any order: look again.
    ref.listen(partnerEventsProvider, (_, next) {
      if (next.hasValue) _refresh();
    });
    // A push while the app is open (a new offer, a change): look again now.
    ref.listen(partnerPushMessagesProvider, (_, next) {
      if (next.hasValue) _refresh();
    });
    ref.listen(pushOpenedOrderProvider, (_, id) {
      if (id != null) unawaited(_openFromPush(id));
    });
    ref.listen(riderJobsProvider, (_, next) {
      final jobs = next.valueOrNull;
      if (jobs != null && !next.isLoading) _ringForNewOffers(jobs);
    });
    final jobs = ref.watch(riderJobsProvider);
    final today = ref.watch(riderTodayProvider);
    // Marked offline: shown as they will be once sent.
    final outbox = ref.watch(riderOutboxProvider);
    final now = ref.watch(clockProvider);
    // The switch starts from what the server says.
    if (_online == null && today.hasValue) _online = today.requireValue.online;
    final online = _online ?? false;
    final all = (jobs.valueOrNull ?? const <RiderJob>[]).where((j) => !_gone.contains(j.id)).map(outbox.overlay).toList();
    // Accepted and not yet delivered: the customer follows the bike.
    final carrying = all.where((j) => j.isMine).length;
    final waiting = {for (final a in outbox.waiting) a.orderId};
    _duty
      ..online = online
      ..carrying = carrying;
    if (!_duty.signingOut) unawaited(_tracker.update(available: online, onDelivery: carrying > 0));
    final sharing = riderSharesLocation(available: online, carrying: carrying > 0);
    final offers = all.where((j) => j.isOffer).length;

    return RiderAppearance(
        child: RiderTextScale(
      child: NScreen(
        // Clear of the shell's glass footer, as the customer's tab pages are.
        extraBottom: 96,
        onRefresh: () async {
          _refresh();
          if (outbox.waiting.isNotEmpty) unawaited(outbox.flush());
          await ref.read(riderJobsProvider.future).catchError((_) => const <RiderJob>[]);
        },
        slivers: [
          box(_AvailableCard(online: online, busy: _switching, onChanged: _setOnline), t: 8),
          box(const RiderOfflineBanner()),
          box(
            ValueListenableBuilder<RiderLocationAccess>(
              valueListenable: _tracker.access,
              builder: (_, a, __) => a == RiderLocationAccess.granted || !sharing
                  ? const SizedBox()
                  : LocationOffBanner(access: a, onOpen: () => ref.read(riderLocationSourceProvider).openSettings(a)),
            ),
          ),
          box(_TodayStrip(today: today), t: 12),
          box(
            Label(
              'YOUR DELIVERIES',
              trailing: all.isEmpty
                  ? null
                  : T(offers > 0 ? (offers == 1 ? '1 new' : '$offers new') : '${all.length}', size: 13, w: 800, color: offers > 0 ? kSapphire : kSub),
            ),
            t: 24,
          ),
          ...asyncSlivers<List<RiderJob>>(
            jobs,
            onRetry: _refresh,
            skeletons: 2,
            top: 12,
            data: (_) => all.isEmpty
                ? [box(_Empty(online: online), t: 12)]
                : [
                    for (final j in all)
                      box(
                        ValueListenableBuilder<RiderFix?>(
                          valueListenable: _tracker.last,
                          builder: (_, fix, __) => j.isOffer
                              ? OfferCard(
                                  key: ValueKey('offer-${j.id}'),
                                  job: j,
                                  now: now,
                                  away: awayText(fix, j.store),
                                  busy: _accepting == j.id,
                                  onAccept: () => _accept(j),
                                  onDecline: () => _decline(j),
                                  onExpired: () => _expired(j),
                                )
                              : _JobCard(
                                  key: ValueKey('job-${j.id}'),
                                  job: j,
                                  fix: fix,
                                  waiting: waiting.contains(j.id),
                                  onTap: () => _open(j),
                                  onNavigate: () => _navigate(j),
                                ),
                        ),
                        t: 12,
                      ),
                  ],
          ),
        ],
      ),
    ));
  }
}

/// The Available switch: one big card (the whole card toggles it).
class _AvailableCard extends StatelessWidget {
  const _AvailableCard({required this.online, required this.busy, required this.onChanged});
  final bool online;
  final bool busy;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) => Semantics(
        // The whole card is one big switch for TalkBack.
        container: true,
        toggled: online,
        enabled: !busy,
        label: tr('Available'),
        onTap: busy ? null : () => onChanged(!online),
        excludeSemantics: true,
        child: Tap(
          scale: 0.98,
          onTap: busy ? null : () => onChanged(!online),
          child: Card2(
            color: online ? kGreenTint : Colors.white,
            shadow: online ? const [] : cardShadow,
            padding: const EdgeInsets.fromLTRB(16, 16, 14, 16),
            child: Row(children: [
              Stack(clipBehavior: Clip.none, children: [
                RiderTile(online ? Icons.two_wheeler_rounded : Icons.bedtime_rounded, tone: online ? Tone.white : Tone.neutral, size: 48),
                Positioned(
                  right: -2,
                  top: -2,
                  child: Container(
                    width: 14,
                    height: 14,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: online ? kLive : kFaint,
                      border: Border.all(color: online ? kGreenTint : Colors.white, width: 2.5),
                    ),
                  ),
                ),
              ]),
              const SizedBox(width: 14),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  T(online ? 'Available' : 'Off duty', size: 20, w: 800, ls: -0.02, color: online ? kGreen : kInk),
                  const SizedBox(height: 2),
                  T(online ? 'Pharmacies near you can give you deliveries' : 'Switch on to get deliveries', size: 14, color: kSub, lh: 1.35),
                ]),
              ),
              const SizedBox(width: 8),
              Transform.scale(
                scale: 1.2,
                child: NSwitch(value: online, onChanged: busy ? (_) {} : onChanged),
              ),
            ]),
          ),
        ),
      );
}

/// Today in brief (the Today tab has the rest).
class _TodayStrip extends StatelessWidget {
  const _TodayStrip({required this.today});
  final AsyncValue<RiderTotals> today;

  @override
  Widget build(BuildContext context) {
    final t = today.valueOrNull ?? const RiderTotals();
    final failed = today.hasError && !today.hasValue;
    return Card2(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 16),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        const Label('TODAY'),
        const SizedBox(height: 10),
        if (failed)
          const T('Couldn’t load today’s totals. Pull down to try again.', size: 14, color: kSub, lh: 1.35)
        else
          IntrinsicHeight(
            child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Expanded(child: StatBox(value: '${t.deliveriesDone}', label: 'Delivered')),
              const _Divider(),
              Expanded(child: StatBox(value: rupees(t.cashCollected), label: 'Cash collected')),
              const _Divider(),
              Expanded(child: StatBox(value: rupees(t.cashToHandOver), label: 'To hand over', color: t.cashToHandOverOrders > 0 ? kAmber : kInk)),
            ]),
          ),
      ]),
    );
  }
}

class _Divider extends StatelessWidget {
  const _Divider();

  @override
  Widget build(BuildContext context) => Container(width: 1, color: kLine, margin: const EdgeInsets.symmetric(horizontal: 12));
}

class _Empty extends StatelessWidget {
  const _Empty({required this.online});
  final bool online;

  @override
  Widget build(BuildContext context) => RiderEmpty(
        icon: online ? Icons.two_wheeler_rounded : Icons.bedtime_rounded,
        tone: online ? Tone.blue : Tone.neutral,
        title: online ? 'No deliveries right now' : 'You’re off duty',
        body: online ? 'A pharmacy near you will assign you one. Keep the app open.' : 'Switch on Available when you’re ready to ride.',
      );
}

/// One of my deliveries, drawn like the customer's order cards: the stage,
/// the store and the drop, then the money and the distance.
class _JobCard extends StatelessWidget {
  const _JobCard({super.key, required this.job, required this.fix, required this.onTap, required this.onNavigate, this.waiting = false});
  final RiderJob job;
  final RiderFix? fix;
  final VoidCallback onTap;

  /// "Start navigation" to the next stop.
  final VoidCallback onNavigate;

  /// Marked without internet; not sent yet.
  final bool waiting;

  @override
  Widget build(BuildContext context) {
    final toStore = job.stage != RiderStage.onTheWay;
    final away = awayText(fix, toStore ? job.store : job.drop);
    return Tap(
      scale: 0.98,
      onTap: onTap,
      child: Card2(
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Row(children: [
            RiderTile(stageIcon(job.stage), tone: stageTone(job.stage)),
            const SizedBox(width: 12),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                T(job.storeName.isEmpty ? 'Pharmacy' : job.storeName, size: 15, w: 700, ellipsis: true),
                T('${job.shortId} · ${itemsText(job.itemCount)}', size: 13, color: kSub, ellipsis: true),
              ]),
            ),
            const SizedBox(width: 8),
            if (waiting)
              const RiderTag('Not sent yet', bg: kAmberTint, fg: kAmber, size: 13, h: 28)
            else if (job.proofRejectedNote != null && job.stage == RiderStage.onTheWay)
              const RiderTag('Photo not accepted', bg: kRedTint, fg: kRed, size: 13, h: 28)
            else
              StagePill(job.stage),
          ]),
          const SizedBox(height: 14),
          _Leg(
            icon: Icons.storefront_rounded,
            title: job.storeName.isEmpty ? 'Pharmacy' : job.storeName,
            sub: [job.store.area, job.store.pincode].where((s) => s.isNotEmpty).join(' · '),
            next: toStore,
          ),
          Padding(
            padding: const EdgeInsets.only(left: 15),
            child: Align(alignment: Alignment.centerLeft, child: Container(width: 2, height: 12, color: kBorder)),
          ),
          _Leg(
            icon: Icons.home_rounded,
            title: job.customerName.isEmpty ? 'Customer' : job.customerName,
            sub: [job.drop.area, job.drop.pincode].where((s) => s.isNotEmpty).join(' · '),
            next: !toStore,
          ),
          Container(height: 1, color: kLine, margin: const EdgeInsets.symmetric(vertical: 14)),
          Row(children: [
            Expanded(
              child: Wrap(spacing: 8, runSpacing: 8, crossAxisAlignment: WrapCrossAlignment.center, children: [
                if (job.collectsCash)
                  RiderTag('Collect ${rupees(job.amountToCollect)}', bg: kAmberTint, fg: kAmber, size: 14, h: 30)
                else
                  const RiderTag('Paid online', bg: kGreenTint, fg: kGreen, size: 14, h: 30),
                if (away != null) T(away, size: 14, w: 700, color: kSapphire),
              ]),
            ),
            const Icon(Icons.chevron_right_rounded, size: 24, color: kFaint),
          ]),
          if (job.stage != RiderStage.done) ...[
            const SizedBox(height: 12),
            BigAction(icon: Icons.navigation_rounded, label: 'Start navigation', onTap: onNavigate),
          ],
        ]),
      ),
    );
  }
}

/// A stop on the way: the next one stands out, the other is dimmed.
class _Leg extends StatelessWidget {
  const _Leg({required this.icon, required this.title, required this.sub, required this.next});
  final IconData icon;
  final String title;
  final String sub;
  final bool next;

  @override
  Widget build(BuildContext context) => Opacity(
        opacity: next ? 1 : 0.55,
        child: Row(children: [
          Container(
            width: 32,
            height: 32,
            decoration: BoxDecoration(shape: BoxShape.circle, color: next ? kSapphire : kBlueTint),
            child: Icon(icon, size: 17, color: next ? Colors.white : kSapphire),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              T(title, size: 15, w: 700, ellipsis: true),
              if (sub.isNotEmpty) T(sub, size: 13, color: kSub, maxLines: 2),
            ]),
          ),
        ]),
      );
}
