import 'dart:math' as math;

import 'package:flutter/foundation.dart';

import '../../core/api/api_client.dart';
import '../../core/api/http_api.dart' show withIdempotencyKey;
import '../../core/data/api_exception.dart';
import '../../core/device/media.dart';
import '../../core/device/upload.dart';

/// The rider's side of the API. Riders never see medicine names or
/// prescriptions: the server leaves them out, and nothing here asks for them.
class RiderApi {
  /// [connection] hears whether calls reach the server (the offline banner).
  RiderApi(ApiClient client, {this.connection}) : client = connection == null ? client : _ReportingClient(client, connection);
  final ApiClient client;
  final RiderConnection? connection;

  /// Orders assigned to me that are not finished yet, with their details.
  Future<List<RiderJob>> activeJobs() async {
    final rows = await client.getItems('/partner/orders', query: const {'pageSize': 50});
    final ids = [
      for (final r in rows)
        if (RiderJob.activeStatuses.contains(r['status'])) '${r['publicId']}',
    ];
    // Handed over with photos: no longer mine to deliver (Today shows it).
    final jobs = [for (final j in await Future.wait(ids.map(job))) if (!j.proofPending) j];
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
  /// The app never knows the real seal code; the server checks it. [key] is
  /// the action's `Idempotency-Key` (the same on every retry).
  Future<RiderJob> pickUp(String id, String typedCode, {String? key}) async => RiderJob.fromJson(
      _map(await _once(key, () => client.send('POST', '/partner/orders/$id/pickup', body: {'sealCode': typedCode.trim()}))));

  /// Handed over with the customer's 4-digit code. Cash orders also say how
  /// much cash was taken.
  Future<RiderJob> deliver(String id, String code, {bool cashCollected = false, String? cashAmount, String? key}) async =>
      RiderJob.fromJson(_map(await _once(
          key,
          () => client.send('POST', '/partner/orders/$id/deliver', body: {
                'deliveryCode': code.trim(),
                'cashCollected': cashCollected,
                if (cashAmount != null && cashAmount.trim().isNotEmpty) 'cashAmount': cashAmount.trim(),
              }))));

  /// Couldn't hand it over: [reason] is one of [failReasons]. The order
  /// becomes `delivery_failed` and I'm free for the next one.
  Future<void> failed(String id, String reason, {String? note, List<String> fileKeys = const [], String? key}) async {
    await _once(
        key,
        () => client.send('POST', '/partner/orders/$id/failed', body: {
              'reason': reason,
              if (note != null && note.trim().isNotEmpty) 'note': note.trim(),
              if (fileKeys.isNotEmpty) 'fileKeys': fileKeys,
            }));
  }

  /// Handed over without the code: photos at the door (at least one), why,
  /// and the cash taken in paise for cash orders. The store approves it
  /// later (`proofPending`); I'm free for the next one.
  Future<void> proof(String id, String reason, {String? note, required List<String> fileKeys, int? cashAmount, String? key}) async {
    await _once(
        key,
        () => client.send('POST', '/partner/orders/$id/proof', body: {
              'reason': reason,
              if (note != null && note.trim().isNotEmpty) 'note': note.trim(),
              'fileKeys': fileKeys,
              if (cashAmount != null) 'cashAmount': cashAmount,
            }));
  }

  /// Photos for proof of delivery or a failed delivery (purpose "proof").
  Future<List<String>> uploadPhotos(List<PickedPage> photos) async {
    try {
      return await Uploader(client).upload(photos, purpose: 'proof');
    } on ApiException {
      rethrow;
    } catch (_) {
      // The PUT to storage failed on the way (no signal): try again later.
      throw const ApiException('network', status: 0, message: 'Upload failed');
    }
  }

  /// A call through SarvaMed, so neither side sees the other's number.
  /// [to] is customer or store. Null when calling isn't set up on the
  /// server (503 calling_not_configured, or an older server without it).
  Future<RiderCallRoute?> call(String id, String to) async {
    try {
      final r = _map(await client.send('POST', '/partner/orders/$id/call', body: {'to': to}));
      return RiderCallRoute(mode: '${r['mode'] ?? ''}', number: '${r['number'] ?? ''}');
    } on ApiException catch (e) {
      // Not set up (or an older server): no calls through SarvaMed. Other
      // refusals (call_failed, call_not_allowed, phone_missing) are thrown.
      if (e.code == 'calling_not_configured' || e.status == 404 || e.status == 501) return null;
      rethrow;
    }
  }

  /// Deliveries and pay for the week starting on [weekStart] (a Monday).
  /// Null from a server without earnings.
  Future<RiderWeek?> earnings(DateTime weekStart) async {
    try {
      return RiderWeek.fromJson(await client.getMap('/partner/earnings', query: {'weekStart': ymd(weekStart)}));
    } on ApiException catch (e) {
      if (e.status == 404 || e.status == 503 || e.status == 501) return null;
      rethrow;
    }
  }

  static Future<T> _once<T>(String? key, Future<T> Function() action) => key == null ? action() : withIdempotencyKey(key, action);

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

  /// The same address at another map point.
  RiderPlace at(double lat, double lng) => RiderPlace(line: line, area: area, city: city, pincode: pincode, lat: lat, lng: lng);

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
    this.pickupPoint,
    this.dropPoint,
    this.proofPending = false,
    this.proofRejectedNote,
    this.failedReason,
    this.pay = 0,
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
      pickupPoint: _point(j['pickup']),
      dropPoint: _point(j['drop']),
      proofPending: j['proofPending'] == true || j['pendingApproval'] == true,
      proofRejectedNote: _text(j['proofRejectedNote']),
      failedReason: j['deliveryFailed'] is Map ? '${(j['deliveryFailed'] as Map)['reason'] ?? 'other'}' : null,
      pay: j['pay'] is num ? (j['pay'] as num).toInt() : 0,
    );
  }

  static String? _text(Object? v) => v is String && v.trim().isNotEmpty ? v.trim() : null;

  static (double, double)? _point(Object? v) {
    if (v is! Map) return null;
    final lat = v['lat'], lng = v['lng'];
    return lat is num && lng is num ? (lat.toDouble(), lng.toDouble()) : null;
  }

  static const activeStatuses = {'approved', 'paid', 'packed', 'out_for_delivery'};

  /// The same delivery at another status (the app runs ahead of the server
  /// while an action waits to be sent).
  RiderJob withStatus(String next) => RiderJob(
        id: id,
        status: next,
        customerName: customerName,
        customerPhone: customerPhone,
        drop: drop,
        itemCount: itemCount,
        amountToCollect: amountToCollect,
        paymentMethod: paymentMethod,
        storeName: storeName,
        storePhone: storePhone,
        store: store,
        cashCollected: cashCollected,
        assignmentStatus: assignmentStatus,
        offerExpiresAt: offerExpiresAt,
        pickupPoint: pickupPoint,
        dropPoint: dropPoint,
        proofPending: proofPending,
        proofRejectedNote: proofRejectedNote,
        failedReason: failedReason,
        pay: pay,
      );

  /// Where to ride now: the store until the bag is picked up, then the
  /// customer. The server's map points win over the addresses' own.
  RiderPlace get nextStop {
    final toStore = stage != RiderStage.onTheWay;
    final place = toStore ? store : drop;
    final point = toStore ? pickupPoint : dropPoint;
    return point == null ? place : place.at(point.$1, point.$2);
  }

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

  /// The store's and the customer's map points, when the server has them.
  final (double, double)? pickupPoint, dropPoint;

  /// Handed over with photos instead of the code; the store hasn't approved it yet.
  final bool proofPending;

  /// The pharmacy didn't accept the photos (why); the delivery is mine again.
  final String? proofRejectedNote;

  /// Marked "Can't deliver", with the reason.
  final String? failedReason;

  /// What this delivery pays me, in paise (0 where pay isn't set up).
  final int pay;

  /// Waiting for me to accept or decline.
  bool get isOffer => assignmentStatus == 'offered';

  /// Mine to deliver (accepted, or from a server without offers).
  bool get isMine => !isOffer && stage != RiderStage.done;

  RiderStage get stage => proofPending || failedReason != null ? RiderStage.done : switch (status) {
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
    this.earnings = 0,
    this.onlineMinutes = 0,
    this.shiftStartedAt,
    this.pendingApproval = 0,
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
      earnings: n(j['earnings']),
      onlineMinutes: n(j['onlineMinutes']),
      shiftStartedAt: DateTime.tryParse('${j['shiftStartedAt'] ?? ''}')?.toLocal(),
      pendingApproval: n(j['pendingApproval']),
    );
  }

  final int deliveriesDone;
  final String cashCollected;
  final String cashToHandOver;
  final int cashToHandOverOrders;
  final int activeDeliveries;
  final int maxActiveDeliveries;
  final bool online;

  /// Pay earned today, in paise (0 where pay isn't set up).
  final int earnings;

  /// Minutes Available today, and when today's shift began.
  final int onlineMinutes;
  final DateTime? shiftStartedAt;

  /// Handed over with photos, waiting for the pharmacy to approve.
  final int pendingApproval;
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
    this.pay = 0,
    this.proofPending = false,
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
        pay: j['pay'] is num ? (j['pay'] as num).toInt() : 0,
        proofPending: j['proofPending'] == true || j['pendingApproval'] == true,
      );

  final String id;
  final DateTime? deliveredAt;
  final String area, pincode, storeName, paymentMethod, cashCollected, cashDue;
  final bool cashMismatch, handedOver;

  /// What this delivery paid me, in paise (0 where pay isn't set up).
  final int pay;

  /// Handed over with photos; waiting for the store to approve.
  final bool proofPending;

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

