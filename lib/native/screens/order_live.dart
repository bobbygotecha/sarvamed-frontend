import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/live_config.dart';
import '../../core/data/api_exception.dart';
import '../../core/providers.dart';
import '../data/app_link.dart';
import '../data/format.dart';
import '../data/order.dart';
import '../data/session.dart';
import '../kit/actions.dart';
import '../kit/kit.dart';
import '../nav.dart';
import 'help_live.dart' show writeToSupport, shortDay;
import 'delivery_code.dart';
import 'rider_live.dart';
import 'schedule_sheet.dart';

/// One order on the live server, with the buttons the server allows now
/// (pay, approve, cancel, track, invoice, reorder, help).
class OrderLive extends ConsumerStatefulWidget {
  const OrderLive({super.key});

  @override
  ConsumerState<OrderLive> createState() => _OrderLiveState();
}

class _OrderLiveState extends ConsumerState<OrderLive> {
  bool _busy = false;

  Future<void> _cancel(OrderInfo o) async {
    final ok = await confirm(context, 'Cancel this order?', o.paymentStatus == 'paid' ? 'Your money goes back to where it came from.' : 'Nothing will be charged.',
        ok: 'Cancel order', destructive: true);
    if (!ok || !mounted) return;
    setState(() => _busy = true);
    try {
      await ref.read(apiClientProvider).send('POST', '/orders/${o.id}/cancel', body: const {'reason': 'Cancelled by the customer'});
      HapticFeedback.mediumImpact();
      ref.invalidate(orderProvider(o.id));
      dataVersion.value++;
      if (mounted) toast(context, 'Order cancelled');
    } catch (e) {
      if (mounted) toast(context, friendlyError(e));
    }
    if (mounted) setState(() => _busy = false);
  }

  /// Calls support when the app knows the number, else opens Help.
  Future<void> _support(OrderInfo o) async {
    final next = await resolveAppLink(context, ref, type: 'call_support');
    if (next != null && mounted) go(context, next);
  }

  Future<void> _reorder(OrderInfo o) async {
    setState(() => _busy = true);
    HapticFeedback.mediumImpact();
    final ok = await reorder(context, ref, o.id);
    if (!mounted) return;
    setState(() => _busy = false);
    if (ok) go(context, 'RxCart');
  }

