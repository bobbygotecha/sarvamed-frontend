import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/api/api_client.dart';
import '../partner_providers.dart';
import '../pharmacy/pharmacy_data.dart';

/// The SarvaMed team's admin screens: data, the calls to `/admin/*` and the
/// providers. Every field is read loosely: the server may leave any of them
/// out, and the screens then show a dash or nothing.

int? _int(Object? v) => v is int ? v : (v is num ? v.toInt() : int.tryParse('${v ?? ''}'));

DateTime? _date(Object? v) => v is String ? DateTime.tryParse(v) : null;

Map<String, dynamic> _map(Object? v) => v is Map ? Map<String, dynamic>.from(v) : const {};

String _str(Object? v) => v == null ? '' : '$v';

List<String> _strings(Object? v) => [
      for (final e in (v is List ? v : const []))
        if ('$e'.trim().isNotEmpty) '$e'.trim(),
    ];

bool? _bool(Object? v) => v is bool ? v : (v == 'true' ? true : (v == 'false' ? false : null));

/// Money from the server, in paise. Whole numbers are paise (the admin
/// endpoints' `gmv`, `cashWithRiders`, `cashToHandOver`); a string with a
/// decimal point is rupees (the order's `totalAmount`, "123.45").
int paiseFrom(Object? v) {
  if (v == null) return 0;
  if (v is int) return v;
  if (v is num) return v.round();
  final s = '$v'.trim();
  if (s.isEmpty) return 0;
  if (s.contains('.')) return ((double.tryParse(s) ?? 0) * 100).round();
  return int.tryParse(s) ?? 0;
}

/// Rupees the Indian way: ₹1,23,456 (and ₹12.50 when there are paise).
String inr(int paise) {
  final neg = paise < 0;
  final p = paise.abs();
  final whole = '${p ~/ 100}';
  String grouped;
  if (whole.length <= 3) {
    grouped = whole;
  } else {
    final last = whole.substring(whole.length - 3);
    var rest = whole.substring(0, whole.length - 3);
    final parts = <String>[];
    while (rest.length > 2) {
      parts.insert(0, rest.substring(rest.length - 2));
      rest = rest.substring(0, rest.length - 2);
    }
    if (rest.isNotEmpty) parts.insert(0, rest);
    grouped = '${parts.join(',')},$last';
  }
  final cents = p % 100;
  return '${neg ? '-' : ''}₹$grouped${cents == 0 ? '' : '.${cents.toString().padLeft(2, '0')}'}';
}

/// Today's numbers (`GET /admin/stats/today`). Null where the server did
/// not say.
class AdminStats {
  const AdminStats({
    this.orders,
    this.delivered,
    this.cancelled,
    this.stuck,
    this.gmvPaise,
    this.cashWithRidersPaise,
    this.storesOpen,
    this.ridersOnline,
  });

  factory AdminStats.from(Map<String, dynamic> m) => AdminStats(
        orders: _int(m['orders']),
        delivered: _int(m['delivered']),
        cancelled: _int(m['cancelled']),
        stuck: _int(m['stuck']),
        gmvPaise: m['gmv'] == null ? null : paiseFrom(m['gmv']),
        cashWithRidersPaise: m['cashWithRiders'] == null ? null : paiseFrom(m['cashWithRiders']),
        storesOpen: _int(m['storesOpen']),
        ridersOnline: _int(m['ridersOnline']),
      );

  final int? orders;
  final int? delivered;
  final int? cancelled;
  final int? stuck;
  final int? gmvPaise;
  final int? cashWithRidersPaise;
  final int? storesOpen;
  final int? ridersOnline;
}

/// One page of a list (`{items, page, pageSize, total}`).
class Paged<V> {
  const Paged(this.items, {this.page = 1, this.pageSize = 20, this.total = 0});
  final List<V> items;
  final int page;
  final int pageSize;
  final int total;

  int get pages => total <= 0 || pageSize <= 0 ? 1 : (total + pageSize - 1) ~/ pageSize;
  bool get hasNext => page < pages;
  bool get hasPrevious => page > 1;