/// How a call through SarvaMed goes: "bridge" (dial [number]) or
/// "callback" (SarvaMed rings me now).
class RiderCallRoute {
  const RiderCallRoute({required this.mode, this.number = ''});
  final String mode;
  final String number;
  bool get dial => mode == 'bridge' && number.isNotEmpty;
}

/// One week of deliveries and pay (GET /partner/earnings).
class RiderWeek {
  const RiderWeek({required this.weekStart, this.deliveries = 0, this.earnings = 0, this.perDay = const []});

  factory RiderWeek.fromJson(Map<String, dynamic> j) {
    int n(Object? v) => v is num ? v.toInt() : 0;
    final start = DateTime.tryParse('${j['weekStart'] ?? ''}') ?? DateTime(2000);
    return RiderWeek(
      weekStart: DateTime(start.year, start.month, start.day),
      deliveries: n(j['deliveries']),
      earnings: n(j['earnings']),
      perDay: [
        for (final d in (j['perDay'] is List ? j['perDay'] as List : const []))
          if (d is Map && DateTime.tryParse('${d['date']}') != null)
            RiderDay(date: DateTime.parse('${d['date']}'), deliveries: n(d['deliveries']), earnings: n(d['earnings'])),
      ],
    );
  }

  final DateTime weekStart;
  final int deliveries;