  @override
  Widget build(BuildContext context) {
    final id = lastOrderId;
    final order = id == null ? null : ref.watch(orderProvider(id));
    final o = order?.valueOrNull;
    if (o == null) {
      return NScreen(
        headerHeight: 84,
        header: const TopBar(title: 'Order details', titleSize: 19, glass: true),
        slivers: [
          box(
              id == null
                  ? const Card2(child: T('Pick an order from My orders to see it here.', size: 14, color: kSub))
                  : order!.hasError
                      ? LoadError(order.error, onRetry: () => ref.invalidate(orderProvider(id)))
                      : const SkeletonCard(lines: 5),
              t: 4),
        ],
      );
    }
    final a = o.actions;
    final done = o.status == 'delivered';
    final closed = const ['cancelled', 'rejected', 'declined'].contains(o.status);
    final (String icon, Tone tone) = done
        ? ('k8acf4c', Tone.green)
        : closed
            ? ('k9839a0', Tone.amber)
            : ('k10f0a7', Tone.blue);
    final when = o.deliveredAt ?? o.createdAt;
    Widget line(String k, String v, {bool green = false}) => Padding(
          padding: const EdgeInsets.only(bottom: 9),
          child: Row(children: [
            Expanded(child: T(k, size: 14, color: kInk2)),
            T(v, size: 14, w: green ? 700 : 400, color: green ? kGreen : kInk2),
          ]),
        );
    double n(String k) => double.tryParse('${o.amounts[k] ?? 0}') ?? 0;

    // The main button, from what the server allows.
    // Online orders waiting for their money can be paid, whether or not the
    // server lists 'pay'.
    final payable = a.contains('pay') ||
        (!o.cash && o.status == 'approved' && o.paymentStatus != 'paid' && ref.watch(liveConfigProvider).on(Feature.onlinePayments));
    final (String, VoidCallback)? primary = a.contains('approve')
        ? ('See the price and approve', () => go(context, 'RxQuote'))
        : payable
            ? (
                '${tr('Pay')} ${o.total}',
                () {
                  payOrderId = o.id;
                  go(context, 'RxPaying');
                }
              )
            // The server lists no 'track' action: any order on its way can be
            // tracked. Out for delivery, the rider's live position is on this
            // screen instead.
            : (a.contains('track') || const ['approved', 'paid', 'packed'].contains(o.status)) && o.status != 'out_for_delivery'
                ? ('Track order', () => go(context, 'RxTrack'))
                : a.contains('reorder') && ref.watch(liveConfigProvider).on(Feature.reorder)
                    ? ('Order again', () => _reorder(o))
                    : null;

    return NScreen(
      headerHeight: 84,
      header: TopBar(
          glass: true,
          title: 'Order details',
          titleSize: 19,
          sub: '#${o.shortId}${o.createdAt == null ? '' : ' · ${shortDay(o.createdAt!)} ${o.createdAt!.year}'}',
          actions: [IconSquare('k68cde8', onTap: () => writeToSupport(context, ref, topic: 'order', orderId: o.id))]),
      onRefresh: () async {
        ref.invalidate(orderProvider(o.id));
        await ref.read(orderProvider(o.id).future).catchError((_) => o);
      },
      bottom: primary == null
          ? null
          : SheetBar(child: PrimaryButton(primary.$1, loading: _busy, onTap: _busy ? null : primary.$2)),
      slivers: [
        box(
          VStack(gap: 16, [
            Card2(
              padding: const EdgeInsets.all(18),
              shadow: cardShadow,
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                Row(children: [
                  IconTile(icon, size: 46, tone: tone, radius: 14),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      T(orderStatusText(o.status), size: 17, w: 800),
                      if (when != null)
                        T('${shortDay(when)}, ${fmtTime(TimeOfDay.fromDateTime(when))}', size: 13, color: kSub),
                    ]),
                  ),
                ]),
                if (o.status == 'rejected') ...[
                  const SizedBox(height: 12),
                  SecondaryButton('Why it wasn’t accepted', height: 44, onTap: () => go(context, 'RxRejected')),
                ],
                if ((o.cancelledReason ?? '').isNotEmpty && o.status == 'cancelled') ...[
                  const SizedBox(height: 8),
                  T(o.cancelledReason!, size: 13, lh: 1.45, color: kSub),
                ],
                if (o.refundInfo case final r?) ...[
                  const SizedBox(height: 12),
                  Container(
                    key: const ValueKey('order-refund'),
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(color: r.failed ? kAmberTint : kGreenTint, borderRadius: BorderRadius.circular(12)),
                    child: r.failed
                        ? Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                            T('${tr('Refund')} ${r.amount} · ${tr('failed')}', size: 13, w: 700, color: kAmber),
                            const SizedBox(height: 2),
                            const T('Your refund didn’t go through. Please contact support and we’ll sort it out.',
                                size: 13, lh: 1.45, color: kInk2),
                            const SizedBox(height: 8),
                            SecondaryButton('Contact support', height: 44, onTap: () => _support(o)),
                          ])
                        : T(
                            '${tr('Refund')} ${r.amount} · ${r.done ? tr('done') : tr('on its way')}'
                            '${r.toWallet ? ' · ${tr('to your wallet')}' : ''}',
                            size: 13,
                            w: 700,
                            color: kGreen),
                  ),
                ],
              ]),
            ),
            if (hasDeliveryCode(o.status)) DeliveryCodeCard(o),
            if (o.status == 'out_for_delivery') RiderLiveCard(orderId: o.id, destination: o.address),
            if (o.patientName.isNotEmpty)
              Card2(
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                shadow: cardShadow,
                child: HStack(gap: 12, [
                  personAvatar(o.patientName),
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      T('${tr('For')} ${o.who}', size: 15, w: 700),
                      T(o.kind == 'prescription_upload' ? 'From your prescription' : 'From your cart', size: 13, color: kSub),
                    ]),
                  ),
                ]),
              ),
            if (o.prescriptionRead case final r? when r.doctorName.isNotEmpty || r.date != null || r.medicines.isNotEmpty)
              Card2(
                key: const ValueKey('order-rx-read'),
                shadow: cardShadow,
                child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  const T('Read from your prescription', size: 16, w: 800),
                  if (r.doctorName.isNotEmpty || r.date != null) ...[
                    const SizedBox(height: 4),
                    T(
                        [
                          if (r.doctorName.isNotEmpty) r.doctorName,
                          if (r.date != null) '${shortDay(r.date!)} ${r.date!.year}',
                        ].join(' · '),
                        size: 13,
                        color: kSub),
                  ],
                  for (final m in r.medicines)
                    Padding(
                      padding: const EdgeInsets.only(top: 8),
                      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        const Padding(padding: EdgeInsets.only(top: 2), child: Sv('k10f0a7', size: 16, color: kSapphire)),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                            T(m.label, size: 14, w: 700, maxLines: 2, ellipsis: true),
                            if (m.how.isNotEmpty) T(m.how, size: 12, color: kSub, maxLines: 2, ellipsis: true),
                          ]),
                        ),
                      ]),
                    ),
                ]),
              ),
            if (o.items.isNotEmpty)
              Card2(
                padding: const EdgeInsets.fromLTRB(16, 4, 16, 10),
                shadow: cardShadow,
                child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  Padding(
                      padding: const EdgeInsets.only(top: 14, bottom: 10),
                      child: T(o.items.length == 1 ? tr('1 item') : '${o.items.length} ${tr('items')}', size: 16, w: 800)),
                  for (final l in o.items)
                    Container(
                      padding: const EdgeInsets.symmetric(vertical: 12),
                      decoration: const BoxDecoration(border: Border(top: BorderSide(color: kLine))),
                      child: HStack(gap: 12, [
                        Container(
                          width: 44,
                          height: 44,
                          decoration: BoxDecoration(color: kBlueTint, borderRadius: BorderRadius.circular(12)),
                          child: const Center(child: Sv('k10f0a7', size: 24)),
                        ),
                        Expanded(
                          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                            T([l.name, if (l.strength.isNotEmpty && !l.name.contains(l.strength)) l.strength].join(' '),
                                size: 15, w: 700, color: l.status == 'unavailable' ? kMuted : kInk),
                            T(l.status == 'unavailable' ? tr('Not available') : '${l.qty} × ${l.price}', size: 13, color: kSub),
                          ]),
                        ),
                        if (l.status != 'unavailable') T(l.lineTotal, size: 15, w: 700),
                      ]),
                    ),
                ]),
              )
            else
              const Card2(
                child: T('A pharmacist adds the medicines from your prescription, with prices, for you to approve.',
                    size: 14, lh: 1.45, color: kSub),
              ),
            if (o.amounts.isNotEmpty)
              Card2(
                shadow: cardShadow,
                child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  const T('Payment', size: 16, w: 800),
                  const SizedBox(height: 12),
                  line('Item total', rupees(o.amounts['subtotal'])),
                  if (n('discount') > 0) line('Discount', '−${rupees(o.amounts['discount'])}', green: true),
                  if (n('couponDiscount') > 0) line('Coupon', '−${rupees(o.amounts['couponDiscount'])}', green: true),
                  if (n('walletUsed') > 0) line('Wallet', '−${rupees(o.amounts['walletUsed'])}', green: true),
                  line('Delivery', n('deliveryFee') == 0 ? tr('FREE') : rupees(o.amounts['deliveryFee']), green: n('deliveryFee') == 0),
                  Container(height: 1, color: kLine, margin: const EdgeInsets.only(bottom: 9)),
                  Row(children: [
                    Expanded(child: T(o.paymentStatus == 'paid' ? 'Paid' : 'To pay', size: 16, w: 800)),
                    T(o.total, size: 16, w: 800),
                  ]),
                  if (o.paymentMethod != null) ...[
                    const SizedBox(height: 9),
                    Row(children: [
                      const Sv('k931f87', size: 13, color: kSub),
                      const SizedBox(width: 6),
                      Flexible(
                        child: T(
                            o.cash
                                ? (o.paymentStatus == 'paid' ? 'Paid in cash' : 'Cash on delivery')
                                : o.paymentStatus == 'paid'
                                    ? 'Paid online'
                                    : o.paymentFailed
                                        ? 'Online payment didn’t go through'
                                        : 'Online payment, not paid yet',
                            size: 12,
                            color: o.paymentFailed ? kRed : kSub),
                      ),
                    ]),
                  ],
                ]),
              ),
            if (o.addressLine.isNotEmpty || o.store?['name'] != null)
              Card2(
                padding: const EdgeInsets.symmetric(vertical: 4),
                shadow: cardShadow,
                child: Column(children: [
                  if (o.addressLine.isNotEmpty)
                    NRow(
                      icon: 'kaa5704',
                      title: done ? 'Delivered to' : 'Delivering to',
                      sub: o.addressLine,
                      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                    ),
                  if (o.store?['name'] != null)
                    NRow(
                      leading: const IconTile('k5152ef', tone: Tone.green),
                      title: '${o.store!['name']}',
                      sub: 'Licensed pharmacy',
                      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                      trailing: '${o.store!['mobile'] ?? ''}'.isEmpty ? null : const Sv('k9cd021', size: 18, color: kSapphire),
                      onTap: '${o.store!['mobile'] ?? ''}'.isEmpty ? null : () => call('${o.store!['mobile']}'),
                    ),
                ]),
              ),
            Row(children: [
              if ((a.contains('invoice') || o.hasInvoice) && ref.watch(liveConfigProvider).on(Feature.invoices)) ...[
                Expanded(
                    child: SecondaryButton('Invoice',
                        icon: const Sv('k0c8266', size: 17, color: kSapphire), onTap: () => openInvoice(context, ref, o.id))),
                const SizedBox(width: 10),
              ],
              Expanded(
                  child: SecondaryButton('Get help',
                      icon: const Sv('k1d90f3', size: 17, color: kSapphire),
                      onTap: () => writeToSupport(context, ref, topic: 'order', orderId: o.id))),
            ]),
            if (done && o.items.any((l) => l.status != 'unavailable'))
              SecondaryButton('Set dose reminders', onTap: () async {
                final lines = [for (final l in o.items) if (l.status != 'unavailable') l];
                final pick = lines.length == 1
                    ? lines.first.name
                    : await pickOne(context, 'Which medicine?', [for (final l in lines) l.name]);
                if (pick == null || !context.mounted) return;
                final l = lines.firstWhere((x) => x.name == pick);
                await addToSchedule(context, ref, memberId: o.patientId, name: l.name, medicineId: l.medicineId);
              }),
            if (a.contains('reorder') && primary?.$1 != 'Order again' && ref.watch(liveConfigProvider).on(Feature.reorder))
              SecondaryButton('Order again', onTap: _busy ? null : () => _reorder(o)),
            if (a.contains('cancel'))
              Center(child: LinkButton('Cancel order', size: 14, color: kRed, onTap: _busy ? null : () => _cancel(o))),
          ]),
          t: 4,
          b: 20,
        ),
      ],
    );
  }
}
