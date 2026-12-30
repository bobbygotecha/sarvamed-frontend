import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/api/api_client.dart';
import '../../core/i18n.dart';
import '../../core/providers.dart';
import '../partner_providers.dart';

/// The queue's tabs, in order.
enum QueueTab { fresh, waiting, toPack, outForDelivery, done }

/// Minutes after which a new prescription counts as late (shown in red).
const lateAfterMinutes = 5;

/// One order as the store sees it (`MedicalOrder`, or a list row).
class StoreOrder {
  StoreOrder(this.raw);
  final Map<String, dynamic> raw;

  String get id => '${raw['publicId'] ?? ''}';

  /// The short number people read out: the first 8 characters, upper case.
  String get shortId => id.length > 8 ? id.substring(0, 8).toUpperCase() : id.toUpperCase();
  String get status => '${raw['status'] ?? ''}';
  String get kind => '${raw['kind'] ?? 'prescription'}';
  String get paymentMethod => '${raw['paymentMethod'] ?? ''}';
  String get paymentStatus => '${raw['paymentStatus'] ?? ''}';
  String get total => '${raw['totalAmount'] ?? raw['total'] ?? '0.00'}';
  String get deliveryFee => '${raw['deliveryFee'] ?? '0.00'}';
  String get patientName => '${raw['patientName'] ?? _map('patient')['name'] ?? ''}';
  int get itemCount => _int(raw['itemCount']) ?? items.length;
  int get fileCount => _int(raw['fileCount']) ?? 0;
  String get notes => '${raw['notes'] ?? ''}';
  String get customerName => '${_map('customer')['name'] ?? ''}';
  String get customerMobile => '${_map('customer')['mobile'] ?? ''}';
  String get partnerName => '${_map('partner')['name'] ?? ''}';
  String get pharmacistName => '${raw['pharmacistName'] ?? ''}';
  String get pharmacistRegNo => '${raw['pharmacistRegNo'] ?? ''}';
  String get sealCode => '${raw['sealCode'] ?? ''}';
  bool get hasInvoice => raw['hasInvoice'] == true;
  bool get hasPartner => raw['partner'] is Map;
  DateTime? get createdAt => _date(raw['createdAt']);
  DateTime? get quoteExpiresAt => _date(raw['quoteExpiresAt']);
  /// Where the rider offer stands: `offered` (waiting for the rider to
  /// accept), `accepted`, `declined` or `expired`. Empty when the server
  /// does not say (older servers): then an assigned rider counts as accepted.
  String get assignmentStatus =>
      '${_map('partner')['assignmentStatus'] ?? raw['assignmentStatus'] ?? raw['partnerAssignmentStatus'] ?? ''}';

  /// Offered to a rider who has not accepted yet.
  bool get waitingForRider => hasPartner && assignmentStatus == 'offered';

  /// The last rider who declined (or let the offer run out):
  /// `lastDecline` {partnerName, reason, at}. Null when none.
  RiderDecline? get lastDecline {
    final d = _map('lastDecline');
    if (d.isEmpty) return null;
    return RiderDecline(partnerName: '${d['partnerName'] ?? ''}', reason: '${d['reason'] ?? ''}', at: _date(d['at']));
  }

  /// A rider declined and nobody new has the order: the store must assign
  /// another.
  bool get riderDeclined {
    if (lastDecline == null) return false;
    if (!const {'approved', 'paid', 'packed'}.contains(status)) return false;
    return !hasPartner || assignmentStatus == 'declined' || assignmentStatus == 'expired';
  }

  String get rejectCode => '${_map('rejectReason')['code'] ?? ''}';

  /// The note the store wrote with a reject (the ready note or its own).
  String get rejectNote => '${_map('rejectReason')['note'] ?? ''}';

  /// The rider could not deliver (`delivery_failed`): the store tries again
  /// or cancels.
  bool get deliveryFailed => status == 'delivery_failed';

