import 'dart:async';

import '../../core/api/api_client.dart';
import '../../core/api/http_api.dart' show kIdempotencyKeyZone;

/// The rider's API on sample data: what the app shows in sample mode, and
/// what the tests drive. Seal codes are on the sample bags (the server keeps
/// them; riders are never sent one); every customer's delivery code is 4821.
/// One new delivery is offered and lapses after [offerSeconds].
///
/// [calling]: masked calls are set up (else 503 calling_not_configured).
/// [payPerDelivery]: what each delivery pays in paise (0: pay isn't set up).
class RiderSampleApi extends ApiClient {
  RiderSampleApi({
    DateTime Function()? clock,
    bool withOffer = true,
    bool withJobs = true,
    this.calling = true,
    this.payPerDelivery = 4000,
    this.callMode = 'callback',
  }) : _clock = clock ?? DateTime.now {
    final now = _clock();
    _jobs = [
      if (withOffer)
        {
          'publicId': 'a93cd410-7e21-4b8f-8d55-1a2b3c4d5e6f', // i18n: keep
          'status': 'packed',
          'assignmentStatus': 'offered',
          'offerExpiresAt': now.add(const Duration(seconds: offerSeconds)).toUtc().toIso8601String(),
          'customerName': 'Meena', // i18n: keep
          'customerPhone': '99XXXXX402', // i18n: keep
          'deliveryAddress': {'addressLine': '22 Shastri Nagar', 'area': 'Vidhyanagar', 'city': 'Bhavnagar', 'pincode': '364002', 'lat': 21.7700, 'lng': 72.1400}, // i18n: keep
          'itemCount': 1,
          'amountToCollect': '240.00',
          'paymentMethod': 'cash',
          'sealCode': 'SM-9PL4X',
          'store': _store,
        },
      if (withJobs) ...[
      {
        'publicId': 'b26aa809-4f89-41d3-9a0c-0305e82c3301', // i18n: keep
        'status': 'out_for_delivery',
        'assignmentStatus': 'accepted',
        'customerName': 'Asha', // i18n: keep
        'customerPhone': '98XXXXX210', // i18n: keep
        'deliveryAddress': {'addressLine': '12 Crescent Road', 'area': 'Kaliyabid', 'city': 'Bhavnagar', 'pincode': '364002', 'lat': 21.7520, 'lng': 72.1440}, // i18n: keep
        'pickup': {'lat': 21.7645, 'lng': 72.1519},
        'drop': {'lat': 21.7521, 'lng': 72.1442},
        'itemCount': 3,
        'amountToCollect': '155.50',
        'paymentMethod': 'cash',
        'sealCode': 'SM-7K2Q9',
        'store': _store,
      },
      {
        'publicId': 'c41be221-8a10-4c55-b0f2-6f3e91d2a7b4', // i18n: keep
        'status': 'packed',
        'assignmentStatus': 'accepted',
        'customerName': 'Ravi', // i18n: keep
        'customerPhone': '97XXXXX118', // i18n: keep
        'deliveryAddress': {'addressLine': '4 Gandhi Nagar', 'area': 'Waghawadi Road', 'city': 'Bhavnagar', 'pincode': '364001'}, // i18n: keep
        'pickup': {'lat': 21.7645, 'lng': 72.1519},
        'drop': null,
        'itemCount': 2,
        'amountToCollect': '0.00',
        'paymentMethod': 'online',
        'sealCode': 'SM-3HD8R',
        'store': _store,
      },
      ],
    ];
    _past = [
      _pastRow('d5f0a3c2-1b7e-4f60-9a1d-2c3b4d5e6f70', now.subtract(const Duration(hours: 2)), 'Kaliyabid', '364002', 'cash', '210.00', '210.00', false), // i18n: keep
      _pastRow('e6a1b4d3-2c8f-4071-8b2e-3d4c5e6f7081', now.subtract(const Duration(hours: 4)), 'Ghogha Circle', '364001', 'online', '0.00', '0.00', false), // i18n: keep
      _pastRow('f7b2c5e4-3d90-4182-9c3f-4e5d6f708192', now.subtract(const Duration(days: 1)), 'Sardarnagar', '364002', 'cash', '95.00', '90.00', true), // i18n: keep
    ];
  }

