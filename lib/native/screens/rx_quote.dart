import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/data/api_exception.dart';
import '../../core/live_config.dart';
import '../../core/providers.dart';
import '../data/format.dart';
import '../data/order.dart';
import '../data/session.dart';
import '../kit/kit.dart';
import '../nav.dart';

/// The store's price for a prescription order: what's available, what was
/// swapped, the total; you keep what you want, choose how to pay, approve.
class RxQuoteScreen extends ConsumerStatefulWidget {
  const RxQuoteScreen({super.key});

  @override
  ConsumerState<RxQuoteScreen> createState() => _RxQuoteScreenState();
}

class _RxQuoteScreenState extends ConsumerState<RxQuoteScreen> {
  Set<int>? _keep;
  String _pay = 'cash';
  bool _wallet = false;
  bool _busy = false;

  /// The server refused cash for this order (409 `cash_not_allowed`).
  CashRule? _cashRefused;

  Future<void> _approve(OrderInfo o, bool codOk) async {
    final keep = _keep ?? {};
    if (keep.isEmpty) {
      toast(context, 'Keep at least one medicine, or decline');
      return;
    }
    setState(() => _busy = true);
    HapticFeedback.mediumImpact();
    // The server's names: 'cash' (pay at the door) or 'online' (pay in the app next).
    final method = (_pay == 'cash' || !liveConfigOf(context).on(Feature.onlinePayments)) && codOk ? 'cash' : 'online';
    try {
      final r = Map<String, dynamic>.from(await ref.read(apiClientProvider).send('POST', '/orders/${o.id}/approve', body: {
        'keepItemIds': keep.toList(),
        'paymentMethod': method,
        'useWallet': _wallet,
      }) as Map);
      lastOrderId = o.id;
      ref.invalidate(orderProvider(o.id));
      dataVersion.value++;
      if (!mounted) return;
      if (method == 'cash' || r['paymentStatus'] == 'paid') {
        HapticFeedback.heavyImpact();
        replace(context, 'RxPlaced');
      } else {
        payOrderId = o.id;
        replace(context, 'RxPaying');
      }
    } catch (e) {
      if (!mounted) return;
      final refused = CashRule.fromError(e);
      setState(() {
        _busy = false;
        if (refused != null) {
          // Cash refused: switch to paying online and say why.
          _cashRefused = refused;
          _pay = 'upi';
        }
      });
      ref.invalidate(orderProvider(o.id));
      toast(context, refused?.line ?? friendlyError(e));
    }
  }