  /// In paise.
  final int earnings;
  final List<RiderDay> perDay;
}

class RiderDay {
  const RiderDay({required this.date, this.deliveries = 0, this.earnings = 0});
  final DateTime date;
  final int deliveries;
  final int earnings;
}

/// The Monday of [day]'s week.
DateTime weekStartOf(DateTime day) {
  final d = DateTime(day.year, day.month, day.day);
  return d.subtract(Duration(days: d.weekday - DateTime.monday));
}

/// "2026-12-21".
String ymd(DateTime d) => '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

/// 15550 paise as "₹155.50", 15000 as "₹150".
String rupeesFromPaise(int paise) => rupees((paise / 100).toStringAsFixed(2));

/// Whether the phone reaches the server, learned from the rider's own calls
/// (no connectivity plugin): a network error says offline, any answer says
/// online again.
class RiderConnection extends ValueNotifier<bool> {
  RiderConnection() : super(true);
}

class _ReportingClient extends ApiClient {
  _ReportingClient(this._inner, this._connection);
  final ApiClient _inner;
  final RiderConnection _connection;

  @override
  Future<Object?> send(String method, String path, {Map<String, Object?>? query, Object? body}) async {
    try {
      final r = await _inner.send(method, path, query: query, body: body);
      _connection.value = true;
      return r;
    } on ApiException catch (e) {
      _connection.value = e.code != 'network';
      rethrow;
    }
  }
}
