import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../native/kit/kit.dart';
import '../partner_providers.dart';
import 'rider_api.dart';
import 'rider_issue_sheets.dart';
import 'rider_links.dart';
import 'rider_location.dart';
import 'rider_outbox.dart';
import 'rider_providers.dart';
import 'rider_sheets.dart';
import 'rider_theme.dart';
import 'rider_ui.dart';

/// One delivery: where to pick it up, where to drop it, and the one action
/// that comes next (Picked up, then Delivered, or Can't deliver). "Start
/// navigation" hands the next stop to Maps; calls go through SarvaMed. No
/// medicine names here. Without internet the marked step is kept and sent
/// later ([RiderOutbox]); the page runs ahead and says so.
class DeliveryScreen extends ConsumerStatefulWidget {
  const DeliveryScreen({super.key, required this.job, this.tracker});
  final RiderJob job;

  /// For the distance to the next stop.
  final RiderLocationTracker? tracker;

  @override
  ConsumerState<DeliveryScreen> createState() => _DeliveryScreenState();
}

class _DeliveryScreenState extends ConsumerState<DeliveryScreen> {
  late RiderJob _job = widget.job;
  String? _error;
  bool _calling = false;

  late final RiderOutbox _outbox;
  int _waiting = 0;

  @override
  void initState() {
    super.initState();
    _outbox = ref.read(riderOutboxProvider)..addListener(_onOutbox);
    _waiting = _waitingHere();
  }

  @override
  void dispose() {
    _outbox.removeListener(_onOutbox);
    super.dispose();
  }

  int _waitingHere() => _outbox.forOrder(_job.id).where((a) => a.problem == null).length;

  /// Something of this delivery was sent (or refused): show it as the server has it.
  void _onOutbox() {
    final n = _waitingHere();
    if (n < _waiting) unawaited(_reload());
    _waiting = n;
  }

  Future<void> _reload() async {
    try {
      final j = await ref.read(riderApiProvider).job(_job.id);
      if (!mounted) return;
      setState(() {
        _job = j;
        _error = null;
      });
    } catch (e) {
      if (mounted) setState(() => _error = riderErrorText(e));
    }
  }

  void _clearProblems() {
    for (final a in _outbox.forOrder(_job.id)) {
      if (a.problem != null) _outbox.dismiss(a);
    }
  }

  Future<void> _pickUp() async {
    _clearProblems();
    final r = await askSealCode(context, _outbox, _job);
    if (r == null || !mounted) return;
    if (r.queued) {
      toast(context, 'Saved. Will send when you’re back online.');
      return;
    }
    if (r.job != null) setState(() => _job = r.job!);
    toast(context, 'Picked up. Ride safe!');
  }

  Future<void> _deliver() async {
    _clearProblems();
    final r = await askDeliveryCode(context, _outbox, _outbox.overlay(_job));
    if (r == null || !mounted) return;
    if (r.noCode) return _proof();
    _finish(r, 'Delivered. Well done!');
  }

  Future<void> _proof() async {
    final r = await askProof(context, _outbox.overlay(_job));
    if (r == null || !mounted) return;
    _finish(r, 'Sent for approval. You’re free for the next delivery.');
  }

  Future<void> _cantDeliver() async {
    _clearProblems();
    final r = await askCantDeliver(context, _outbox.overlay(_job));
    if (r == null || !mounted) return;
    _finish(r, 'Noted. Take the bag back to the pharmacy.');
  }

  void _finish(RiderSent r, String done) {
    toast(context, r.queued ? 'Saved. Will send when you’re back online.' : done);
    Navigator.of(context).maybePop();
  }

  Future<void> _navigate(RiderPlace to) async {
    final ok = await startNavigation(ref.read(riderLinksProvider), to);
    if (!ok && mounted) toast(context, 'Couldn’t open Maps on this phone.');
  }