  static const _store = {
    'name': 'Shree Medical Store', // i18n: keep
    'mobile': '9000000002',
    'address': {'addressLine': '1 Test Road', 'area': 'Kaliyabid', 'city': 'Bhavnagar', 'pincode': '364001', 'lat': 21.7645, 'lng': 72.1519}, // i18n: keep
  };

  static const deliveryCode = '4821';

  /// How long the sample offer stays open.
  static const offerSeconds = 90;

  /// Every order body sent to the rider, for tests.
  final List<Map<String, dynamic>> views = [];

  /// Every code typed at pickup, for tests.
  final List<String> pickupCodes = [];

  /// When true every call fails as if the phone had no internet.
  bool offline = false;

  /// Every offer turned down, as (id, reason, note).
  final List<(String, String, String?)> declined = [];

  final DateTime Function() _clock;
  late final List<Map<String, dynamic>> _jobs;
  late final List<Map<String, dynamic>> _past;
  bool online = false;

  /// Every position sent, for tests.
  final List<(double, double)> sentLocations = [];

  /// Every call made, as "METHOD /path", for tests.
  final List<String> calls = [];

  /// Masked calling is set up.
  bool calling;

  /// "callback" (SarvaMed rings the rider, as Exotel does) or "bridge" (a
  /// number to dial).
  String callMode;

  /// Deliveries handed over with photos, kept for [rejectProof].
  final Map<String, Map<String, dynamic>> _proofJobs = {};

  /// The pharmacy turns the photos down: the delivery is the rider's again
  /// (out for delivery) with [note], for tests.
  void rejectProof(String id, String note) {
    final j = _proofJobs.remove(id);
    if (j == null) return;
    j
      ..['proofPending'] = false
      ..['proofRejectedNote'] = note
      ..['status'] = 'out_for_delivery';
    _past.removeWhere((p) => p['publicId'] == id);
    _jobs.add(j);
  }

  /// Paise per delivery; 0 means pay isn't set up.
  int payPerDelivery;

  /// Every Idempotency-Key sent with an action, as "path key", for tests.
  final List<String> idempotencyKeys = [];

  /// The answer to each action already done, by its key (a retry gets it again).
  final Map<String, Object?> _doneKeys = {};

  /// Every failed delivery, as the body sent, for tests.
  final List<Map<String, Object?>> failures = [];

  /// Every proof of delivery, as the body sent, for tests.
  final List<Map<String, Object?>> proofs = [];

  /// Every masked call asked for, as (order id, to).
  final List<(String, String)> callsAsked = [];

  /// Files "uploaded" (presigned), for tests.
  final List<String> uploads = [];

  DateTime? _shiftStartedAt;

  /// The next keyed action is done, but its answer is lost on the way back
  /// (as on a weak signal), for tests.
  bool dropNextAnswer = false;

  /// A store offers me one more delivery (as a push would announce), for tests.
  void addOffer(String id) {
    _jobs.insert(0, {
      'publicId': id,
      'status': 'packed',
      'assignmentStatus': 'offered',
      'offerExpiresAt': _clock().add(const Duration(seconds: offerSeconds)).toUtc().toIso8601String(),
      'customerName': 'Kiran', // i18n: keep
      'customerPhone': '96XXXXX550', // i18n: keep
      'deliveryAddress': {'addressLine': '9 Station Road', 'area': 'Ghogha Circle', 'city': 'Bhavnagar', 'pincode': '364001'}, // i18n: keep
      'itemCount': 2,
      'amountToCollect': '0.00',
      'paymentMethod': 'online',
      'sealCode': 'SM-2WQ7Z',
      'store': _store,
    });
  }

  Map<String, dynamic> _pastRow(String id, DateTime at, String area, String pin, String method, String took, String due, bool handed) => {
        'publicId': id,
        'deliveredAt': at.toUtc().toIso8601String(),
        'area': area,
        'pincode': pin,
        'storeName': _store['name'],
        'paymentMethod': method,
        'cashCollected': took,
        'cashDue': due,
        'cashMismatch': took != due,
        'handedOver': handed,
        'pay': payPerDelivery,
      };