  static Paged<E> from<E>(Object? r, E Function(Map<String, dynamic>) make, {int page = 1, int pageSize = 20}) {
    final list = r is List ? r : (r is Map ? (r['items'] as List? ?? r['data'] as List? ?? const []) : const []);
    final items = [
      for (final e in list)
        if (e is Map) make(Map<String, dynamic>.from(e)),
    ];
    final m = r is Map ? r : const {};
    return Paged(
      items,
      page: _int(m['page']) ?? page,
      pageSize: _int(m['pageSize']) ?? pageSize,
      total: _int(m['total']) ?? ((_int(m['page']) ?? page) - 1) * pageSize + items.length,
    );
  }
}

/// One entry of an order's timeline: a status change, or something the
/// SarvaMed team did (audit entries are marked [byAdmin]).
class TimelineEntry {
  const TimelineEntry({required this.what, this.at, this.note = '', this.actor = '', this.byAdmin = false});

  factory TimelineEntry.from(Map<String, dynamic> e) {
    final actor = e['actor'] ?? e['by'] ?? e['actorName'];
    final actorMap = _map(actor);
    final actorName = actorMap.isNotEmpty ? _str(actorMap['name']) : _str(actor);
    final actorRole = actorMap.isNotEmpty ? _str(actorMap['role']) : _str(e['actorType'] ?? e['actorRole'] ?? e['role']);
    return TimelineEntry(
      what: _str(e['status'] ?? e['event'] ?? e['action'] ?? e['type']),
      at: _date(e['at'] ?? e['createdAt'] ?? e['time']),
      note: _str(e['note'] ?? e['reason'] ?? e['message']),
      actor: actorName,
      byAdmin: e['admin'] == true || e['source'] == 'admin' || e['kind'] == 'audit' || e['kind'] == 'admin' || actorRole == 'admin',
    );
  }

  /// A status (`packed`) or an event (`reassign_store`, `cash_handover`…).
  final String what;
  final DateTime? at;
  final String note;
  final String actor;
  final bool byAdmin;
}

/// An order as the SarvaMed team sees it: everything the store sees, plus
/// the store, the rider, whether it is stuck, the payment and the timeline.
class AdminOrder extends StoreOrder {
  AdminOrder(super.raw);

  Map<String, dynamic> get _store => _map(raw['store'] ?? raw['medical']);
  Map<String, dynamic> get _partner => _map(raw['partner']);

  int? get storeId => _int(_store['id'] ?? raw['storeId'] ?? raw['medicalId']);
  String get storeName => _str(_store['name'] ?? raw['storeName']);
  String get storeMobile => _str(_store['mobile']);
  int? get partnerId => _int(_partner['id'] ?? raw['partnerId']);
  String get partnerMobile => _str(_partner['mobile']);

  /// The server flags an order that has waited too long at a step.
  bool get stuck => raw['stuck'] == true || stuckReason.isNotEmpty;

  /// A code (`unverified`, `no_rider`, `late_delivery`) or words; see
  /// [stuckReasonLabel].
  String get stuckReason => _str(raw['stuckReason']);

  /// The patient, or the customer's first name (list rows).
  @override
  String get patientName {
    final p = super.patientName;
    return p.isNotEmpty ? p : _str(raw['customerFirstName']);
  }

  /// Minutes since the order was placed, from the server (list rows).
  int? get ageMinutes => _int(raw['ageMinutes']);

  /// Status changes may only be set by hand along these steps.
  static const manualSteps = {'packed': 'out_for_delivery', 'out_for_delivery': 'delivered'};

  /// The status the team may set by hand now, or null.
  String? get nextManualStatus => manualSteps[status];

  /// A store can be swapped only before it has verified the prescription.
  bool get canReassignStore => status == 'uploaded';
  DateTime? get stuckSince => _date(raw['stuckSince']);
  DateTime? get updatedAt => _date(raw['updatedAt']);

  /// `amount` (paise) on the admin views; `totalAmount` (rupees) otherwise.
  int get totalPaise => raw['amount'] != null ? paiseFrom(raw['amount']) : paiseFrom(raw['totalAmount'] ?? raw['total']);

