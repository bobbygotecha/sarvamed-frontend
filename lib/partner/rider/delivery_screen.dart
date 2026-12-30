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
        headerHeight: 84,
        header: riderTopBar(title: 'Delivery ${j.shortId}', sub: stageLabel(stage)),
        bottom: SheetBar(child: _Action(job: j, onPickUp: _pickUp, onDeliver: _deliver)),
        slivers: [
          box(
            VStack(gap: 16, [
              if (_error != null)
                RiderNotice(
                  icon: Icons.error_outline_rounded,
                  tone: Tone.red,
                  title: 'Couldn’t refresh this delivery',
                  body: _error!,
                  action: 'Try again',
                  onAction: _reload,
                ),
              _StatusCard(job: j),
              _PaymentCard(job: j),
              _StopCard(
                step: '1',
                title: 'PICK UP',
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
              _StopCard(
                step: '2',
                title: 'DROP',
                done: stage == RiderStage.done,
                name: j.customerName.isEmpty ? 'Customer' : j.customerName,
                place: j.drop,
                maskedPhone: j.customerPhone,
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
              T(stageLabel(stage), size: 17, w: 800),
              T('${itemsText(job.itemCount)} in a sealed bag', size: 13, color: kSub),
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

/// The one next step, in the customer's floating bottom bar.
class _Action extends StatelessWidget {
  const _Action({required this.job, required this.onPickUp, required this.onDeliver});
  final RiderJob job;
  final VoidCallback onPickUp;
  final VoidCallback onDeliver;

  @override
  Widget build(BuildContext context) => switch (job.stage) {
        RiderStage.packing => const PrimaryButton('Waiting for the pharmacy to pack', height: 60, enabled: false),
        RiderStage.pickup => PrimaryButton('Picked up', height: 60, onTap: onPickUp, icon: const Icon(Icons.shopping_bag_rounded, color: Colors.white)),
        RiderStage.onTheWay => PrimaryButton('Delivered', height: 60, onTap: onDeliver, icon: const Icon(Icons.check_circle_rounded, color: Colors.white)),
        RiderStage.done => PrimaryButton('Back to deliveries', height: 60, onTap: () => Navigator.of(context).maybePop()),
      };
}
