import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/data/api_exception.dart';
import '../../core/providers.dart';
import '../kit/kit.dart';
import 'format.dart';
import 'payments.dart' show isFailedStatus, isPaidStatus, paiseOf, paiseText;
import 'rx_read.dart' show RxRead;
import 'session.dart';

/// One medicine line on an order.
class OrderLine {
  const OrderLine(
      {required this.id,
      required this.name,
      required this.qty,
      required this.price,
      required this.lineTotal,
      this.strength = '',
      this.status = 'available',
      this.substituteFor,
      this.medicineId,
      this.rxRequired = false});
  final int id;
  final int? medicineId;
  final String name;
  final String strength;
  final int qty;
  final String price;
  final String lineTotal;
  final String status; // pending | available | unavailable | substitute
  final int? substituteFor;
  final bool rxRequired;

  factory OrderLine.fromJson(Map<String, dynamic> j) => OrderLine(
        id: (j['id'] as num?)?.toInt() ?? 0,
        name: '${j['medicineName'] ?? j['name'] ?? ''}',
        strength: '${j['strength'] ?? ''}',
        qty: (j['qty'] as num?)?.toInt() ?? 1,
        price: rupees(j['price']),
        lineTotal: rupees(j['lineTotal'] ?? j['price']),
        status: '${j['status'] ?? 'available'}',
        substituteFor: (j['substituteForItemId'] as num?)?.toInt(),
        medicineId: (j['medicineId'] as num?)?.toInt(),
        rxRequired: j['rxRequired'] == true,
      );
}

/// A refund on an order: `payment.refund` (paise) or the older top-level
/// `refund` (rupees).
class OrderRefund {
  const OrderRefund({required this.status, required this.amount, this.toWallet = false});
  final String status; // pending | processed | failed
  final String amount; // "₹155.50"
  final bool toWallet;

  bool get done => status == 'processed';
  bool get failed => status == 'failed';
}

/// The order's `payment` block: how it is paid and where that stands.
class OrderPayment {
  const OrderPayment({required this.status, this.method, this.provider, this.amountPaise, this.refund});
  final String status;
  final String? method;
  final String? provider;
  final int? amountPaise;
  final OrderRefund? refund;

  static OrderPayment? fromJson(Object? v) {
    if (v is! Map) return null;
    final j = Map<String, dynamic>.from(v);
    final r = j['refund'] is Map ? Map<String, dynamic>.from(j['refund'] as Map) : null;
    final paise = paiseOf(j['amount'], rupeesValue: j['amountRupees']);
    final refundPaise = r == null ? null : paiseOf(r['amount'], rupeesValue: r['amountRupees']);
    return OrderPayment(
      status: '${j['status'] ?? ''}',
      method: j['method'] as String?,
      provider: j['provider'] as String?,
      amountPaise: paise,
      refund: r == null
          ? null
          : OrderRefund(
              status: '${r['status'] ?? 'pending'}', amount: refundPaise == null ? '' : paiseText(refundPaise), toWallet: r['to'] == 'wallet'),
    );
  }
}

/// An order as the server describes it (`GET /orders/{publicId}`).
class OrderInfo {
  const OrderInfo({
    required this.id,
    required this.kind,
    required this.status,
    required this.items,
    required this.amounts,
    required this.actions,
    this.patientName = '',
    this.patientRelation = '',
    this.patientId,
    this.address,
    this.store,
    this.partner,
    this.paymentMethod,
    this.paymentStatus = 'unpaid',
    this.rejectionCode,
    this.rejectionNote,
    this.quoteExpiresAt,
    this.eta,
    this.createdAt,
    this.deliveredAt,
    this.cancelledReason,
    this.refund,
    this.payment,
    this.hasInvoice = false,
    this.prescriptionRead,
    this.cashRule = const CashRule(),
  });

  final String id;
  final String kind; // cart | prescription_upload
  final String status;
  final List<OrderLine> items;
  final Map<String, dynamic> amounts;
  final Set<String> actions;
  final String patientName;
  final String patientRelation;
  final int? patientId;
  final Map<String, dynamic>? address;
  final Map<String, dynamic>? store;

  /// The delivery partner (name, mobile): only while out for delivery.
  final Map<String, dynamic>? partner;
  final String? paymentMethod;
  final String paymentStatus;
  final String? rejectionCode;
  final String? rejectionNote;
  final DateTime? quoteExpiresAt;
  final DateTime? eta;
  final DateTime? createdAt;
  final DateTime? deliveredAt;
  final String? cancelledReason;
  final Map<String, dynamic>? refund;

  /// `payment`: status, method, provider, amount (paise) and the latest refund.
  final OrderPayment? payment;
  final bool hasInvoice;

