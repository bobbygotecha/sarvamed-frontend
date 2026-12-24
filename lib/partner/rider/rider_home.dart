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
import 'rider_location.dart';
import 'rider_offer.dart';
import 'rider_providers.dart';
import 'rider_sheets.dart';
import 'rider_ui.dart';
import 'today_screen.dart';

/// The rider's home in the SarvaMed Partner app: the Available switch, today's
/// totals and the deliveries assigned to them. The partner shell shows it
/// for the partner role; it needs nothing passed in.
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
  bool? _online;
  bool _switching = false;
  Timer? _poll;

  /// Offers that ran out or were answered here, hidden until the list reloads without them.
  final Set<String> _gone = {};
  String? _accepting;

  /// Offers already rung for (null until the first list came: no ring then).
  Set<String>? _offersSeen;
  bool _signingOut = false;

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
    _tracker.dispose();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _refresh();
      unawaited(_tracker.retry()); // back from Settings
    }
  }

  void _refresh() {
    ref.invalidate(riderJobsProvider);
    ref.invalidate(riderTodayProvider);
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
    Navigator.of(context).popUntil((r) => r.isFirst);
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

  Future<void> _open(RiderJob job) async {
    await Navigator.of(context).push(CupertinoPageRoute<void>(builder: (_) => DeliveryScreen(job: job, tracker: _tracker)));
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
    final now = ref.watch(clockProvider);
    // The switch starts from what the server says.
    if (_online == null && today.hasValue) _online = today.requireValue.online;
    final online = _online ?? false;
    final all = (jobs.valueOrNull ?? const <RiderJob>[]).where((j) => !_gone.contains(j.id)).toList();
    // Accepted and not yet delivered: the customer follows the bike.
    final carrying = all.any((j) => j.isMine);
    if (!_signingOut) unawaited(_tracker.update(available: online, onDelivery: carrying));
    final sharing = riderSharesLocation(available: online, carrying: carrying);

    return RiderTextScale(
        child: NScreen(
      onRefresh: () async {
        _refresh();
        await ref.read(riderJobsProvider.future).catchError((_) => const <RiderJob>[]);
      },
      header: TopBar(
        title: 'Deliveries',
        back: false,
        actions: [RiderIconButton(icon: Icons.logout_rounded, label: 'Sign out', onTap: _signOut)],
      ),
      headerHeight: 60,
      slivers: [
        box(_AvailableCard(online: online, busy: _switching, onChanged: _setOnline), t: 8),
        box(
          ValueListenableBuilder<RiderLocationAccess>(
            valueListenable: _tracker.access,
            builder: (_, a, __) => a == RiderLocationAccess.granted || !sharing
                ? const SizedBox()
                : LocationOffBanner(access: a, onOpen: () => ref.read(riderLocationSourceProvider).openSettings(a)),
          ),
        ),
        box(_TodayStrip(today: today, onTap: _openToday), t: 12),
        box(Label('Your deliveries', trailing: all.isEmpty ? null : T('${all.length}', size: 13, w: 800, color: kSub)), t: 24, b: 10),
        ...asyncSlivers<List<RiderJob>>(
          jobs,
          onRetry: _refresh,
          skeletons: 2,
          top: 0,
          data: (_) => all.isEmpty
              ? [box(_Empty(online: online))]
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
                            : _JobCard(job: j, fix: fix, onTap: () => _open(j)),
                      ),
                      b: 12,
                    ),
                ],
        ),
      ],
    ));
  }

  /// Off duty, location stopped, then [partnerSignOut] (this phone stops
  /// getting pushes, then the session ends).
  Future<void> _signOut() async {
    final ok = await confirm(
      context,
      'Sign out?',
      mineCount > 0 ? 'You still have deliveries to finish. They stay assigned to you.' : 'You’ll go off duty and stop getting deliveries.',
      ok: 'Sign out',
      destructive: true,
    );
    if (!ok || !mounted || _signingOut) return;
    setState(() => _signingOut = true);
    _tracker.stopForSignOut();
    if (_online ?? false) {
      try {
        await ref.read(riderApiProvider).setAvailable(false).timeout(const Duration(seconds: 8));
      } catch (_) {}
    }
    if (!mounted) return;
    await partnerSignOut(ref);
  }

  int get mineCount => (ref.read(riderJobsProvider).valueOrNull ?? const <RiderJob>[]).where((j) => j.isMine).length;

  void _openToday() => Navigator.of(context).push(CupertinoPageRoute<void>(builder: (_) => const TodayScreen()));
}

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
        onTap: busy ? null : () => onChanged(!online),
        child: Card2(
          color: online ? kGreenTint : Colors.white,
          padding: const EdgeInsets.fromLTRB(20, 18, 16, 18),
          child: Row(children: [
            Container(
              width: 14,
              height: 14,
              decoration: BoxDecoration(shape: BoxShape.circle, color: online ? kLive : kFaint),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                T(online ? 'Available' : 'Off duty', size: 22, w: 800, color: online ? kGreen : kInk),
                const SizedBox(height: 2),
                T(online ? 'Pharmacies near you can give you deliveries' : 'Switch on to get deliveries', size: 14, color: kSub, lh: 1.35),
              ]),
            ),
            Transform.scale(
              scale: 1.25,
              child: NSwitch(value: online, onChanged: busy ? (_) {} : onChanged),
            ),
          ]),
        ),
      ),
      );
}

