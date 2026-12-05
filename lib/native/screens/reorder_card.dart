import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/providers.dart';
import '../data/order.dart';
import '../data/orders.dart';
import '../kit/kit.dart';
import '../nav.dart';

/// Home's one-tap reorder: the last delivered order, ready to order again
/// with the same prescription.
class ReorderCard extends ConsumerStatefulWidget {
  const ReorderCard({super.key});

  @override
  ConsumerState<ReorderCard> createState() => _ReorderCardState();
}

class _ReorderCardState extends ConsumerState<ReorderCard> {
  bool _busy = false;

  Future<void> _reorder(OrderRow o) async {
    setState(() => _busy = true);
    HapticFeedback.mediumImpact();
    if (!ref.read(sampleModeProvider)) {
      final ok = await reorder(context, ref, o.id);
      if (!mounted) return;
      setState(() => _busy = false);
      if (ok) go(context, 'RxCart');
      return;
    }
    try {
      final api = ref.read(apiClientProvider);
      await api.send('POST', '/orders/${o.id}/reorder');
    } catch (_) {
      // The sample server has no reorder yet; the cart flow continues.
    }
    if (!mounted) return;
    setState(() => _busy = false);
    go(context, 'RxCart');
  }

  @override
  Widget build(BuildContext context) {
    final orders = ref.watch(ordersProvider).valueOrNull;
    final last = orders?.past.where((o) => o.status == 'delivered').firstOrNull;
    if (last == null || orders?.active != null) return const SizedBox.shrink();
    return Container(
      padding: const EdgeInsets.fromLTRB(14, 12, 12, 12),
      decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(20), boxShadow: softShadow),
      child: Row(children: [
        Container(
          width: 44,
          height: 44,
          decoration: BoxDecoration(color: kBlueTint, borderRadius: BorderRadius.circular(14)),
          child: const Icon(CupertinoIcons.arrow_2_circlepath, size: 20, color: kSapphire),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            T('Order again ${last.who.toLowerCase()}', size: 15, w: 800, ellipsis: true),
            T('${last.line} · ${last.total}', size: 13, color: kSub, ellipsis: true),
          ]),
        ),
        const SizedBox(width: 10),
        Tap(
          scale: 0.92,
          label: 'Reorder ${last.line}',
          onTap: _busy ? null : () => _reorder(last),
          child: LiquidGlass(height: 36, radius: 999, tint: const Color(0xD9E3ECF8), padding: const EdgeInsets.symmetric(horizontal: 14), child: Center(
              child: _busy
                  ? const CupertinoActivityIndicator(radius: 8)
                  : const T('Reorder', size: 13.5, w: 800, color: kSapphire),
            )),
        ),
      ]),
    );
  }
}