  /// `payment` {method, status, amount, reference, refundStatus}; falls back
  /// to the order's own paymentMethod and paymentStatus.
  Map<String, dynamic> get payment => _map(raw['payment']);
  String get payMethod => _str(payment['method'] ?? raw['paymentMethod']);
  String get payStatus => _str(payment['status'] ?? raw['paymentStatus']);
  String get payReference => _str(payment['reference'] ?? payment['razorpayPaymentId'] ?? payment['providerRef'] ?? payment['providerPaymentId']);
  String get payProvider => _str(payment['provider']);

  /// The latest refund: `payment.refund` {status, amount}, or `refundStatus`.
  String get refundStatus => _str(_map(payment['refund'])['status'] ?? payment['refundStatus'] ?? raw['refundStatus']);
  int? get paidPaise => payment['amount'] == null ? null : paiseFrom(payment['amount']);

  /// Paid online, so a cancel can send the money back.
  bool get refundable => payMethod != 'cash' && (payStatus == 'paid' || payStatus == 'captured');

  bool get finished => const {'delivered', 'cancelled', 'rejected', 'declined'}.contains(status);

  /// `timeline` (status changes) and `events` (who did what, admin audit
  /// included), merged in time order.
  List<TimelineEntry> get timeline {
    final rows = [
      for (final key in const ['timeline', 'events', 'history'])
        for (final e in (raw[key] is List ? raw[key] as List : const []))
          if (e is Map) TimelineEntry.from(Map<String, dynamic>.from(e)),
    ];
    rows.sort((a, b) => (a.at ?? DateTime(2000)).compareTo(b.at ?? DateTime(2000)));
    return rows;
  }

  /// The medicines read from the prescription, as "Pan 40mg × 15".
  List<String> get readMedicines => [
        for (final m in (read['medicines'] as List? ?? const []))
          if (m is Map)
            [
              [m['name'], m['strength']].where((x) => x != null && '$x'.trim().isNotEmpty).join(' '),
              if ('${m['quantity'] ?? ''}'.trim().isNotEmpty) '× ${m['quantity']}',
            ].join(' ').trim(),
      ].where((s) => s.isNotEmpty).toList();
}

/// A medical store (`/admin/stores`).
class AdminStore {
  AdminStore(this.raw);
  final Map<String, dynamic> raw;

  int get id => _int(raw['id']) ?? 0;
  String get name => _str(raw['name']);
  String get mobile => _str(raw['mobile']);
  String get ownerName => _str(raw['ownerName']);

  String get email => _str(raw['email']);

  /// Address fields: `locationDetails` (or its alias `address`)
  /// {addressLine, area, city, pincode}, or the same keys on the store.
  Map<String, dynamic> get location =>
      raw['locationDetails'] is Map ? _map(raw['locationDetails']) : (raw['address'] is Map ? _map(raw['address']) : raw);
  String get addressLine => _str(location['addressLine']);
  String get area => _str(location['area']);
  String get city => _str(location['city']);
  String get pincode => _str(location['pincode']);
  String get address => [addressLine, area, city, pincode].where((x) => x.isNotEmpty).join(', ');

  /// The extra pincodes the team set (editable).
  List<String> get pincodes => _strings(raw['pincodes']);

  /// Every pincode served, the store's own first (read-only).
  List<String> get servedPincodes => raw['servedPincodes'] is List ? _strings(raw['servedPincodes']) : pincodes;
  bool get isOpen => raw['isOpen'] != false;
  String get opensAt => _str(raw['opensAt']);
  String get closesAt => _str(raw['closesAt']);

  /// Takes orders at all (`active`, or the older `status` active/blocked).
  bool get active => _bool(raw['active']) ?? (raw['status'] == null || raw['status'] == 'active');
}

/// A delivery partner (`/admin/partners`).
class AdminRider {
  AdminRider(this.raw);
  final Map<String, dynamic> raw;

  int get id => _int(raw['id']) ?? 0;
  String get name => _str(raw['name']);
  String get mobile => _str(raw['mobile']);
  List<String> get servicePincodes => _strings(raw['servicePincodes'] ?? raw['pincodes']);
  bool get active => _bool(raw['active']) ?? (raw['status'] == null || raw['status'] == 'active');
  bool get online => raw['online'] == true || raw['isOnline'] == true;
  bool get busy => raw['busy'] == true || activeDeliveries > 0;
  int get activeDeliveries => _int(raw['activeDeliveries']) ?? 0;
  int get cashToHandOverPaise => paiseFrom(raw['cashToHandOver']);
}