  /// Why the delivery failed: `deliveryFailure` {reason, note, at}, else the
  /// latest `delivery_failed` event of the order. Null when none.
  DeliveryFailure? get deliveryFailure {
    final d = _map('deliveryFailure').isNotEmpty ? _map('deliveryFailure') : _map('deliveryFailed');
    if (d.isNotEmpty) return DeliveryFailure.from(d);
    for (final key in const ['events', 'timeline', 'history']) {
      final list = raw[key];
      if (list is! List) continue;
      for (final e in list.reversed) {
        if (e is! Map) continue;
        final name = e['event'] ?? e['type'] ?? e['action'] ?? e['status'];
        if (name != 'delivery_failed') continue;
        final m = Map<String, dynamic>.from(e);
        final data = m['data'] is Map ? Map<String, dynamic>.from(m['data'] as Map) : const <String, dynamic>{};
        return DeliveryFailure.from({...m, ...data});
      }
    }
    if (deliveryFailed) {
      final r = raw['deliveryFailedReason'] ?? raw['failureReason'];
      return DeliveryFailure(reason: r == null ? '' : '$r', note: '', at: null);
    }
    return null;
  }

  /// The rider sent a photo proof (left at the door, given to a neighbour…)
  /// and the store has to approve the delivery.
  bool get proofPending => raw['proofPending'] == true;

  /// The rider's proof: `proof` {photos, reason, note, at}. Null when none.
  DeliveryProof? get proof {
    final p = _map('proof');
    if (p.isEmpty) return null;
    return DeliveryProof(
      photos: [
        for (final x in (p['photos'] as List? ?? const []))
          if (x is String) x else if (x is Map && x['url'] != null) '${x['url']}',
      ],
      reason: '${p['reason'] ?? ''}',
      note: '${p['note'] ?? ''}',
      at: _date(p['at']),
    );
  }

  /// Needs the store now: a failed delivery or a proof to approve.
  bool get needsStore => deliveryFailed || proofPending;
  String get cancelledReason => '${raw['cancelledReason'] ?? ''}';

  String get address {
    final a = _map('deliveryAddress');
    return [a['addressLine'], a['area'], a['city'], a['pincode']].where((x) => x != null && '$x'.isNotEmpty).join(', ');
  }

  List<StoreItem> get items => [
        for (final e in (raw['items'] as List? ?? const []))
          if (e is Map) StoreItem(Map<String, dynamic>.from(e)),
      ];

  bool get isCash => paymentMethod == 'cash';

  /// What the server read from the prescription (`prescriptionRead`), or
  /// empty when there is none.
  Map<String, dynamic> get read => _map('prescriptionRead');

  /// The doctor and date read from the prescription, e.g. "Dr. A. Mehta · 12/08/2026".
  String get readSummary => [read['doctorName'], read['date']].where((x) => x != null && '$x'.trim().isNotEmpty).join(' · ');

  /// Quote lines from the read medicines: the catalogue match (with its id
  /// and today's price) when there is one, else the name as read.
  List<QuoteLine> get readLines => [
        for (final m in (read['medicines'] as List? ?? const []))
          if (m is Map) _readLine(Map<String, dynamic>.from(m)),
      ].whereType<QuoteLine>().toList();

  static QuoteLine? _readLine(Map<String, dynamic> m) {
    final match = m['match'] is Map ? Map<String, dynamic>.from(m['match'] as Map) : null;
    final read = [m['name'], m['strength']].where((x) => x != null && '$x'.trim().isNotEmpty).join(' ').trim();
    final name = match != null && '${match['name'] ?? ''}'.isNotEmpty
        ? [match['name'], match['strength']].where((x) => x != null && '$x'.trim().isNotEmpty).join(' ')
        : read;
    if (name.isEmpty) return null;
    final qty = int.tryParse(RegExp(r'\d+').firstMatch('${m['quantity'] ?? ''}')?.group(0) ?? '');
    return QuoteLine(
      name: name,
      medicineId: match == null ? null : _int(match['medicineId']),
      qty: qty == null || qty < 1 ? 1 : (qty > 1000 ? 1000 : qty),
      price: match == null ? '' : '${match['price'] ?? ''}',
    );
  }