  /// A call through SarvaMed ([to] customer or store). Not set up on the
  /// server: the store's own number is dialled, and Call customer hides.
  Future<void> _call(String to) async {
    if (_calling) return;
    final links = ref.read(riderLinksProvider);
    setState(() => _calling = true);
    try {
      if (!ref.read(riderCallingOffProvider)) {
        try {
          final route = await ref.read(riderApiProvider).call(_job.id, to);
          if (!mounted) return;
          if (route != null) {
            if (route.dial) {
              await dial(links, route.number);
            } else {
              toast(context, 'We’re calling you now. Pick up to talk.');
            }
            return;
          }
          ref.read(riderCallingOffProvider.notifier).state = true;
        } catch (e) {
          if (!mounted) return;
          // A phone call needs no internet: the store's number still works.
          if (to != 'store' || _job.storePhone.isEmpty) {
            toast(context, riderErrorText(e));
            return;
          }
        }
      }
      if (!mounted) return;
      if (to == 'store' && _job.storePhone.isNotEmpty) {
        await dial(links, _job.storePhone);
      } else {
        toast(context, 'Calling the customer isn’t set up yet. Call the store for help.');
      }
    } finally {
      if (mounted) setState(() => _calling = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    // The store or the server changed this order: show it as it is now.
    ref.listen(partnerEventsProvider, (_, next) {
      final id = next.valueOrNull?.orderId;
      if (id == _job.id) _reload();
    });
    final outbox = ref.watch(riderOutboxProvider);
    final callingOff = ref.watch(riderCallingOffProvider);
    return RiderAppearance(
      child: ListenableBuilder(
        listenable: outbox,
        builder: (context, _) {
          final pending = outbox.forOrder(_job.id);
          final j = outbox.overlay(_job);
          final stage = j.stage;
          final title = j.proofPending ? 'Waiting for approval' : stageLabel(stage);
          return RiderTextScale(
            child: NScreen(
              onRefresh: _reload,
              headerHeight: 84,
              header: riderTopBar(title: 'Delivery ${j.shortId}', sub: title),
              bottom: SheetBar(child: _Action(job: j, onPickUp: _pickUp, onDeliver: _deliver, onCantDeliver: _cantDeliver)),
              slivers: [
                box(
                  VStack(gap: 16, [
                    const RiderOfflineBanner(top: 0),
                    for (final a in pending)
                      RiderPendingNotice(
                        action: a,
                        onFix: switch (a.kind) {
                          RiderActionKind.pickup => _pickUp,
                          RiderActionKind.deliver => _deliver,
                          RiderActionKind.failed => _cantDeliver,
                          RiderActionKind.proof => _proof,
                        },
                      ),
                    if (_error != null)
                      RiderNotice(
                        icon: Icons.error_outline_rounded,
                        tone: Tone.red,
                        title: 'Couldn’t refresh this delivery',
                        body: _error!,
                        action: 'Try again',
                        onAction: _reload,
                      ),
                    if (j.proofRejectedNote != null && !j.proofPending && stage == RiderStage.onTheWay)
                      RiderNotice(
                        key: const ValueKey('rider-proof-rejected'),
                        icon: Icons.no_photography_rounded,
                        tone: Tone.red,
                        title: 'Pharmacy didn’t accept the photo: ${j.proofRejectedNote}',
                        body: 'The delivery is yours again. Hand it over with the customer’s code, or send new photos.',
                      ),
                    _StatusCard(job: j),
                    _PaymentCard(job: j),
                    _StopCard(
                      step: '1',
                      title: 'PICK UP',
                      done: stage == RiderStage.onTheWay || stage == RiderStage.done,
                      name: j.storeName.isEmpty ? 'Pharmacy' : j.storeName,
                      place: j.store,
                      onNavigate: () => _navigate(j.nextStop),
                      calls: [if (j.storePhone.isNotEmpty || !callingOff) ('Call store', () => _call('store'))],
                      note: switch (stage) {
                        RiderStage.packing => 'The pharmacy is still packing this order.',
                        RiderStage.pickup => 'Collect the sealed bag and check the code written on it.',
                        _ => null,
                      },
                      tracker: widget.tracker,
                      active: stage == RiderStage.pickup || stage == RiderStage.packing,
                    ),
                    _StopCard(
                      step: '2',
                      title: 'DROP',
                      done: stage == RiderStage.done,
                      name: j.customerName.isEmpty ? 'Customer' : j.customerName,
                      place: j.drop,
                      maskedPhone: j.customerPhone,
                      onNavigate: stage == RiderStage.onTheWay ? () => _navigate(j.nextStop) : null,
                      calls: [
                        if (!callingOff) ('Call customer', () => _call('customer')),
                        if (stage == RiderStage.onTheWay && (j.storePhone.isNotEmpty || !callingOff)) ('Call store', () => _call('store')),
                      ],
                      note: stage == RiderStage.onTheWay ? 'Ask for the 4-digit delivery code before handing over the bag.' : null,
                      tracker: widget.tracker,
                      active: stage == RiderStage.onTheWay,
                    ),
                  ]),
                  t: 4,
                  b: 20,
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}

/// Where the delivery stands, like the top card of the customer's order
/// page: a tinted icon, the stage, and a three-step bar.
class _StatusCard extends StatelessWidget {
  const _StatusCard({required this.job});
  final RiderJob job;

  @override
  Widget build(BuildContext context) {
    final stage = job.stage;
    // Packed, picked up, delivered.
    final reached = switch (stage) {
      RiderStage.packing => 0,
      RiderStage.pickup => 1,
      RiderStage.onTheWay => 2,
      RiderStage.done => 3,
    };
    Widget seg(int i) => Expanded(
          child: Container(
            height: 5,
            decoration: BoxDecoration(color: i < reached ? kGreen : (i == reached ? kSapphire : kBorder), borderRadius: BorderRadius.circular(3)),
          ),
        );
    return Card2(
      padding: const EdgeInsets.all(18),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(children: [
          RiderTile(stageIcon(stage), tone: stageTone(stage), size: 46),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              T(job.proofPending ? 'Waiting for approval' : stageLabel(stage), size: 17, w: 800),
              T('${itemsText(job.itemCount)} in a sealed bag', size: 13, color: kSub),
              if (job.pay > 0) T('You earn ${rupeesFromPaise(job.pay)}', size: 13, w: 700, color: kGreen),
            ]),
          ),
        ]),
        const SizedBox(height: 14),
        HStack(gap: 6, [seg(0), seg(1), seg(2)]),
      ]),
    );
  }
}

/// The money at the door: cash to collect, or nothing (paid online).
class _PaymentCard extends StatelessWidget {
  const _PaymentCard({required this.job});
  final RiderJob job;

  @override
  Widget build(BuildContext context) {
    final (IconData icon, Tone tone, String title, String? amount) = job.stage == RiderStage.done && job.cashCollected.isNotEmpty
        ? (Icons.check_circle_rounded, Tone.green, 'Cash collected', rupees(job.cashCollected))
        : job.collectsCash
            ? (Icons.payments_rounded, Tone.amber, 'Cash to collect', rupees(job.amountToCollect))
            : (Icons.verified_rounded, Tone.green, 'Paid online. Collect nothing at the door.', null);
    return Card2(
      color: tone.bg,
      shadow: const [],
      child: Row(children: [
        Container(
          width: 46,
          height: 46,
          decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(14)),
          child: Icon(icon, size: 24, color: tone.fg),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            T(title, size: amount == null ? 15 : 14, w: 700, color: tone.fg),
            if (amount != null)
              FittedBox(
                fit: BoxFit.scaleDown,
                alignment: AlignmentDirectional.centerStart,
                child: T(amount, size: 28, w: 800, color: tone.fg, ls: -0.02),
              ),
          ]),
        ),
      ]),
    );
  }
}

class _StopCard extends StatelessWidget {
  const _StopCard({
    required this.step,
    required this.title,
    required this.done,
    required this.name,
    required this.place,
    required this.active,
    this.maskedPhone = '',
    this.calls = const [],
    this.onNavigate,
    this.note,
    this.tracker,
  });

  final String step;
  final String title;
  final bool done;
  final bool active;
  final String name;
  final RiderPlace place;
  /// Calls through SarvaMed, as (label, action).
  final List<(String, VoidCallback)> calls;

  /// "Start navigation" (null: shown only while this is the next stop).
  final VoidCallback? onNavigate;

  /// Shown only (the customer's number is masked; calls go through SarvaMed).
  final String maskedPhone;
  final String? note;
  final RiderLocationTracker? tracker;

  @override
  Widget build(BuildContext context) {
    final n = note;
    return Opacity(
      opacity: done ? 0.6 : 1,
      child: Card2(
        padding: const EdgeInsets.all(18),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Row(children: [
            Container(
              width: 28,
              height: 28,
              alignment: Alignment.center,
              decoration: BoxDecoration(shape: BoxShape.circle, color: done ? kGreen : (active ? kSapphire : kLine)),
              child: done
                  ? const Icon(Icons.check_rounded, size: 18, color: Colors.white)
                  : T(step, size: 14, w: 800, color: active ? Colors.white : kSub),
            ),
            const SizedBox(width: 10),
            Expanded(child: Label(title)),
            if (tracker != null && active)
              ValueListenableBuilder<RiderFix?>(
                valueListenable: tracker!.last,
                builder: (_, fix, __) {
                  final away = awayText(fix, place);
                  return away == null ? const SizedBox() : RiderTag(away, size: 13, h: 28);
                },
              ),
          ]),
          const SizedBox(height: 12),
          T(name, size: 19, w: 800, ls: -0.01),
          if (place.text.isNotEmpty) Padding(padding: const EdgeInsets.only(top: 4), child: T(place.text, size: 15, color: kBody, lh: 1.4)),
          if (maskedPhone.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Row(children: [
                const Icon(Icons.call_outlined, size: 16, color: kSub),
                const SizedBox(width: 6),
                Flexible(child: T(maskedPhone, size: 14, w: 600, color: kSub)),
              ]),
            ),
          if (n != null)
            Container(
              margin: const EdgeInsets.only(top: 12),
              padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
              decoration: BoxDecoration(color: kBlueTint, borderRadius: BorderRadius.circular(12)),
              child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                const Padding(padding: EdgeInsets.only(top: 1), child: Icon(Icons.info_outline_rounded, size: 18, color: kSapphire)),
                const SizedBox(width: 8),
                Expanded(child: T(n, size: 14, w: 600, color: kInk2, lh: 1.4)),
              ]),
            ),
          if (!done && ((active && onNavigate != null) || calls.isNotEmpty)) ...[
            const SizedBox(height: 14),
            if (active && onNavigate != null)
              Padding(
                padding: EdgeInsets.only(bottom: calls.isNotEmpty ? 10 : 0),
                child: _NavButton(onTap: onNavigate!),
              ),
            if (calls.isNotEmpty)
              HStack(gap: 10, [
                for (final (label, onTap) in calls) Expanded(child: BigAction(icon: Icons.call_rounded, label: label, onTap: onTap)),
              ]),
          ],
        ]),
      ),
    );
  }
}