/// What the orders list asks for (`GET /admin/orders`).
class AdminOrderQuery {
  const AdminOrderQuery({
    this.status,
    this.storeId,
    this.storeName,
    this.partnerId,
    this.partnerName,
    this.q = '',
    this.from,
    this.to,
    this.stuck = false,
    this.page = 1,
    this.pageSize = 20,
  });

  final String? status;
  final int? storeId;
  final int? partnerId;

  /// Shown on the filter chip; not sent.
  final String? storeName;
  final String? partnerName;
  final String q;

  /// Dates, `YYYY-MM-DD`.
  final String? from;
  final String? to;
  final bool stuck;
  final int page;
  final int pageSize;

  Map<String, Object?> toQuery() => {
        if (status != null) 'status': status,
        if (storeId != null) ...{'storeId': storeId, 'medicalId': storeId},
        if (partnerId != null) 'partnerId': partnerId,
        if (q.trim().isNotEmpty) 'q': q.trim(),
        if (from != null) 'from': from,
        if (to != null) 'to': to,
        if (stuck) 'stuck': true,
        'page': page,
        'pageSize': pageSize,
      };

  /// [page] goes back to 1 unless it is the change.
  AdminOrderQuery copyWith({
    Object? status = _keep,
    Object? storeId = _keep,
    Object? storeName = _keep,
    Object? partnerId = _keep,
    Object? partnerName = _keep,
    String? q,
    Object? from = _keep,
    Object? to = _keep,
    bool? stuck,
    int? page,
  }) =>
      AdminOrderQuery(
        status: status == _keep ? this.status : status as String?,
        storeId: storeId == _keep ? this.storeId : storeId as int?,
        storeName: storeName == _keep ? this.storeName : storeName as String?,
        partnerId: partnerId == _keep ? this.partnerId : partnerId as int?,
        partnerName: partnerName == _keep ? this.partnerName : partnerName as String?,
        q: q ?? this.q,
        from: from == _keep ? this.from : from as String?,
        to: to == _keep ? this.to : to as String?,
        stuck: stuck ?? this.stuck,
        page: page ?? 1,
        pageSize: pageSize,
      );

  @override
  bool operator ==(Object other) =>
      other is AdminOrderQuery &&
      other.status == status &&
      other.storeId == storeId &&
      other.partnerId == partnerId &&
      other.q == q &&
      other.from == from &&
      other.to == to &&
      other.stuck == stuck &&
      other.page == page &&
      other.pageSize == pageSize;

  @override
  int get hashCode => Object.hash(status, storeId, partnerId, q, from, to, stuck, page, pageSize);
}

const _keep = Object();

/// The statuses an order can be in, in order, for filters and for setting
/// one by hand.
const adminOrderStatuses = [
  'uploaded',
  'verified',
  'quoted',
  'approved',
  'paid',
  'packed',
  'out_for_delivery',
  'delivery_failed',
  'delivered',
  'cancelled',
  'rejected',
];

/// The SarvaMed team's calls to the API.
class AdminRepo {
  AdminRepo(this.api);
  final ApiClient api;

  Future<AdminStats> stats() async => AdminStats.from(await api.getMap('/admin/stats/today'));

  Future<Paged<AdminOrder>> orders(AdminOrderQuery q) async =>
      Paged.from(await api.send('GET', '/admin/orders', query: q.toQuery()), AdminOrder.new, page: q.page, pageSize: q.pageSize);

  Future<AdminOrder> order(String id) async => AdminOrder(await api.getMap('/admin/orders/$id'));

  Future<void> reassignStore(String id, int medicalId) => api.send('POST', '/admin/orders/$id/reassign-store', body: {'medicalId': medicalId});

  Future<void> assignPartner(String id, int partnerId) => api.send('POST', '/admin/orders/$id/assign-partner', body: {'partnerId': partnerId});

  Future<void> cancel(String id, {required String reason, required bool refund}) =>
      api.send('POST', '/admin/orders/$id/cancel', body: {'reason': reason, 'refund': refund});