  QueueTab get tab => switch (status) {
        'uploaded' || 'verified' => QueueTab.fresh,
        'quoted' => QueueTab.waiting,
        'approved' => isCash ? QueueTab.toPack : QueueTab.waiting,
        'paid' => QueueTab.toPack,
        'packed' || 'out_for_delivery' || 'delivery_failed' => QueueTab.outForDelivery,
        _ => QueueTab.done,
      };

  /// Minutes since the order was placed.
  int waitMinutes(DateTime now) {
    final c = createdAt;
    if (c == null) return 0;
    final m = now.toUtc().difference(c.toUtc()).inMinutes;
    return m < 0 ? 0 : m;
  }

  /// A new prescription nobody has verified for [lateAfterMinutes].
  bool isLate(DateTime now) => status == 'uploaded' && waitMinutes(now) >= lateAfterMinutes;

  Map<String, dynamic> _map(String k) => raw[k] is Map ? Map<String, dynamic>.from(raw[k] as Map) : const {};
}

class RiderDecline {
  const RiderDecline({required this.partnerName, required this.reason, this.at});
  final String partnerName;

  /// The rider's reason, or `expired` when the offer ran out.
  final String reason;
  final DateTime? at;

  bool get expired => reason == 'expired' || reason == 'timeout';
}

/// Why a delivery failed, as the rider gave it.
class DeliveryFailure {
  const DeliveryFailure({required this.reason, required this.note, this.at});

  factory DeliveryFailure.from(Map<String, dynamic> m) => DeliveryFailure(
        reason: '${m['reason'] ?? m['reasonCode'] ?? m['code'] ?? ''}',
        note: '${m['note'] ?? ''}',
        at: _date(m['at'] ?? m['createdAt']),
      );

  final String reason;
  final String note;
  final DateTime? at;
}

/// The rider's photo proof of a delivery.
class DeliveryProof {
  const DeliveryProof({required this.photos, required this.reason, required this.note, this.at});
  final List<String> photos;
  final String reason;
  final String note;
  final DateTime? at;
}

/// A failed delivery's or a proof's reason in words. Unknown codes are
/// shown as they came.
String deliveryReasonLabel(String reason) => switch (reason) {
      'customer_not_reachable' || 'not_reachable' || 'no_answer' => tr('Customer not reachable'),
      'customer_not_home' || 'not_home' || 'nobody_home' => tr('Nobody at home'),
      'address_not_found' || 'wrong_address' => tr('Address not found'),
      'customer_refused' || 'refused' => tr('Customer refused the order'),
      'no_cash' || 'cash_not_ready' => tr('Customer had no cash'),
      'left_at_door' => tr('Left at the door'),
      'given_to_neighbour' || 'given_to_neighbor' => tr('Given to a neighbour'),
      'given_to_security' || 'security' => tr('Given to security'),
      'other' => tr('Other reason'),
      _ => reason.replaceAll('_', ' '),
    };

/// Why a medicine can't be given (quote lines marked unavailable).
const unavailableReasons = [
  ('out_of_stock', 'Out of stock'),
  ('discontinued', 'Discontinued'),
  ('needs_new_prescription', 'Needs a new prescription'),
  ('other', 'Other'),
];

/// An unavailable line's reason in words ("" when none).
String unavailableReasonLabel(String code) =>
    code.isEmpty ? '' : tr(unavailableReasons.firstWhere((r) => r.$1 == code, orElse: () => (code, code.replaceAll('_', ' '))).$2);

class StoreItem {
  StoreItem(this.raw);
  final Map<String, dynamic> raw;
  String get name => '${raw['medicineName'] ?? ''}';
  int? get medicineId => _int(raw['medicineId']);
  int get qty => _int(raw['qty']) ?? 1;
  String get price => '${raw['price'] ?? ''}';
  bool get available => raw['status'] != 'unavailable' && raw['unavailable'] != true;
  String get unavailableReason => '${raw['unavailableReason'] ?? ''}';
  String get unavailableNote => '${raw['unavailableNote'] ?? ''}';