  Map<String, dynamic> _job(String id) {
    for (final j in _jobs) {
      if (j['publicId'] == id) return j;
    }
    throw fakeError(404, 'not_found', 'Order not found'); // i18n: keep
  }

  /// What a rider is sent: never the seal code.
  Map<String, dynamic> _view(Map<String, dynamic> j) {
    final v = {...j, 'pay': payPerDelivery}..remove('sealCode');
    views.add(v);
    return v;
  }

  bool _lapsed(Map<String, dynamic> j) {
    if (j['assignmentStatus'] != 'offered') return false;
    final at = DateTime.tryParse('${j['offerExpiresAt'] ?? ''}');
    return at != null && !at.isAfter(_clock());
  }

  /// Offers that ran out go back to the store.
  void _dropLapsed() => _jobs.removeWhere(_lapsed);

  @override
  Future<Object?> send(String method, String path, {Map<String, Object?>? query, Object? body}) async {
    if (offline) throw fakeError(0, 'network', 'No connection'); // i18n: keep
    calls.add('$method ${path.split('?').first}');
    // Actions with a key are done once: a retry gets the first answer.
    final key = method == 'POST' ? Zone.current[kIdempotencyKeyZone] as String? : null;
    if (key != null) {
      idempotencyKeys.add('$path $key');
      if (_doneKeys.containsKey(key)) return _doneKeys[key];
      final r = await _route(method, path, query: query, body: body);
      _doneKeys[key] = r;
      if (dropNextAnswer) {
        dropNextAnswer = false;
        throw fakeError(0, 'network', 'Connection lost'); // i18n: keep
      }
      return r;
    }
    return _route(method, path, query: query, body: body);
  }