  /// What was read from the prescription's pages, once a read is attached.
  final RxRead? prescriptionRead;

  /// Whether this order may be paid in cash at the door, as the server says.
  final CashRule cashRule;

  factory OrderInfo.fromJson(Map<String, dynamic> j) {
    DateTime? at(Object? v) => DateTime.tryParse('${v ?? ''}')?.toLocal();
    Map<String, dynamic>? map(Object? v) => v is Map ? Map<String, dynamic>.from(v) : null;
    final p = map(j['patient']) ?? const <String, dynamic>{};
    final rej = map(j['rejection']);
    final pay = OrderPayment.fromJson(j['payment']);
    return OrderInfo(
      id: '${j['publicId']}',
      kind: '${j['kind'] ?? 'cart'}',
      status: '${j['status'] ?? ''}',
      items: [for (final e in (j['items'] as List? ?? const [])) if (e is Map) OrderLine.fromJson(Map<String, dynamic>.from(e))],
      amounts: map(j['amounts']) ?? const <String, dynamic>{},
      actions: {for (final a in (j['allowedActions'] as List? ?? const [])) '$a'},
      patientName: '${p['name'] ?? j['patientName'] ?? ''}',
      patientRelation: '${p['relation'] ?? ''}',
      patientId: (p['id'] as num?)?.toInt(),
      address: map(j['deliveryAddress']),
      store: map(j['store']) ?? map(j['medical']),
      partner: map(j['partner']),
      paymentMethod: j['paymentMethod'] as String? ?? pay?.method,
      paymentStatus: '${j['paymentStatus'] ?? (pay != null && isPaidStatus(pay.status) ? 'paid' : null) ?? 'unpaid'}',
      rejectionCode: rej?['reasonCode'] as String?,
      rejectionNote: rej?['note'] as String?,
      quoteExpiresAt: at(j['quoteExpiresAt']),
      eta: at(j['eta']),
      createdAt: at(j['createdAt']),
      deliveredAt: at(j['deliveredAt']),
      cancelledReason: j['cancelledReason'] as String?,
      refund: map(j['refund']),
      payment: pay,
      hasInvoice: j['hasInvoice'] == true,
      prescriptionRead: map(j['prescriptionRead']) == null ? null : RxRead.fromJson(map(j['prescriptionRead'])!),
      cashRule: CashRule.of(j),
    );
  }

  /// "#D0CFA906" for a uuid, the id itself otherwise.
  String get shortId => orderShortId(id);

  String get total => rupees(amounts['total']);

  bool get cash => paymentMethod == 'cash';

  /// The latest refund, from `payment.refund` or the older `refund`.
  OrderRefund? get refundInfo {
    if (payment?.refund case final r?) return r;
    final r = refund;
    if (r == null) return null;
    return OrderRefund(status: '${r['status'] ?? 'pending'}', amount: rupees(r['amount']), toWallet: r['to'] == 'wallet');
  }

  /// An online payment that was tried and didn't go through.
  bool get paymentFailed => !cash && paymentStatus != 'paid' && isFailedStatus(payment?.status);

  /// "Papa", "Maa", a first name.
  String get who => patientName.isEmpty ? '' : memberName({'relation': patientRelation, 'name': patientName});

  String get addressLine {
    final a = address;
    if (a == null) return '';
    return [a['addressLine'], a['area'], a['city'], a['pincode']].where((e) => e != null && '$e'.isNotEmpty).join(', ');
  }
}

/// "D0CFA906" for a uuid; ids like "SM-482913" stay as they are.
String orderShortId(String id) => id.length > 12 && id.contains('-') ? id.substring(0, 8).toUpperCase() : id;

/// What a status means to the customer.
String orderStatusText(String s) => switch (s) {
      'uploaded' => 'Prescription received',
      'verified' => 'Prescription checked',
      'quoted' => 'Price ready for you',
      'approved' => 'Confirmed',
      'paid' => 'Paid, being packed soon',
      'packed' => 'Packed',
      'out_for_delivery' => 'Out for delivery',
      'delivered' => 'Delivered',
      'rejected' => 'Prescription not accepted',
      'declined' => 'You declined the price',
      'cancelled' => 'Cancelled',
      _ => s,
    };

/// The screen a live order opens on, by where it stands: waiting for
/// review, a price to approve, being packed (the tracking steps), on the
/// road (the order page, with the rider live), or its details.
String orderScreen(String status) => switch (status) {
      'uploaded' || 'verified' => 'RxVerify',
      'quoted' => 'RxQuote',
      'approved' || 'paid' || 'packed' => 'RxTrack',
      _ => 'OrderDetail',
    };

