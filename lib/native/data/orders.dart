import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/providers.dart';
import 'format.dart';

class OrderRow {
  const OrderRow(
      {required this.id,
      required this.who,
      required this.whoName,
      required this.line,
      required this.total,
      required this.when,
      required this.status});
  final String id;
  final String who;
  final String whoName;
  final String line;
  final String total;
  final String when;
  final String status;
}

class OrdersView {
  const OrdersView({required this.active, required this.past, this.more = const []});

  /// The newest order in progress.
  final OrderRow? active;

  /// Any other orders in progress (say one for you and one for Papa).
  final List<OrderRow> more;
  final List<OrderRow> past;

  /// Every order in progress, newest first.
  List<OrderRow> get actives => [if (active != null) active!, ...more];
}

const sampleOrders = OrdersView(
  active: OrderRow(
      id: 'SM-482913',
      who: 'For Papa',
      whoName: 'Rajesh Sharma',
      line: 'Telmisartan, Metformin, Atorvastatin',
      total: '₹590',
      when: '',
      status: 'out_for_delivery'),
  past: [
    OrderRow(
        id: 'SM-471120',
        who: 'For Maa',
        whoName: 'Sunita Sharma',
        line: 'Calcium + Vitamin D3, Shelcal 500',
        total: '₹312',
        when: 'Delivered 18 Nov',
        status: 'delivered'),
    OrderRow(
        id: 'SM-465002',
        who: 'For You',
        whoName: 'Ananya Sharma',
        line: 'Azithromycin 500 mg, Pan 40',
        total: '₹186',
        when: 'Delivered 02 Oct',
        status: 'delivered'),
    OrderRow(
        id: 'SM-458731',
        who: 'For Papa',
        whoName: 'Rajesh Sharma',
        line: 'Telmisartan 40 mg + 2 more',
        total: '₹574',
        when: 'Delivered 21 Sep',
        status: 'delivered'),
    OrderRow(
        id: 'SM-452210',
        who: 'For Maa',
        whoName: 'Sunita Sharma',
        line: 'Vitamin B12 + 1 more',
        total: '₹248',
        when: 'Cancelled 03 Sep',
        status: 'cancelled'),
  ],
);

/// The status filter's groups: "In progress", "Delivered", "Cancelled".
String orderStage(String status) => switch (status) {
      'delivered' => 'Delivered',
      'cancelled' || 'rejected' || 'declined' => 'Cancelled',
      _ => 'In progress',
    };

/// "Papa" from "For Papa".
String orderFor(OrderRow o) => o.who.replaceFirst(RegExp(r'^For '), '');

/// Orders from the API, shaped for the Orders screen (sample only in sample mode).
final ordersProvider = FutureProvider.autoDispose<OrdersView>((ref) async {
  ref.watch(signedInProvider);
  try {
    final api = ref.read(apiClientProvider);
    final list = await api.getMap('/orders');
    final items = [for (final e in list['items'] as List) Map<String, dynamic>.from(e as Map)];
    final past = <OrderRow>[];
    final actives = <OrderRow>[];
    for (final o in items) {
      final d = Map<String, dynamic>.from(await api.getMap('/orders/${o['publicId']}'));
      final names = [for (final it in d['items'] as List) '${(it as Map)['medicineName']}'];
      final who = '${(d['patient'] as Map)['name']}';
      final rel = (d['patient'] as Map)['relation'] as String?;
      final status = '${o['status']}';
      // Finished orders, including ones the pharmacy didn't accept or you declined.
      if (const ['delivered', 'cancelled', 'rejected', 'declined'].contains(status)) {
        final ended = switch (status) {
          'cancelled' => 'Cancelled',
          'rejected' => 'Not accepted',
          'declined' => 'Price declined',
          _ => 'Delivered',
        };
        past.add(OrderRow(
          id: '${o['publicId']}',
          who: whoLabel(who, rel),
          whoName: who,
          line: names.isEmpty
              ? 'Prescription'
              : names.length <= 2
                  ? names.join(', ')
                  : '${names.first} + ${names.length - 1} more',
          total: names.isEmpty ? '' : rupees(o['total']),
          when: '$ended ${shortDate('${o['updatedAt']}')}',
          status: status,
        ));
      } else {
        actives.add(OrderRow(
          id: '${o['publicId']}',
          who: whoLabel(who, rel),
          whoName: who,
          line: names.map((n) => n.replaceAll(RegExp(r' \d+ ?mg.*'), '')).join(', '),
          total: rupees(o['total']),
          when: '',
          status: status,
        ));
      }
    }
    if (past.isEmpty && actives.isEmpty && ref.read(sampleModeProvider)) return sampleOrders;
    return OrdersView(active: actives.firstOrNull, more: actives.skip(1).toList(), past: past);
  } catch (_) {
    if (ref.read(sampleModeProvider)) return sampleOrders;
    rethrow;
  }
});