  Future<void> _decline(OrderInfo o) async {
    final ok = await confirm(context, 'Decline this price?', 'The order closes and nothing is charged.', ok: 'Decline', destructive: true);
    if (!ok || !mounted) return;
    setState(() => _busy = true);
    try {
      await ref.read(apiClientProvider).send('POST', '/orders/${o.id}/decline', body: const {'reason': 'Declined by the customer'});
      dataVersion.value++;
      if (!mounted) return;
      toast(context, 'Order closed. Nothing was charged.');
      go(context, 'Home');
    } catch (e) {
      if (mounted) {
        setState(() => _busy = false);
        toast(context, friendlyError(e));
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final id = lastOrderId;
    final order = id == null ? null : ref.watch(orderProvider(id));
    final o = order?.valueOrNull;
    final live = ref.watch(liveConfigProvider);
    final pin = '${o?.address?['pincode'] ?? ''}';
    final svc = pin.length == 6 ? ref.watch(serviceabilityProvider(pin)).valueOrNull : null;
    // The server's say on cash for this order, when it gives one.
    final cashRule = _cashRefused ?? o?.cashRule ?? const CashRule();
    final codOk = live.on(Feature.cashOnDelivery) && (svc?.cod ?? true) && !cashRule.refused;
    // Online payment can be switched off while cash is on; one of them always stays.
    final onlineOk = live.on(Feature.onlinePayments) || !codOk;
    final pay = !onlineOk ? 'cash' : (_pay == 'cash' && !codOk ? 'upi' : _pay);
    final pad = MediaQuery.paddingOf(context).bottom;

    if (o == null) {
      return NScreen(
        headerHeight: 84,
        header: const TopBar(title: 'Your price', titleSize: 19),
        slivers: [
          box(
              order?.hasError == true
                  ? LoadError(order!.error, onRetry: () => ref.invalidate(orderProvider(id!)))
                  : const SkeletonCard(lines: 4),
              t: 4),
        ],
      );
    }
    final quoted = o.status == 'quoted' || o.actions.contains('approve');
    final buyable = [for (final l in o.items) if (l.status != 'unavailable') l];
    _keep ??= {for (final l in buyable) l.id};
    final keep = _keep!;
    final itemsTotal = buyable.where((l) => keep.contains(l.id)).fold<double>(0, (s, l) => s + _num(l.lineTotal));
    final fee = double.tryParse('${o.amounts['deliveryFee'] ?? 0}') ?? 0;
    final discount = double.tryParse('${o.amounts['discount'] ?? 0}') ?? 0;
    final allKept = keep.length == buyable.length;
    final total = allKept ? o.total : rupees((itemsTotal + fee).toStringAsFixed(2));

    return NScreen(
      headerHeight: 90,
      header: TopBar(
          title: 'Your price',
          titleSize: 19,
          sub: o.quoteExpiresAt == null || !quoted
              ? '#${o.shortId}'
              : '${tr('Approve by')} ${fmtTime(TimeOfDay.fromDateTime(o.quoteExpiresAt!))}'),
      onRefresh: () async {
        ref.invalidate(orderProvider(o.id));
        await ref.read(orderProvider(o.id).future).catchError((_) => o);
      },
      bottom: !quoted
          ? null
          : Container(
              padding: EdgeInsets.fromLTRB(20, 14, 20, pad > 0 ? pad : 22),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: const BorderRadius.vertical(top: Radius.circular(26)),
                boxShadow: [sh(0, -10, 30, kInk08)],
              ),
              child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              if (cashRule.refused && live.on(Feature.cashOnDelivery)) CashNotAllowedLine(cashRule),
              Row(children: [
                Tap(
                  scale: 0.95,
                  onTap: () async {
                    final v = await pickOne(context, 'Pay using', [if (codOk) 'Cash on delivery', if (onlineOk) 'UPI or card online'],
                        current: pay == 'cash' ? 'Cash on delivery' : 'UPI or card online');
                    if (v != null) setState(() => _pay = v == 'Cash on delivery' ? 'cash' : 'upi');
                  },
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 112),
                    child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
                      const Row(children: [
                        Flexible(child: T('PAY USING', size: 12, w: 700, color: kSub, ellipsis: true)),
                        SizedBox(width: 4),
                        Sv('k8359ad', size: 13, color: kSub),
                      ]),
                      T(pay == 'cash' ? 'Cash' : 'UPI / card', size: 15, w: 800, ellipsis: true),
                    ]),
                  ),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Tap(
                    onTap: _busy || keep.isEmpty ? null : () => _approve(o, codOk),
                    child: Opacity(
                      opacity: keep.isEmpty ? 0.5 : 1,
                      child: LiquidGlass(
                        height: 56,
                        radius: 999,
                        tint: kGlassSapphire,
                        padding: const EdgeInsets.symmetric(horizontal: 18),
                        child: Row(children: [
                          Column(mainAxisAlignment: MainAxisAlignment.center, crossAxisAlignment: CrossAxisAlignment.start, children: [
                            T(total, size: 16, w: 700, color: Colors.white, lh: 1.15),
                            const T('TOTAL', size: 12, w: 600, color: kOnDark, lh: 1.15),
                          ]),
                          const SizedBox(width: 8),
                          if (_busy)
                            const Expanded(child: Align(alignment: Alignment.centerRight, child: CupertinoActivityIndicator(color: Colors.white)))
                          else ...[
                            Expanded(
                                child: T(pay == 'cash' ? 'Approve' : 'Approve and pay',
                                    size: 16, w: 700, color: Colors.white, maxLines: 1, ellipsis: true, align: TextAlign.end)),
                            const SizedBox(width: 6),
                            const Sv('k296775', size: 18, color: Colors.white),
                          ],
                        ]),
                      ),
                    ),
                  ),
                ),
              ]),
              ]),
            ),
      slivers: [
        box(
          VStack(gap: 18, [
            if (!quoted)
              Card2(
                child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  T(orderStatusText(o.status), size: 16, w: 800),
                  const SizedBox(height: 4),
                  const T('There’s no price waiting for your approval on this order.', size: 14, lh: 1.45, color: kSub),
                  const SizedBox(height: 12),
                  SecondaryButton('See the order', height: 46, onTap: () => replace(context, 'OrderDetail')),
                ]),
              ),
            Card2(
              padding: const EdgeInsets.fromLTRB(16, 14, 16, 6),
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                Row(children: [
                  Expanded(
                      child: T(o.who.isEmpty ? 'Medicines' : '${tr('For')} ${o.who}', size: 16, w: 800)),
                  if (o.store?['name'] != null) Flexible(child: T('${o.store!['name']}', size: 13, color: kSub, ellipsis: true)),
                ]),
                const SizedBox(height: 4),
                for (final l in o.items) _line(l, keep, quoted),
              ]),
            ),
            Card2(
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                const T('Bill details', size: 16, w: 800),
                const SizedBox(height: 12),
                _bill('Item total', allKept ? rupees(o.amounts['subtotal']) : rupees(itemsTotal.toStringAsFixed(2))),
                if (allKept && discount > 0) _bill('Discount', '−${rupees(o.amounts['discount'])}', green: true),
                _bill('Delivery', fee == 0 ? tr('FREE') : rupees(o.amounts['deliveryFee']), green: fee == 0),
                Container(height: 1, color: kLine, margin: const EdgeInsets.symmetric(vertical: 6)),
                Row(children: [
                  const Expanded(child: T('To pay', size: 16, w: 800)),
                  T(total, size: 16, w: 800),
                ]),
                if (!allKept)
                  const Padding(
                    padding: EdgeInsets.only(top: 6),
                    child: T('The store confirms the final amount when you approve.', size: 12, color: kSub),
                  ),
              ]),
            ),
            if (quoted)
              Card2(
                padding: EdgeInsets.zero,
                child: NRow(
                  leading: const IconTile('kd26d86', tone: Tone.green),
                  title: 'Use wallet balance',
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                  trailing: NSwitch(value: _wallet, onChanged: (v) => setState(() => _wallet = v)),
                  onTap: () => setState(() => _wallet = !_wallet),
                ),
              ),
            if (o.addressLine.isNotEmpty)
              Card2(
                padding: EdgeInsets.zero,
                child: NRow(
                  icon: 'k9b9078',
                  title: 'Deliver to',
                  sub: o.addressLine,
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                ),
              ),
            if (quoted)
              Center(child: LinkButton('Decline this price', size: 14, color: kRed, onTap: _busy ? null : () => _decline(o))),
          ]),
          t: 4,
          b: 20,
        ),
      ],
    );
  }

  static double _num(String rupee) => double.tryParse(rupee.replaceAll(RegExp(r'[^0-9.]'), '')) ?? 0;

  Widget _bill(String a, String b, {bool green = false}) => Padding(
        padding: const EdgeInsets.only(bottom: 9),
        child: Row(children: [
          Expanded(child: T(a, size: 14, color: kInk2)),
          T(b, size: 14, w: green ? 700 : 400, color: green ? kGreen : kInk2),
        ]),
      );

  Widget _line(OrderLine l, Set<int> keep, bool editable) {
    final out = l.status == 'unavailable';
    final on = keep.contains(l.id);
    final row = Container(
      padding: const EdgeInsets.symmetric(vertical: 12),
      decoration: const BoxDecoration(border: Border(top: BorderSide(color: kLine))),
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        if (editable && !out)
          Padding(
            padding: const EdgeInsets.only(right: 12, top: 2),
            child: Icon(on ? Icons.check_circle_rounded : Icons.radio_button_unchecked_rounded,
                size: 24, color: on ? kSapphire : kMuted),
          ),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text([l.name, if (l.strength.isNotEmpty && !l.name.contains(l.strength)) l.strength].join(' '),
                style: ts(size: 15, w: 700, color: out ? kMuted : kInk)
                    .copyWith(decoration: out ? TextDecoration.lineThrough : null)),
            T(
                out
                    ? tr('Not available at the store')
                    : [
                        '${l.qty} × ${l.price}',
                        if (l.status == 'substitute') tr('same medicine, another brand'),
                      ].join(' · '),
                size: 13,
                color: out ? kRed : (l.status == 'substitute' ? kAmber : kSub)),
          ]),
        ),
        if (!out) T(l.lineTotal, size: 15, w: 800, color: on || !editable ? kInk : kMuted),
      ]),
    );
    if (!editable || out) return row;
    return Tap(
      scale: 0.99,
      onTap: () => setState(() => on ? keep.remove(l.id) : keep.add(l.id)),
      child: row,
    );
  }
}