final orderProvider = FutureProvider.autoDispose
    .family<OrderInfo, String>((ref, id) async => OrderInfo.fromJson(await ref.watch(apiClientProvider).getMap('/orders/$id')));

/// Opens the order's invoice (a short-lived link) in the browser.
Future<void> openInvoice(BuildContext context, WidgetRef ref, String id) async {
  try {
    final f = await ref.read(apiClientProvider).getMap('/orders/$id/invoice-file');
    final url = '${f['url'] ?? ''}';
    if (url.isEmpty) throw const ApiException('no_invoice', message: 'The invoice isn’t ready yet');
    await launchUrl(Uri.parse(url), mode: LaunchMode.externalApplication);
  } on ApiException catch (e) {
    // No file yet: the pharmacy adds the invoice after packing.
    final none = e.code == 'not_found' || e.code == 'no_invoice';
    if (context.mounted) toast(context, none ? 'The pharmacy hasn’t added the invoice yet' : friendlyError(e));
  } catch (e) {
    if (context.mounted) toast(context, friendlyError(e));
  }
}

/// Opens the prescription an order was placed with (short-lived links), for
/// its record in Records. It works whatever became of the order: a
/// prescription the pharmacy didn't accept is still the family's document.
Future<void> openOrderPrescription(BuildContext context, WidgetRef ref, String orderId) async {
  try {
    final f = await ref.read(apiClientProvider).getMap('/orders/$orderId/prescription-files');
    final urls = [
      for (final e in (f['files'] as List? ?? const []))
        if (e is Map && '${e['url'] ?? ''}'.isNotEmpty) '${e['url']}'
    ];
    if (urls.isEmpty) throw const ApiException('not_found', message: 'This prescription has no pages to show');
    var url = urls.first;
    if (urls.length > 1) {
      if (!context.mounted) return;
      final pages = [for (var i = 1; i <= urls.length; i++) 'Page $i'];
      final pick = await pickOne(context, 'Which page?', pages);
      if (pick == null) return;
      url = urls[pages.indexOf(pick)];
    }
    await launchUrl(Uri.parse(url), mode: LaunchMode.externalApplication);
  } catch (e) {
    if (context.mounted) toast(context, friendlyError(e));
  }
}

/// Opens a saved record's pages: an order's prescription through the order,
/// anything else through `GET /records/{id}/files`.
Future<void> openRecordPages(BuildContext context, WidgetRef ref, String recordId, {String? orderId}) async {
  if (orderId != null) return openOrderPrescription(context, ref, orderId);
  try {
    final f = await ref.read(apiClientProvider).getMap('/records/$recordId/files');
    final url = '${f['url'] ?? ''}';
    if (url.isEmpty) throw const ApiException('not_found', message: 'This prescription has no pages to show');
    await launchUrl(Uri.parse(url), mode: LaunchMode.externalApplication);
  } catch (e) {
    if (context.mounted) toast(context, friendlyError(e));
  }
}

/// Puts a delivered order's medicines back in the cart.
Future<bool> reorder(BuildContext context, WidgetRef ref, String id) async {
  try {
    final r = await ref.read(apiClientProvider).send('POST', '/orders/$id/reorder');
    ref.invalidate(cartProvider);
    final m = r is Map ? r : const {};
    final added = (m['added'] as num?)?.toInt() ?? 1;
    final skipped = [for (final x in (m['skipped'] as List? ?? const [])) '$x'];
    // Medicines a pharmacist typed in by hand may not be in the shop: say so
    // instead of opening an empty cart.
    if (added == 0) {
      if (context.mounted) toast(context, 'These medicines aren’t in our shop yet. Upload the prescription again to reorder.');
      return false;
    }
    if (skipped.isNotEmpty && context.mounted) {
      toast(context, tr('Not in our shop: {0}').replaceAll('{0}', skipped.join(', ')));
    }
    return true;
  } catch (e) {
    if (context.mounted) toast(context, friendlyError(e));
    return false;
  }
}

/// Cash on delivery as the server allows it for an order, a quote or the
/// cart: `cashAllowed`, and `cashNotAllowedReason` (`disabled`,
/// `order_value`, `pincode`). [allowed] is null when the server doesn't
/// say; then the app's own rules (the feature, the PIN code) decide.
class CashRule {
  const CashRule({this.allowed, this.reason, this.limitPaise});
  final bool? allowed;
  final String? reason;

  /// The largest order value cash is taken for, in paise, when known.
  final int? limitPaise;

  bool get refused => allowed == false;

  static int? _paise(Object? v) => v is num ? v.round() : int.tryParse('${v ?? ''}');