  Future<Object?> _route(String method, String path, {Map<String, Object?>? query, Object? body}) async {
    final b = body is Map ? body : const {};
    final parts = path.split('?').first.split('/').where((s) => s.isNotEmpty).toList();
    _dropLapsed();
    if (method == 'GET' && path == '/partner/orders') {
      return {
        'items': [
          for (final j in _jobs)
            {
              'publicId': j['publicId'],
              'status': j['status'],
              'itemCount': j['itemCount'],
              'assignmentStatus': j['assignmentStatus'],
              if (j['offerExpiresAt'] != null) 'offerExpiresAt': j['offerExpiresAt'],
            },
        ],
        'page': 1,
        'total': _jobs.length,
      };
    }
    if (method == 'GET' && parts.length == 3 && parts[1] == 'orders') return _view(_job(parts[2]));
    if (method == 'POST' && parts.length == 4 && parts[3] == 'accept') {
      final j = _job(parts[2]);
      if (j['assignmentStatus'] != 'offered') throw fakeError(409, 'offer_not_open', 'This offer is no longer open'); // i18n: keep
      j['assignmentStatus'] = 'accepted';
      j.remove('offerExpiresAt');
      return _view(j);
    }
    if (method == 'POST' && parts.length == 4 && parts[3] == 'decline') {
      final j = _job(parts[2]);
      if (j['assignmentStatus'] != 'offered') throw fakeError(409, 'offer_not_open', 'This offer is no longer open'); // i18n: keep
      final reason = '${b['reason'] ?? ''}';
      if (!const {'too_far', 'busy', 'other'}.contains(reason)) throw fakeError(422, 'validation_failed', 'Unknown reason'); // i18n: keep
      declined.add((parts[2], reason, b['note'] as String?));
      _jobs.remove(j);
      return {'ok': true};
    }
    if (method == 'POST' && parts.length == 4 && parts[3] == 'pickup') {
      final j = _job(parts[2]);
      if (j['assignmentStatus'] == 'offered') throw fakeError(409, 'offer_not_accepted', 'Accept the delivery first'); // i18n: keep
      pickupCodes.add('${b['sealCode']}');
      if (j['status'] != 'packed') throw fakeError(409, 'invalid_status_change', 'Not ready for pickup'); // i18n: keep
      if ('${b['sealCode']}'.trim().toUpperCase() != j['sealCode']) throw fakeError(400, 'seal_mismatch', 'The seal code does not match'); // i18n: keep
      j['status'] = 'out_for_delivery';
      return _view(j);
    }
    if (method == 'POST' && parts.length == 4 && parts[3] == 'deliver') {
      final j = _job(parts[2]);
      if (j['status'] != 'out_for_delivery') throw fakeError(409, 'invalid_status_change', 'Not on the way'); // i18n: keep
      if (j['proofPending'] == true) throw fakeError(409, 'proof_pending', 'A photo proof is waiting for approval'); // i18n: keep
      if (b['deliveryCode'] != deliveryCode) throw fakeError(400, 'invalid_delivery_code', 'The delivery code is not correct'); // i18n: keep
      final cash = j['paymentMethod'] == 'cash';
      if (cash && b['cashCollected'] != true) throw fakeError(400, 'cash_not_collected', 'Collect the cash first'); // i18n: keep
      final due = '${j['amountToCollect']}';
      final took = cash ? (double.tryParse('${b['cashAmount'] ?? due}') ?? 0).toStringAsFixed(2) : '0.00';
      j['status'] = 'delivered';
      j['amountToCollect'] = '0.00';
      if (cash) j['cashCollected'] = took;
      _jobs.remove(j);
      _past.insert(0, {
        ..._pastRow(j['publicId'] as String, _clock(), '${(j['deliveryAddress'] as Map)['area']}', '${(j['deliveryAddress'] as Map)['pincode']}',
            '${j['paymentMethod']}', took, cash ? due : '0.00', false),
      });
      return _view(j);
    }
    if (method == 'POST' && parts.length == 4 && parts[3] == 'failed') {
      final j = _job(parts[2]);
      if (j['status'] != 'out_for_delivery') throw fakeError(409, 'invalid_status_change', 'Not on the way'); // i18n: keep
      if (!const {'not_home', 'wrong_address', 'refused', 'unreachable', 'other'}.contains(b['reason'])) {
        throw fakeError(422, 'validation_failed', 'Unknown reason'); // i18n: keep
      }
      failures.add({'id': parts[2], ...Map<String, Object?>.from(b)});
      j['status'] = 'delivery_failed';
      j['deliveryFailed'] = {'reason': b['reason'], 'at': _clock().toUtc().toIso8601String()};
      _jobs.remove(j);
      return _view(j);
    }
    if (method == 'POST' && parts.length == 4 && parts[3] == 'proof') {
      final j = _job(parts[2]);
      if (j['status'] != 'out_for_delivery') throw fakeError(409, 'invalid_status_change', 'Not on the way'); // i18n: keep
      final keys = b['fileKeys'];
      if (keys is! List || keys.isEmpty) throw fakeError(422, 'validation_failed', 'A photo is needed'); // i18n: keep
      final cash = j['paymentMethod'] == 'cash';
      if (!cash && b['cashAmount'] is num && (b['cashAmount'] as num) > 0) {
        throw fakeError(400, 'invalid_amount', 'This order was paid online'); // i18n: keep
      }
      proofs.add({'id': parts[2], ...Map<String, Object?>.from(b)});
      final due = '${j['amountToCollect']}';
      final took = cash && b['cashAmount'] is num ? ((b['cashAmount'] as num) / 100).toStringAsFixed(2) : '0.00';
      j['proofPending'] = true;
      _jobs.remove(j);
      _proofJobs[j['publicId'] as String] = j;
      final drop = j['deliveryAddress'] as Map;
      _past.insert(0, {
        ..._pastRow(j['publicId'] as String, _clock(), '${drop['area']}', '${drop['pincode']}', '${j['paymentMethod']}', took, cash ? due : '0.00', false),
        'proofPending': true,
        'pendingApproval': true,
      });
      return {..._view(j), 'proofPending': true};
    }
    if (method == 'POST' && parts.length == 4 && parts[3] == 'call') {
      final j = _job(parts[2]);
      final to = '${b['to']}';
      if (!calling) throw fakeError(503, 'calling_not_configured', 'Calling is not set up'); // i18n: keep
      if (j['assignmentStatus'] == 'offered') throw fakeError(409, 'call_not_allowed', 'Accept the order first'); // i18n: keep
      callsAsked.add((parts[2], to));
      if (callMode == 'callback') return {'mode': 'callback'};
      return {'mode': 'bridge', 'number': to == 'store' ? '08040001111' : '08040002222', 'order': j['publicId']};
    }
    if (method == 'POST' && path == '/uploads/presign') {
      final n = uploads.length + 1;
      uploads.add('${b['purpose']}');
      return {'uploadUrl': 'sample://upload/$n', 'method': 'PUT', 'fileKey': 'proof/sample-$n.jpg'};
    }
    if (method == 'GET' && path == '/partner/earnings') {
      final start = DateTime.tryParse('${query?['weekStart'] ?? ''}');
      if (start == null) throw fakeError(422, 'validation_failed', 'weekStart is needed'); // i18n: keep
      final days = [
        for (var i = 0; i < 7; i++) DateTime(start.year, start.month, start.day + i),
      ];
      final perDay = [
        for (final d in days)
          () {
            final rows = _past.where((p) {
              if (p['proofPending'] == true) return false;
              final at = DateTime.parse(p['deliveredAt'] as String).toLocal();
              return at.year == d.year && at.month == d.month && at.day == d.day;
            }).toList();
            return {
              'date': _ymd(d),
              'deliveries': rows.length,
              'earnings': rows.fold<int>(0, (a, p) => a + ((p['pay'] as int?) ?? 0)),
            };
          }(),
      ];
      return {
        'weekStart': _ymd(start),
        'deliveries': perDay.fold<int>(0, (a, d) => a + (d['deliveries'] as int)),
        'earnings': perDay.fold<int>(0, (a, d) => a + (d['earnings'] as int)),
        'perDay': perDay,
      };
    }
    if (method == 'POST' && path == '/partner/availability') {
      online = b['online'] == true;
      if (online) _shiftStartedAt ??= _clock();
      return {'ok': true};
    }
    if (method == 'POST' && path == '/partner/location') {
      sentLocations.add(((b['lat'] as num).toDouble(), (b['lng'] as num).toDouble()));
      return {'ok': true};
    }
    if (method == 'GET' && path == '/partner/today') {
      final now = _clock();
      final today = _past.where((p) {
        final at = DateTime.parse(p['deliveredAt'] as String).toLocal();
        return at.year == now.year && at.month == now.month && at.day == now.day;
      }).toList();
      double sum(Iterable<Map<String, dynamic>> rows) => rows.fold(0.0, (a, p) => a + (double.tryParse('${p['cashCollected']}') ?? 0));
      final held = _past.where((p) => p['paymentMethod'] == 'cash' && p['handedOver'] != true);
      return {
        'date': '${now.year}-${now.month.toString().padLeft(2, '0')}-${now.day.toString().padLeft(2, '0')}',
        'deliveriesDone': today.length,
        'cashCollected': sum(today).toStringAsFixed(2),
        'cashToHandOver': sum(held).toStringAsFixed(2),
        'cashToHandOverOrders': held.length,
        'activeDeliveries': _jobs.where((j) => j['assignmentStatus'] != 'offered').length,
        'maxActiveDeliveries': 2,
        'online': online,
        'earnings': today.where((p) => p['proofPending'] != true).fold<int>(0, (a, p) => a + ((p['pay'] as int?) ?? 0)),
        'onlineMinutes': _shiftStartedAt == null ? 0 : _clock().difference(_shiftStartedAt!).inMinutes,
        'shiftStartedAt': _shiftStartedAt?.toUtc().toIso8601String(),
        'pendingApproval': _past.where((p) => p['proofPending'] == true).length,
      };
    }
    if (method == 'GET' && path == '/partner/history') {
      final page = (query?['page'] as int?) ?? 1;
      final size = (query?['pageSize'] as int?) ?? 20;
      final rows = _past.skip((page - 1) * size).take(size).toList();
      return {'items': rows, 'page': page, 'pageSize': size, 'total': _past.length};
    }
    throw fakeError(404, 'not_found', 'No such route in the rider sample'); // i18n: keep
  }
}

String _ymd(DateTime d) => '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';