/// The one next step, in the customer's floating bottom bar ("Can't
/// deliver" under Delivered while on the way).
class _Action extends StatelessWidget {
  const _Action({required this.job, required this.onPickUp, required this.onDeliver, required this.onCantDeliver});
  final RiderJob job;
  final VoidCallback onPickUp;
  final VoidCallback onDeliver;
  final VoidCallback onCantDeliver;

  @override
  Widget build(BuildContext context) => switch (job.stage) {
        RiderStage.packing => const PrimaryButton('Waiting for the pharmacy to pack', height: 60, enabled: false),
        RiderStage.pickup => PrimaryButton('Picked up', height: 60, onTap: onPickUp, icon: const Icon(Icons.shopping_bag_rounded, color: Colors.white)),
        RiderStage.onTheWay => Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            PrimaryButton('Delivered', height: 60, onTap: onDeliver, icon: const Icon(Icons.check_circle_rounded, color: Colors.white)),
            const SizedBox(height: 4),
            Center(child: RiderLink('Can’t deliver', color: kRed, size: 16, onTap: onCantDeliver)),
          ]),
        RiderStage.done => PrimaryButton('Back to deliveries', height: 60, onTap: () => Navigator.of(context).maybePop()),
      };
}

/// "Start navigation": the next stop in Maps, turn by turn.
class _NavButton extends StatelessWidget {
  const _NavButton({required this.onTap});
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Tap(
        onTap: onTap,
        scale: 0.97,
        child: Container(
          constraints: const BoxConstraints(minHeight: 56),
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          decoration: BoxDecoration(color: kSapphire, borderRadius: BorderRadius.circular(16)),
          child: const Row(mainAxisAlignment: MainAxisAlignment.center, children: [
            Icon(Icons.navigation_rounded, size: 22, color: Colors.white),
            SizedBox(width: 8),
            Flexible(child: T('Start navigation', size: 17, w: 800, color: Colors.white, ellipsis: true)),
          ]),
        ),
      );
}