  /// The line this one stands in for (its index in the order's items), or null.
  int? get substituteFor => _int(raw['substituteFor']);

  /// The name of the medicine this line replaces (a substitute), or "".
  String get replaces => '${raw['replaces'] ?? ''}';
  String get substituteName => raw['substitute'] is Map ? '${(raw['substitute'] as Map)['medicineName'] ?? ''}' : '';
  String get substitutePrice => raw['substitute'] is Map ? '${(raw['substitute'] as Map)['price'] ?? ''}' : '';
}

int? _int(Object? v) => v is int ? v : (v is num ? v.toInt() : int.tryParse('${v ?? ''}'));

DateTime? _date(Object? v) => v is String ? DateTime.tryParse(v) : null;

/// The status in words.
String statusLabel(String status) => switch (status) {
      'uploaded' => 'New',
      'verified' => 'Verified',
      'quoted' => 'Prices sent',
      'approved' => 'Approved',
      'paid' => 'Paid',
      'packed' => 'Packed',
      'out_for_delivery' => 'Out for delivery',
      'delivered' => 'Delivered',
      'cancelled' => 'Cancelled',
      'rejected' => 'Rejected',
      'declined' => 'Declined',
      'delivery_failed' => 'Delivery failed',
      _ => 'Unknown',
    };

/// A rider's reason for declining, in words. Unknown codes are shown as
/// they came (the rider may have typed them).
String declineReasonLabel(String reason) => switch (reason) {
      'too_far' => tr('Too far'),
      'busy' || 'on_another_delivery' => tr('Busy with another delivery'),
      'vehicle' || 'vehicle_problem' => tr('Vehicle problem'),
      'off_duty' || 'going_offline' => tr('Going off duty'),
      'expired' || 'timeout' => tr('Did not answer in time'),
      'other' => tr('Other reason'),
      _ => reason.replaceAll('_', ' '),
    };

/// Why a prescription can be rejected (the server's reason codes).
const rejectReasons = [
  ('unclear_image', 'Photo is not clear'),
  ('expired', 'Prescription has expired'),
  ('missing_doctor_details', 'Doctor details are missing'),
  ('restricted_medicine', 'Medicine cannot be sold online'),
  ('not_a_prescription', 'Not a prescription'),
  ('other', 'Other reason'),
];

/// Ready notes for a reject: (reason code, the note the customer reads).
/// The last one, "Other reason", takes the store's own words.
const rejectPresets = [
  ('expired', 'Prescription expired'),
  ('missing_doctor_details', 'Doctor’s signature missing'),
  ('unclear_image', 'Not readable'),
  ('not_a_prescription', 'Not a prescription'),
  ('restricted_medicine', 'Medicine not sold here'),
  ('other', 'Other reason'),
];

/// One line of a quote being written.
class QuoteLine {
  QuoteLine({
    required this.name,
    this.medicineId,
    this.qty = 1,
    this.price = '',
    this.available = true,
    this.genericName = '',
    this.genericPrice = '',
    this.unavailableReason = '',
    this.unavailableNote = '',
    this.substituteOf,
    this.mrp = '',
  });
  String name;
  int? medicineId;
  int qty;
  String price;
  bool available;
  String genericName;
  String genericPrice;

  /// Why it is not available: a code of [unavailableReasons], and the
  /// store's words (for `other`).
  String unavailableReason;
  String unavailableNote;

  /// The line this one is offered in place of (a substitute), or null.
  QuoteLine? substituteOf;

  /// The catalogue's MRP, for the line's card ("" when unknown).
  String mrp;

