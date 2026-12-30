import 'dart:math' as math;

import '../../core/api/api_client.dart';

/// The rider's side of the API. Riders never see medicine names or
/// prescriptions: the server leaves them out, and nothing here asks for them.
class RiderApi {
  RiderApi(this.client);
  final ApiClient client;

  /// Orders assigned to me that are not finished yet, with their details.
  Future<List<RiderJob>> activeJobs() async {
    final rows = await client.getItems('/partner/orders', query: const {'pageSize': 50});
    final ids = [
      for (final r in rows)
        if (RiderJob.activeStatuses.contains(r['status'])) '${r['publicId']}',
    ];
    final jobs = await Future.wait(ids.map(job));
    // New offers first, then by how far along the delivery is.
    jobs.sort((a, b) => a.isOffer == b.isOffer ? a.stage.index.compareTo(b.stage.index) : (a.isOffer ? -1 : 1));
    return jobs;
  }

  Future<RiderJob> job(String id) async => RiderJob.fromJson(await client.getMap('/partner/orders/$id'));

  /// Takes a delivery the server offered me.
  Future<void> accept(String id) async {
    await client.send('POST', '/partner/orders/$id/accept', body: const <String, Object?>{});
  }

  /// Turns an offer down. [reason] is too_far, busy or other.
  Future<void> decline(String id, String reason, {String? note}) async {
    await client.send('POST', '/partner/orders/$id/decline', body: {
      'reason': reason,
      if (note != null && note.trim().isNotEmpty) 'note': note.trim(),
    });
  }

  /// Picked up at the store: [typedCode] is what the rider read off the bag.
  /// The app never knows the real seal code; the server checks it.
  Future<RiderJob> pickUp(String id, String typedCode) async =>
      RiderJob.fromJson(_map(await client.send('POST', '/partner/orders/$id/pickup', body: {'sealCode': typedCode.trim()})));

  /// Handed over with the customer's 4-digit code. Cash orders also say how
  /// much cash was taken.
  Future<RiderJob> deliver(String id, String code, {bool cashCollected = false, String? cashAmount}) async =>
      RiderJob.fromJson(_map(await client.send('POST', '/partner/orders/$id/deliver', body: {
        'deliveryCode': code.trim(),
        'cashCollected': cashCollected,
        if (cashAmount != null && cashAmount.trim().isNotEmpty) 'cashAmount': cashAmount.trim(),
      })));

  Future<void> setAvailable(bool online) async {
    await client.send('POST', '/partner/availability', body: {'online': online});
  }

  Future<void> sendLocation(double lat, double lng) async {
    await client.send('POST', '/partner/location', body: {'lat': lat, 'lng': lng});
  }

  Future<RiderTotals> today() async => RiderTotals.fromJson(await client.getMap('/partner/today'));

  /// One page of past deliveries, newest first.
  Future<List<RiderPast>> history({int page = 1, int pageSize = 20}) async {
    final rows = await client.getItems('/partner/history', query: {'page': page, 'pageSize': pageSize});
    return rows.map(RiderPast.fromJson).toList();
  }

  static Map<String, dynamic> _map(Object? v) => v is Map ? Map<String, dynamic>.from(v) : <String, dynamic>{};
}

/// Where a delivery is.
enum RiderStage {
  /// On the road to the customer.
  onTheWay,

  /// Packed: go to the store and collect the bag.
  pickup,

  /// Assigned, the store is still packing.
  packing,

  /// Delivered (or no longer mine).
  done,
}

/// An address as the server sends it.
class RiderPlace {
  const RiderPlace({this.line = '', this.area = '', this.city = '', this.pincode = '', this.lat, this.lng});

  factory RiderPlace.fromJson(Object? v) {
    if (v is! Map) return const RiderPlace();
    double? d(Object? x) => x is num ? x.toDouble() : (x is String ? double.tryParse(x) : null);
    return RiderPlace(
      line: '${v['addressLine'] ?? ''}',
      area: '${v['area'] ?? ''}',
      city: '${v['city'] ?? ''}',
      pincode: '${v['pincode'] ?? ''}',
      lat: d(v['lat']),
      lng: d(v['lng']),
    );
  }

  final String line, area, city, pincode;
  final double? lat, lng;

  bool get hasPoint => lat != null && lng != null;

  /// The address on one line.
  String get text => [line, area, city, pincode].where((s) => s.trim().isNotEmpty).join(', ');

  /// A Google Maps link that opens directions here (the app if installed).
  String get mapsUrl {
    final dest = hasPoint ? '$lat,$lng' : Uri.encodeComponent(text);
    return 'https://www.google.com/maps/dir/?api=1&destination=$dest&travelmode=two-wheeler';
  }
}

/// One delivery as the rider sees it.
class RiderJob {
  const RiderJob({
    required this.id,
    required this.status,
    this.customerName = '',
    this.customerPhone = '',
    this.drop = const RiderPlace(),
    this.itemCount = 0,
    this.amountToCollect = '0.00',
    this.paymentMethod = '',
    this.storeName = '',
    this.storePhone = '',
    this.store = const RiderPlace(),
    this.cashCollected = '',
    this.assignmentStatus = '',
    this.offerExpiresAt,
  });

