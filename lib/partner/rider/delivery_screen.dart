import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../native/kit/kit.dart';
import '../../native/kit/actions.dart' as actions;
import '../partner_providers.dart';
import 'rider_api.dart';
import 'rider_location.dart';
import 'rider_providers.dart';
import 'rider_sheets.dart';
import 'rider_ui.dart';

/// One delivery: where to pick it up, where to drop it, and the one action
/// that comes next (Picked up, then Delivered). No medicine names here.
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

  Future<void> _pickUp() async {
    final j = await askSealCode(context, ref.read(riderApiProvider), _job);
    if (j == null || !mounted) return;
    setState(() => _job = j);
    toast(context, 'Picked up. Ride safe!');
  }

  Future<void> _deliver() async {
    final j = await askDeliveryCode(context, ref.read(riderApiProvider), _job);
    if (j == null || !mounted) return;
    setState(() => _job = j);
    toast(context, 'Delivered. Well done!');
    Navigator.of(context).maybePop();
  }

  @override
  Widget build(BuildContext context) {
    // The store or the server changed this order: show it as it is now.
    ref.listen(partnerEventsProvider, (_, next) {
      final id = next.valueOrNull?.orderId;
      if (id == _job.id) _reload();
    });
    final j = _job;
    final stage = j.stage;
    return RiderTextScale(
        child: NScreen(
      onRefresh: _reload,
      header: riderTopBar(title: 'Delivery ${j.shortId}', sub: stageLabel(stage)),
      headerHeight: 72,
      bottom: _Action(job: j, onPickUp: _pickUp, onDeliver: _deliver),
      slivers: [
        if (_error != null)
          box(
            Card2(
              color: kRedTint,
              shadow: const [],
              child: Row(children: [
                Expanded(child: T(_error!, size: 14, w: 600, color: kRed, lh: 1.35)),
                RiderLink('Try again', size: 15, color: kRed, onTap: _reload),
              ]),
            ),
            t: 8,
          ),
        box(_PaymentCard(job: j), t: 8),
        box(
          _StopCard(
            step: '1',
            title: 'Pick up',
            done: stage == RiderStage.onTheWay || stage == RiderStage.done,
            name: j.storeName.isEmpty ? 'Pharmacy' : j.storeName,
            place: j.store,
            phone: j.storePhone,
            callLabel: 'Call store',
            note: switch (stage) {
              RiderStage.packing => 'The pharmacy is still packing this order.',
              RiderStage.pickup => 'Collect the sealed bag and check the code written on it.',
              _ => null,
            },
            tracker: widget.tracker,
            active: stage == RiderStage.pickup || stage == RiderStage.packing,
          ),
          t: 16,
        ),
        box(
          _StopCard(
            step: '2',
            title: 'Drop',
            done: stage == RiderStage.done,
            name: j.customerName.isEmpty ? 'Customer' : j.customerName,
            place: j.drop,
            maskedPhone: j.customerPhone,
            note: stage == RiderStage.onTheWay ? 'Ask for the 4-digit delivery code before handing over the bag.' : null,
            tracker: widget.tracker,
            active: stage == RiderStage.onTheWay,
          ),
          t: 12,
        ),
        box(
          Row(children: [
            const Icon(Icons.inventory_2_outlined, size: 18, color: kSub),
            const SizedBox(width: 8),
            Expanded(child: T('${itemsText(j.itemCount)} in a sealed bag', size: 14, color: kSub)),
          ]),
          t: 16,
        ),
      ],
    ));
  }
}

class _PaymentCard extends StatelessWidget {
  const _PaymentCard({required this.job});
  final RiderJob job;

  @override
  Widget build(BuildContext context) {
    if (job.stage == RiderStage.done && job.cashCollected.isNotEmpty) {
      return Card2(
        color: kGreenTint,
        shadow: const [],
        child: T('Cash collected: ${rupees(job.cashCollected)}', size: 18, w: 800, color: kGreen),
      );
    }
    if (job.collectsCash) {
      return Card2(
        color: kAmberTint,
        shadow: const [],
        child: Row(children: [
          const Icon(Icons.payments_rounded, size: 28, color: kAmber),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              const T('Cash to collect', size: 14, w: 700, color: kAmber),
              T(rupees(job.amountToCollect), size: 28, w: 800, color: kAmber, ls: -0.02),
            ]),
          ),
        ]),
      );
    }
    return const Card2(
      color: kGreenTint,
      shadow: [],
      child: Row(children: [
        Icon(Icons.verified_rounded, size: 24, color: kGreen),
        SizedBox(width: 12),
        Expanded(child: T('Paid online. Collect nothing at the door.', size: 15, w: 700, color: kGreen)),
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
    this.phone = '',
    this.maskedPhone = '',
    this.callLabel = '',
    this.note,
    this.tracker,
  });

  final String step;
  final String title;
  final bool done;
  final bool active;
  final String name;
  final RiderPlace place;

  /// A number to call (the store).
  final String phone;
  final String callLabel;

  /// Shown only (the customer's number is masked until calls go through SarvaMed).
  final String maskedPhone;
  final String? note;
  final RiderLocationTracker? tracker;

  @override
  Widget build(BuildContext context) {
    return Opacity(
      opacity: done ? 0.6 : 1,
      child: Card2(
        border: active ? Border.all(color: kSapphire, width: 2) : null,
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
                  return away == null ? const SizedBox() : T(away, size: 14, w: 700, color: kSapphire);
                },
              ),
          ]),
          const SizedBox(height: 12),
          T(name, size: 20, w: 800),
          if (place.text.isNotEmpty) Padding(padding: const EdgeInsets.only(top: 4), child: T(place.text, size: 15, color: kBody, lh: 1.4)),
          if (maskedPhone.isNotEmpty)
            Padding(padding: const EdgeInsets.only(top: 6), child: T('Phone $maskedPhone', size: 14, w: 600, color: kSub)),
          if (note != null) Padding(padding: const EdgeInsets.only(top: 10), child: T(note!, size: 14, w: 600, color: kInk2, lh: 1.4)),
          if (!done) ...[
            const SizedBox(height: 14),
            Row(children: [
              Expanded(child: BigAction(icon: Icons.directions_rounded, label: 'Directions', onTap: () => actions.openUrl(place.mapsUrl))),
              if (phone.isNotEmpty) ...[
                const SizedBox(width: 10),
                Expanded(child: BigAction(icon: Icons.call_rounded, label: callLabel, onTap: () => actions.call(phone))),
              ],
            ]),
          ],
        ]),
      ),
    );
  }
}

class _Action extends StatelessWidget {
  const _Action({required this.job, required this.onPickUp, required this.onDeliver});
  final RiderJob job;
  final VoidCallback onPickUp;
  final VoidCallback onDeliver;

  @override
  Widget build(BuildContext context) {
    final pad = EdgeInsets.fromLTRB(20, 12, 20, 12 + MediaQuery.paddingOf(context).bottom);
    final Widget button = switch (job.stage) {
      RiderStage.packing => const PrimaryButton('Waiting for the pharmacy to pack', height: 60, enabled: false),
      RiderStage.pickup => PrimaryButton('Picked up', height: 60, onTap: onPickUp, icon: const Icon(Icons.shopping_bag_rounded, color: Colors.white)),
      RiderStage.onTheWay => PrimaryButton('Delivered', height: 60, onTap: onDeliver, icon: const Icon(Icons.check_circle_rounded, color: Colors.white)),
      RiderStage.done => PrimaryButton('Back to deliveries', height: 60, onTap: () => Navigator.of(context).maybePop()),
    };
    return Padding(padding: pad, child: button);
  }
}