  /// The line as the quote sends it; [substituteFor] is the index of the
  /// line it stands in for.
  Map<String, Object?> toJson({int? substituteFor}) => {
        'medicineName': name,
        if (medicineId != null) 'medicineId': medicineId,
        'qty': qty,
        'status': available ? 'available' : 'unavailable',
        if (available) 'price': price,
        if (!available) 'unavailable': true,
        if (!available && unavailableReason.isNotEmpty) 'unavailableReason': unavailableReason,
        if (!available && unavailableNote.trim().isNotEmpty) 'unavailableNote': unavailableNote.trim(),
        if (substituteFor != null && substituteFor >= 0) 'substituteFor': substituteFor,
        if (available && genericName.trim().isNotEmpty && genericPrice.trim().isNotEmpty)
          'substitute': {'medicineName': genericName.trim(), 'price': genericPrice.trim()},
      };
}

/// The quote's lines as sent: substitutes point at their original by index.
List<Map<String, Object?>> quoteItemsJson(List<QuoteLine> lines) => [
      for (final l in lines) l.toJson(substituteFor: l.substituteOf == null ? null : lines.indexOf(l.substituteOf!)),
    ];

/// A medicine that can stand in for another (same salt), from
/// `GET /medical/catalogue/{medicineId}/substitutes`.
class Substitute {
  Substitute(this.raw);
  final Map<String, dynamic> raw;
  int? get medicineId => _int(raw['medicineId'] ?? raw['id']);
  String get name => '${raw['name'] ?? ''}';
  String get strength => '${raw['strength'] ?? ''}';
  String get form => '${raw['form'] ?? ''}';
  String get manufacturer => '${raw['manufacturer'] ?? ''}';
  /// Rupees as the catalogue writes them; `pricePaise` / `mrpPaise` win when sent.
  String get price => _money(raw['pricePaise'], raw['price']);
  String get mrp => _money(raw['mrpPaise'], raw['mrp']);
  bool get rxRequired => raw['rxRequired'] == true;

  static String _money(Object? paise, Object? rupees) {
    final p = _int(paise);
    if (p != null) return (p / 100).toStringAsFixed(2);
    return rupees == null ? '' : '$rupees';
  }

  /// The name with its strength, as a quote line shows it.
  String get title {
    final n = RegExp(r'\d+(\.\d+)?').firstMatch(strength)?.group(0);
    final has = strength.isEmpty || name.toLowerCase().contains(strength.toLowerCase()) || (n != null && name.contains(n));
    return has ? name : '$name $strength';
  }
}

/// The packing slip of an order (`GET /medical/orders/{id}/slip`).
class PackingSlip {
  PackingSlip(this.raw);
  final Map<String, dynamic> raw;
  String get orderNo => '${raw['orderNo'] ?? ''}';
  DateTime? get createdAt => _date(raw['createdAt']);
  String get customerFirstName => '${raw['customerFirstName'] ?? ''}';
  String get area => '${raw['area'] ?? ''}';
  String get pincode => '${raw['pincode'] ?? ''}';
  String get sealCode => raw['sealCode'] == null ? '' : '${raw['sealCode']}';
  String get paymentMethod => '${raw['paymentMethod'] ?? ''}';
  int get amountToCollect => _int(raw['amountToCollect']) ?? 0;
  List<({String name, String strength, int quantity})> get items => [
        for (final e in (raw['items'] as List? ?? const []))
          if (e is Map) (name: '${e['name'] ?? ''}', strength: '${e['strength'] ?? ''}', quantity: _int(e['quantity']) ?? 1),
      ];
}

/// Today's numbers of the store (`GET /medical/stats/today`).
class StoreStats {
  StoreStats(this.raw);
  final Map<String, dynamic> raw;
  int get orders => _int(raw['orders']) ?? 0;
  int get delivered => _int(raw['delivered']) ?? 0;
  int get cancelled => _int(raw['cancelled']) ?? 0;
  int get rejected => _int(raw['rejected']) ?? 0;

  /// In paise.
  int get revenue => _int(raw['revenue']) ?? 0;
  double? get avgVerifyMinutes => raw['avgVerifyMinutes'] is num ? (raw['avgVerifyMinutes'] as num).toDouble() : null;
  double? get avgPackMinutes => raw['avgPackMinutes'] is num ? (raw['avgPackMinutes'] as num).toDouble() : null;
}

