import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/providers.dart';
import '../data/order.dart';
import '../kit/kit.dart';

/// The 4-digit code the customer reads out at the door; the delivery partner
/// can't finish the delivery without it. Null while there is none.
final deliveryCodeProvider = FutureProvider.autoDispose.family<String?, String>((ref, id) async {
  try {
    final r = await ref.watch(apiClientProvider).getMap('/orders/$id/delivery-code');
    final c = '${r['deliveryCode'] ?? ''}';
    return c.isEmpty ? null : c;
  } catch (_) {
    return null;
  }
});

/// The statuses that have a delivery code.
bool hasDeliveryCode(String status) => const ['approved', 'paid', 'packed', 'out_for_delivery'].contains(status);

/// "Delivery code 4 8 2 1", for an order on its way to the door.
class DeliveryCodeCard extends ConsumerWidget {
  const DeliveryCodeCard(this.order, {super.key});
  final OrderInfo order;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (!hasDeliveryCode(order.status)) return const SizedBox.shrink();
    final code = ref.watch(deliveryCodeProvider(order.id)).valueOrNull;
    if (code == null) return const SizedBox.shrink();
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
      decoration: BoxDecoration(color: kSky, borderRadius: BorderRadius.circular(18)),
      child: Row(children: [
        const Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            T('Delivery code', size: 15, w: 800, color: kInk),
            SizedBox(height: 2),
            T('Tell this to the delivery partner at the door', size: 13, lh: 1.35, color: kSub),
          ]),
        ),
        const SizedBox(width: 12),
        // i18n: keep (digits)
        T(code.split('').join(' '), size: 26, w: 800, ls: 0.04, color: kSapphire),
      ]),
    );
  }
}