class _TodayStrip extends StatelessWidget {
  const _TodayStrip({required this.today, required this.onTap});
  final AsyncValue<RiderToday> today;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final t = today.valueOrNull ?? const RiderToday();
    final failed = today.hasError && !today.hasValue;
    return Tap(
      onTap: onTap,
      child: Card2(
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          const Row(children: [
            Expanded(child: Label('Today')),
            Flexible(child: T('Today and history', size: 13, w: 700, color: kSapphire, ellipsis: true)),
            Icon(Icons.chevron_right_rounded, size: 20, color: kSapphire),
          ]),
          const SizedBox(height: 12),
          if (failed)
            const T('Couldn’t load today’s totals. Pull down to try again.', size: 14, color: kSub, lh: 1.35)
          else
            Row(children: [
              Expanded(child: StatBox(value: '${t.deliveriesDone}', label: 'Delivered')),
              Expanded(child: StatBox(value: rupees(t.cashCollected), label: 'Cash collected')),
              Expanded(child: StatBox(value: rupees(t.cashToHandOver), label: 'To hand over', color: t.cashToHandOverOrders > 0 ? kAmber : kInk)),
            ]),
        ]),
      ),
    );
  }
}

class _Empty extends StatelessWidget {
  const _Empty({required this.online});
  final bool online;

  @override
  Widget build(BuildContext context) => Card2(
        padding: const EdgeInsets.fromLTRB(20, 28, 20, 28),
        child: Column(children: [
          Icon(online ? Icons.two_wheeler : Icons.bedtime_outlined, size: 40, color: kFaint),
          const SizedBox(height: 10),
          T(online ? 'No deliveries right now' : 'You’re off duty', size: 17, w: 800, align: TextAlign.center),
          const SizedBox(height: 4),
          T(online ? 'A pharmacy near you will assign you one. Keep the app open.' : 'Switch on Available when you’re ready to ride.',
              size: 14, color: kSub, align: TextAlign.center, lh: 1.4),
        ]),
      );
}

class _JobCard extends StatelessWidget {
  const _JobCard({required this.job, required this.fix, required this.onTap});
  final RiderJob job;
  final RiderFix? fix;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final toStore = job.stage != RiderStage.onTheWay;
    final away = awayText(fix, toStore ? job.store : job.drop);
    return Tap(
      onTap: onTap,
      child: Card2(
        padding: const EdgeInsets.all(18),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Wrap(alignment: WrapAlignment.spaceBetween, crossAxisAlignment: WrapCrossAlignment.center, spacing: 8, runSpacing: 6, children: [
            StagePill(job.stage),
            T(job.shortId, size: 13, w: 700, color: kMuted),
          ]),
          const SizedBox(height: 12),
          _Leg(
            icon: Icons.storefront_rounded,
            title: job.storeName.isEmpty ? 'Pharmacy' : job.storeName,
            sub: job.store.text,
            dim: !toStore,
          ),
          const SizedBox(height: 10),
          _Leg(
            icon: Icons.home_rounded,
            title: job.customerName.isEmpty ? 'Customer' : job.customerName,
            sub: [job.drop.area, job.drop.pincode].where((s) => s.isNotEmpty).join(' · '),
            dim: toStore,
          ),
          const SizedBox(height: 14),
          Wrap(spacing: 8, runSpacing: 8, crossAxisAlignment: WrapCrossAlignment.center, children: [
            if (job.collectsCash)
              RiderTag('Collect ${rupees(job.amountToCollect)}', bg: kAmberTint, fg: kAmber, size: 14, h: 30)
            else
              const RiderTag('Paid online', bg: kGreenTint, fg: kGreen, size: 14, h: 30),
            RiderTag(itemsText(job.itemCount), bg: kLine, fg: kSub, size: 14, h: 30),
            if (away != null) T(away, size: 14, w: 700, color: kSapphire),
          ]),
        ]),
      ),
    );
  }
}

class _Leg extends StatelessWidget {
  const _Leg({required this.icon, required this.title, required this.sub, required this.dim});
  final IconData icon;
  final String title;
  final String sub;
  final bool dim;

  @override
  Widget build(BuildContext context) => Opacity(
        opacity: dim ? 0.55 : 1,
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Container(
            width: 36,
            height: 36,
            decoration: BoxDecoration(color: kBlueTint, borderRadius: BorderRadius.circular(11)),
            child: Icon(icon, size: 20, color: kSapphire),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              T(title, size: 16, w: 800, ellipsis: true),
              if (sub.isNotEmpty) T(sub, size: 13, color: kSub, maxLines: 2),
            ]),
          ),
        ]),
      );
}