  /// The rider's photo proof: the team marks the order delivered, or sends
  /// the rider back with a note.
  Future<void> reattempt(String id) => api.send('POST', '/admin/orders/$id/reattempt');

  Future<void> approveProof(String id) => api.send('POST', '/admin/orders/$id/proof/approve');

  Future<void> rejectProof(String id, String note) => api.send('POST', '/admin/orders/$id/proof/reject', body: {'note': note});

  Future<void> setStatus(String id, {required String status, required String note}) =>
      api.send('POST', '/admin/orders/$id/status', body: {'status': status, 'note': note});

  Future<Paged<AdminStore>> stores({String q = '', int page = 1, int pageSize = 20}) async => Paged.from(
      await api.send('GET', '/admin/stores', query: {if (q.trim().isNotEmpty) 'q': q.trim(), 'page': page, 'pageSize': pageSize}),
      AdminStore.new,
      page: page,
      pageSize: pageSize);

  Future<AdminStore> createStore(Map<String, Object?> body) async =>
      AdminStore(Map<String, dynamic>.from(await api.send('POST', '/admin/stores', body: body) as Map? ?? const {}));

  Future<AdminStore> updateStore(int id, Map<String, Object?> body) async =>
      AdminStore(Map<String, dynamic>.from(await api.send('PATCH', '/admin/stores/$id', body: body) as Map? ?? const {}));

  Future<Paged<AdminRider>> riders({String q = '', int page = 1, int pageSize = 20}) async => Paged.from(
      await api.send('GET', '/admin/partners', query: {if (q.trim().isNotEmpty) 'q': q.trim(), 'page': page, 'pageSize': pageSize}),
      AdminRider.new,
      page: page,
      pageSize: pageSize);

  Future<AdminRider> createRider(Map<String, Object?> body) async =>
      AdminRider(Map<String, dynamic>.from(await api.send('POST', '/admin/partners', body: body) as Map? ?? const {}));

  Future<AdminRider> updateRider(int id, Map<String, Object?> body) async =>
      AdminRider(Map<String, dynamic>.from(await api.send('PATCH', '/admin/partners/$id', body: body) as Map? ?? const {}));

  /// The rider gave the cash they collected to the SarvaMed team. [amountPaise]
  /// is what the admin saw and confirmed; the server refuses it when the
  /// rider's balance has changed since.
  Future<void> cashHandover(int id, int amountPaise) =>
      api.send('POST', '/admin/partners/$id/cash-handover', body: {'amount': amountPaise});
}

final adminRepoProvider = Provider<AdminRepo>((ref) => AdminRepo(ref.watch(partnerApiProvider)));

final adminStatsProvider = FutureProvider<AdminStats>((ref) => ref.watch(adminRepoProvider).stats());

/// The orders list's filters, kept while the admin moves between pages (the
/// stores and riders pages open it filtered).
final adminOrderQueryProvider = StateProvider<AdminOrderQuery>((ref) => const AdminOrderQuery());

final adminOrdersProvider = FutureProvider.family<Paged<AdminOrder>, AdminOrderQuery>((ref, q) => ref.watch(adminRepoProvider).orders(q));

final adminOrderProvider = FutureProvider.family<AdminOrder, String>((ref, id) => ref.watch(adminRepoProvider).order(id));

final adminStoresProvider =
    FutureProvider.family<Paged<AdminStore>, (String, int)>((ref, k) => ref.watch(adminRepoProvider).stores(q: k.$1, page: k.$2));

final adminRidersProvider =
    FutureProvider.family<Paged<AdminRider>, (String, int)>((ref, k) => ref.watch(adminRepoProvider).riders(q: k.$1, page: k.$2));

/// Reloads what may have changed: today's numbers, the lists, and [orderId].
void refreshAdmin(WidgetRef ref, {String? orderId, bool people = true}) {
  ref.invalidate(adminStatsProvider);
  ref.invalidate(adminOrdersProvider);
  if (orderId != null) ref.invalidate(adminOrderProvider(orderId));
  if (people) {
    ref.invalidate(adminRidersProvider);
    ref.invalidate(adminStoresProvider);
  }
}