/// What a masked call did: the number to dial (`bridge`), or SarvaMed
/// calls the store's phone (`callback`).
class MaskedCall {
  const MaskedCall({required this.mode, this.number = ''});
  final String mode;
  final String number;
  bool get bridge => mode == 'bridge' && number.isNotEmpty;
}

/// The total of a quote in paise, worked out like the server does.
int quoteTotalPaise(List<QuoteLine> lines, String fee) {
  var t = paiseOf(fee);
  for (final l in lines) {
    if (l.available) t += paiseOf(l.price) * l.qty;
  }
  return t;
}

int paiseOf(String s) {
  final v = double.tryParse(s.trim());
  return v == null || v < 0 ? 0 : (v * 100).round();
}

String rupees(int paise) => '₹${(paise / 100).toStringAsFixed(2)}';

/// The store's calls to the API.
class PharmacyRepo {
  PharmacyRepo(this.api);
  final ApiClient api;

  Future<List<StoreOrder>> list({String? status, int page = 1, int pageSize = 50}) async => [
        for (final m in await api.getItems('/medical/orders', query: {'page': page, 'pageSize': pageSize, if (status != null) 'status': status}))
          StoreOrder(m),
      ];

  Future<StoreOrder> get(String id) async => StoreOrder(await api.getMap('/medical/orders/$id'));

  /// Links to the prescription pages, in order.
  Future<List<String>> files(String id) async {
    final r = await api.getMap('/medical/orders/$id/prescription-files');
    return [
      for (final f in (r['files'] as List? ?? const []))
        if (f is Map) '${f['url']}',
    ];
  }

  Future<void> verify(String id, {required String name, required String regNo}) =>
      api.send('POST', '/medical/orders/$id/verify', body: {'pharmacistName': name, 'pharmacistRegNo': regNo});

  Future<void> reject(String id, {required String code, String note = ''}) =>
      api.send('POST', '/medical/orders/$id/reject', body: {'reasonCode': code, if (note.trim().isNotEmpty) 'note': note.trim()});

  Future<StoreOrder> quote(String id, {required List<QuoteLine> lines, required String deliveryFee, required int validMinutes}) async {
    final r = await api.send('POST', '/medical/orders/$id/quote', body: {
      'items': quoteItemsJson(lines),
      if (deliveryFee.trim().isNotEmpty) 'deliveryFee': deliveryFee.trim(),
      'validForMinutes': validMinutes,
    });
    return StoreOrder(Map<String, dynamic>.from(r as Map));
  }

  /// Packs the order; returns the seal code to write on the bag.
  Future<String> pack(String id) async {
    final r = await api.send('POST', '/medical/orders/$id/pack');
    return r is Map ? '${r['sealCode'] ?? ''}' : '';
  }

  /// Delivery partners, available ones first.
  Future<List<Map<String, dynamic>>> riders() async {
    final rows = await api.getItems('/medical/partners');
    rows.sort((a, b) => (b['online'] == true ? 1 : 0) - (a['online'] == true ? 1 : 0));
    return rows;
  }

  Future<void> assignRider(String id, int partnerId) => api.send('POST', '/medical/orders/$id/assign-partner', body: {'partnerId': partnerId});

  Future<void> cancel(String id, String reason) => api.send('POST', '/medical/orders/$id/cancel', body: {'reason': reason});

  Future<void> attachInvoice(String id, String fileKey) => api.send('POST', '/medical/orders/$id/invoice', body: {'fileKey': fileKey});

  Future<String> invoiceLink(String id) async => '${(await api.getMap('/medical/orders/$id/invoice-file'))['url'] ?? ''}';

  /// Catalogue search for quote lines.
  Future<List<Map<String, dynamic>>> searchMedicines(String q) => api.getItems('/medicines', query: {'q': q, 'pageSize': 20});

  Future<Map<String, dynamic>> store() => api.getMap('/medical/store');