  factory RiderJob.fromJson(Map<String, dynamic> j) {
    final store = j['store'] is Map ? Map<String, dynamic>.from(j['store'] as Map) : const <String, dynamic>{};
    return RiderJob(
      id: '${j['publicId'] ?? ''}',
      status: '${j['status'] ?? ''}',
      customerName: '${j['customerName'] ?? ''}',
      customerPhone: '${j['customerPhone'] ?? ''}',
      drop: RiderPlace.fromJson(j['deliveryAddress']),
      itemCount: j['itemCount'] is num ? (j['itemCount'] as num).toInt() : 0,
      amountToCollect: '${j['amountToCollect'] ?? '0.00'}',
      paymentMethod: '${j['paymentMethod'] ?? ''}',
      storeName: '${store['name'] ?? ''}',
      storePhone: '${store['mobile'] ?? ''}',
      store: RiderPlace.fromJson(store['address']),
      cashCollected: '${j['cashCollected'] ?? ''}',
      assignmentStatus: '${j['assignmentStatus'] ?? ''}',
      offerExpiresAt: DateTime.tryParse('${j['offerExpiresAt'] ?? ''}'),
    );
  }

  static const activeStatuses = {'approved', 'paid', 'packed', 'out_for_delivery'};

  final String id;
  final String status;

  /// First name only.
  final String customerName;

  /// Masked by the server (98XXXXX210).
  final String customerPhone;
  final RiderPlace drop;
  final int itemCount;
  final String amountToCollect;
  final String paymentMethod;
  final String storeName;
  final String storePhone;
  final RiderPlace store;
  final String cashCollected;

  /// "offered" until I accept, then "accepted". Empty from a server without
  /// offers: the delivery is simply mine.
  final String assignmentStatus;

  /// When an offer lapses (UTC from the server).
  final DateTime? offerExpiresAt;

  /// Waiting for me to accept or decline.
  bool get isOffer => assignmentStatus == 'offered';

  /// Mine to deliver (accepted, or from a server without offers).
  bool get isMine => !isOffer && stage != RiderStage.done;

  RiderStage get stage => switch (status) {
        'out_for_delivery' => RiderStage.onTheWay,
        'packed' => RiderStage.pickup,
        'approved' || 'paid' => RiderStage.packing,
        _ => RiderStage.done,
      };

  /// Cash to take at the door (cash orders not yet paid).
  bool get collectsCash => (double.tryParse(amountToCollect) ?? 0) > 0;

  /// A short reference to read out ("#B26AA809").
  String get shortId => '#${id.length >= 8 ? id.substring(0, 8).toUpperCase() : id.toUpperCase()}';
}

/// GET /partner/today: today’s totals and whether I’m Available.
class RiderTotals {
  const RiderTotals({
    this.deliveriesDone = 0,
    this.cashCollected = '0.00',
    this.cashToHandOver = '0.00',
    this.cashToHandOverOrders = 0,
    this.activeDeliveries = 0,
    this.maxActiveDeliveries = 1,
    this.online = false,
  });

  factory RiderTotals.fromJson(Map<String, dynamic> j) {
    int n(Object? v) => v is num ? v.toInt() : 0;
    return RiderTotals(
      deliveriesDone: n(j['deliveriesDone']),
      cashCollected: '${j['cashCollected'] ?? '0.00'}',
      cashToHandOver: '${j['cashToHandOver'] ?? '0.00'}',
      cashToHandOverOrders: n(j['cashToHandOverOrders']),
      activeDeliveries: n(j['activeDeliveries']),
      maxActiveDeliveries: j['maxActiveDeliveries'] is num ? n(j['maxActiveDeliveries']) : 1,
      online: j['online'] == true,
    );
  }

  final int deliveriesDone;
  final String cashCollected;
  final String cashToHandOver;
  final int cashToHandOverOrders;
  final int activeDeliveries;
  final int maxActiveDeliveries;
  final bool online;
}

/// A finished delivery in the history.
class RiderPast {
  const RiderPast({
    required this.id,
    this.deliveredAt,
    this.area = '',
    this.pincode = '',
    this.storeName = '',
    this.paymentMethod = '',
    this.cashCollected = '0.00',
    this.cashDue = '0.00',
    this.cashMismatch = false,
    this.handedOver = false,
  });

  factory RiderPast.fromJson(Map<String, dynamic> j) => RiderPast(
        id: '${j['publicId'] ?? ''}',
        deliveredAt: DateTime.tryParse('${j['deliveredAt'] ?? ''}')?.toLocal(),
        area: '${j['area'] ?? ''}',
        pincode: '${j['pincode'] ?? ''}',
        storeName: '${j['storeName'] ?? ''}',
        paymentMethod: '${j['paymentMethod'] ?? ''}',
        cashCollected: '${j['cashCollected'] ?? '0.00'}',
        cashDue: '${j['cashDue'] ?? '0.00'}',
        cashMismatch: j['cashMismatch'] == true,
        handedOver: j['handedOver'] == true,
      );

  final String id;
  final DateTime? deliveredAt;
  final String area, pincode, storeName, paymentMethod, cashCollected, cashDue;
  final bool cashMismatch, handedOver;

  bool get cash => paymentMethod == 'cash';
  String get shortId => '#${id.length >= 8 ? id.substring(0, 8).toUpperCase() : id.toUpperCase()}';
}

/// Straight-line distance in km.
double distanceKm(double lat1, double lng1, double lat2, double lng2) {
  const r = 6371.0;
  double rad(double d) => d * math.pi / 180;
  final dLat = rad(lat2 - lat1), dLng = rad(lng2 - lng1);
  final a = math.sin(dLat / 2) * math.sin(dLat / 2) + math.cos(rad(lat1)) * math.cos(rad(lat2)) * math.sin(dLng / 2) * math.sin(dLng / 2);
  return 2 * r * math.asin(math.sqrt(a));
}

/// "155.50" as "₹155.50", "150.00" as "₹150".
String rupees(String amount) {
  final v = double.tryParse(amount) ?? 0;
  return v == v.roundToDouble() ? '₹${v.round()}' : '₹${v.toStringAsFixed(2)}';
}