  static CashRule of(Map<String, dynamic>? j) {
    if (j == null) return const CashRule();
    final a = j['cashAllowed'];
    final r = j['cashNotAllowedReason'];
    return CashRule(
      allowed: a is bool ? a : null,
      reason: r is String && r.isNotEmpty ? r : null,
      limitPaise: _paise(j['cashLimit'] ?? j['cashLimitPaise']),
    );
  }

  /// A refusal from the server (409 `cash_not_allowed`, details
  /// {reason, limit (paise)}); null for any other error.
  static CashRule? fromError(Object e) {
    if (e is! ApiException || e.code != 'cash_not_allowed') return null;
    final d = e.details ?? const <String, Object?>{};
    final r = d['reason'];
    return CashRule(allowed: false, reason: r is String && r.isNotEmpty ? r : null, limitPaise: _paise(d['limit']));
  }

  /// The one short line that says why cash isn't on offer.
  String get line => switch (reason) {
        'order_value' => limitPaise != null
            ? 'Cash on delivery isn’t available for orders above ${paiseText(limitPaise!)}'
            : 'Cash on delivery isn’t available for orders this large',
        'pincode' => 'Cash on delivery isn’t available at this pincode',
        _ => 'Cash on delivery isn’t available right now',
      };
}

/// The server cart (`GET /cart`).
class CartView {
  const CartView({required this.items, required this.raw});
  final List<Map<String, dynamic>> items;
  final Map<String, dynamic> raw;

  bool get rxRequired => raw['rxRequired'] == true;
  int get count => items.fold(0, (s, i) => s + ((i['qty'] as num?)?.toInt() ?? 0));
  double money(String k) => double.tryParse('${raw[k] ?? 0}') ?? 0;

  /// Whether this cart may be paid in cash at the door.
  CashRule get cashRule => CashRule.of(raw);
}

/// The PIN code of the address picked in the cart, so the cart's
/// `cashAllowed` is for that address (`GET /cart?pincode=`); null: the
/// server uses the default address.
final cartPincodeProvider = StateProvider<String?>((ref) => null);

final cartProvider = FutureProvider.autoDispose<CartView>((ref) async {
  final pin = ref.watch(cartPincodeProvider);
  final c = await ref
      .watch(apiClientProvider)
      .getMap('/cart', query: pin != null && RegExp(r'^\d{6}$').hasMatch(pin) ? {'pincode': pin} : null);
  return CartView(items: [for (final e in (c['items'] as List? ?? const [])) if (e is Map) Map<String, dynamic>.from(e)], raw: c);
});

/// Delivery facts for a PIN code (`GET /serviceability`).
class Serviceable {
  const Serviceable({required this.ok, required this.cod, this.etaMinutes, this.fee, this.freeAbove});
  final bool ok;
  final bool cod;
  final int? etaMinutes;
  final String? fee;
  final String? freeAbove;
}

final serviceabilityProvider = FutureProvider.autoDispose.family<Serviceable, String>((ref, pin) async {
  final r = await ref.watch(apiClientProvider).getMap('/serviceability', query: {'pincode': pin});
  return Serviceable(
    ok: r['serviceable'] == true,
    cod: r['codAvailable'] == true,
    etaMinutes: (r['etaMinutes'] as num?)?.toInt(),
    fee: r['deliveryFee'] == null ? null : '${r['deliveryFee']}',
    freeAbove: r['freeDeliveryAbove'] == null ? null : '${r['freeDeliveryAbove']}',
  );
});

/// The order the payment screen should collect for (set before opening it).
String? payOrderId;


/// After saving or choosing an address: says so if we don't deliver there
/// yet. Says nothing when we do, or when the check itself fails.
Future<void> warnIfNotServed(BuildContext context, WidgetRef ref, String pin) async {
  if (ref.read(sampleModeProvider) || !RegExp(r'^\d{6}$').hasMatch(pin)) return;
  try {
    ref.invalidate(serviceabilityProvider(pin));
    final s = await ref.read(serviceabilityProvider(pin).future);
    if (!s.ok && context.mounted) toast(context, '${tr('We don’t deliver to')} $pin ${tr('yet. You can still keep the address.')}');
  } catch (_) {}
}

/// The short line under the payment choice that says why cash on delivery
/// isn't offered.
class CashNotAllowedLine extends StatelessWidget {
  const CashNotAllowedLine(this.rule, {super.key});
  final CashRule rule;

  @override
  Widget build(BuildContext context) => Padding(
        key: const ValueKey('cash-not-allowed'),
        padding: const EdgeInsets.only(bottom: 10),
        child: Row(children: [
          const Sv('kaa64cf', size: 15, color: kSub),
          const SizedBox(width: 8),
          Expanded(child: T(rule.line, size: 13, w: 600, color: kSub)),
        ]),
      );
}