  /// Medicines that can stand in for [medicineId], cheapest first.
  Future<List<Substitute>> substitutes(int medicineId) async {
    final rows = [for (final m in await api.getItems('/medical/catalogue/$medicineId/substitutes')) Substitute(m)];
    rows.sort((a, b) => paiseOf(a.price).compareTo(paiseOf(b.price)));
    return rows;
  }

  Future<PackingSlip> slip(String id) async => PackingSlip(await api.getMap('/medical/orders/$id/slip'));

  Future<StoreStats> statsToday() async => StoreStats(await api.getMap('/medical/stats/today'));

  /// Stops new orders for [minutes] (busy at the counter).
  Future<void> pause(int minutes) => api.send('POST', '/medical/store/pause', body: {'minutes': minutes});

  Future<void> resume() => api.send('DELETE', '/medical/store/pause');

  /// Sends a failed delivery out again.
  Future<void> reattempt(String id) => api.send('POST', '/medical/orders/$id/reattempt');

  Future<void> approveProof(String id) => api.send('POST', '/medical/orders/$id/proof/approve');

  Future<void> rejectProof(String id, String note) => api.send('POST', '/medical/orders/$id/proof/reject', body: {'note': note});

  /// A masked call to the order's customer or rider ([to] `customer` or `rider`).
  Future<MaskedCall> call(String id, String to) async {
    final r = await api.send('POST', '/medical/orders/$id/call', body: {'to': to});
    final m = r is Map ? r : const {};
    return MaskedCall(mode: '${m['mode'] ?? ''}', number: '${m['number'] ?? ''}');
  }

  Future<Map<String, dynamic>> updateStore(Map<String, Object?> changes) async =>
      Map<String, dynamic>.from(await api.send('PUT', '/medical/store', body: changes) as Map);
}

final pharmacyRepoProvider = Provider<PharmacyRepo>((ref) => PharmacyRepo(ref.watch(partnerApiProvider)));

/// The active queue (everything not done), newest first.
final storeQueueProvider = FutureProvider<List<StoreOrder>>((ref) => ref.watch(pharmacyRepoProvider).list());

final storeOrderProvider = FutureProvider.family<StoreOrder, String>((ref, id) => ref.watch(pharmacyRepoProvider).get(id));

final storeSettingsProvider = FutureProvider<Map<String, dynamic>>((ref) => ref.watch(pharmacyRepoProvider).store());

/// Today's numbers; loads again each time the queue does. Fails (and the
/// card hides) on a server without `/medical/stats/today`.
final storeStatsProvider = FutureProvider<StoreStats>((ref) {
  ref.watch(storeQueueProvider.select((v) => v.valueOrNull));
  return ref.watch(pharmacyRepoProvider).statsToday();
});

/// Until when new orders are paused (`pausedUntil` of the store), or null.
DateTime? storePausedUntil(Map<String, dynamic>? store, DateTime now) {
  final v = store?['pausedUntil'];
  final t = v is String ? DateTime.tryParse(v) : null;
  if (t == null || !t.toUtc().isAfter(now.toUtc())) return null;
  return t;
}

/// Masked calling is not set up on the server (503 calling_not_configured):
/// the call buttons hide for the rest of the run.
final maskedCallingOffProvider = StateProvider<bool>((ref) => false);

/// The pharmacist's name and registration number, remembered on this phone
/// so each verification only needs a tap. Kept per phone, not per store:
/// several pharmacists may share one store later.
class PharmacistMemory {
  PharmacistMemory(this.ref);
  final Ref ref;
  static const _name = 'pharmacist_name';
  static const _reg = 'pharmacist_reg_no';

  String get name => ref.read(keyValueStoreProvider).getString(_name) ?? '';
  String get regNo => ref.read(keyValueStoreProvider).getString(_reg) ?? '';

  Future<void> save(String name, String regNo) async {
    final s = ref.read(keyValueStoreProvider);
    await s.setString(_name, name.trim());
    await s.setString(_reg, regNo.trim());
  }
}

final pharmacistMemoryProvider = Provider<PharmacistMemory>((ref) => PharmacistMemory(ref));
