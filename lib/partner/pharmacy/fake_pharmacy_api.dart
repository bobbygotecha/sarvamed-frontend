import 'dart:math';

import '../../core/api/api_client.dart';
import '../admin/fake_admin_api.dart';

/// The sample server of the Partner app: a store's orders, riders and
/// catalogue in memory, following the server's rules for each step; for the
/// role `admin`, the SarvaMed team's `/admin/*` routes ([FakeAdminServer]).
/// Used in sample mode and by the tests.
class FakePartnerApi extends ApiClient {
  FakePartnerApi({this.role = 'medical', DateTime Function()? clock}) : _clock = clock ?? DateTime.now {
    _seed();
  }

  final String role;
  final DateTime Function() _clock;
  final List<Map<String, dynamic>> _orders = [];
  final _rng = Random(7);
  Map<String, dynamic> _store = {};

  /// Calls made, as "METHOD /path" (for tests).
  final List<String> calls = [];

  /// Bodies of the calls made, in the same order (for tests).
  final List<Map<String, dynamic>> bodies = [];

  /// Masked calling set up on the server; off, `/medical/orders/{id}/call`
  /// answers 503 calling_not_configured (tests).
  bool callingConfigured = true;

  /// What `GET /app/version` answers (tests change it); null answers 404.
  Map<String, dynamic>? appVersionInfo = {'latest': '0.0.0', 'minimum': '0.0.0', 'forceUpdate': false, 'updateUrl': null};

  /// What `GET /support` answers; null answers 404.
  Map<String, dynamic>? support = {
    'phone': '+917940001234',
    'whatsapp': '+917940001234',
    'email': 'partners@sarvamed.in',
    'hours': '8 am to 10 pm',
  };

  /// Stores, riders and orders of every store, for the admin screens.
  late final FakeAdminServer admin = FakeAdminServer(clock: _clock);

  DateTime get _now => _clock().toUtc();
  String _ago(int minutes) => _now.subtract(Duration(minutes: minutes)).toIso8601String();

  void _seed() {
    Map<String, dynamic> order(String id, String status, int minutes, String patient,
            {List<Map<String, dynamic>> items = const [], String pay = '', Map<String, dynamic>? partner, String seal = ''}) =>
        {
          'publicId': id,
          'kind': 'prescription',
          'status': status,
          'createdAt': _ago(minutes),
          'updatedAt': _ago(minutes ~/ 2),
          'patientName': patient,
          'patient': {'id': 1, 'name': patient},
          'customer': {'name': patient, 'mobile': '9876543210'},
          'deliveryAddress': {'addressLine': '12 Crescent Road', 'area': 'Kaliyabid', 'city': 'Bhavnagar', 'pincode': '364002'},
          'notes': status == 'uploaded' ? 'Please call before delivery' : '',
          'fileCount': 2,
          'items': items,
          'itemCount': items.length,
          'paymentMethod': pay,
          'paymentStatus': status == 'paid' || status == 'packed' || status == 'delivered' ? 'paid' : 'unpaid',
          'totalAmount': _total(items, '20.00'),
          'deliveryFee': items.isEmpty ? '0.00' : '20.00',
          'hasInvoice': false,
          if (partner != null) 'partner': partner,
          if (seal.isNotEmpty) 'sealCode': seal,
          if (status != 'uploaded') 'pharmacistName': 'R. Mehta',
          if (status != 'uploaded') 'pharmacistRegNo': 'GJ-12345',
        };
    final lines = [
      {'id': 11, 'medicineName': 'Dolo 650', 'medicineId': 1, 'qty': 10, 'price': '2.80', 'status': 'available', 'lineTotal': '28.00'},
      {'id': 12, 'medicineName': 'Azithral 500', 'medicineId': 2, 'qty': 3, 'price': '23.50', 'status': 'available', 'lineTotal': '70.50'},
    ];
    _orders.addAll([
      order('a1f3c9e2-0001-4c1a-9a51-000000000001', 'uploaded', 8, 'Asha Patel'),
      order('b7d2e4f1-0002-4c1a-9a51-000000000002', 'uploaded', 2, 'Ravi Shah'),
      order('c3e9a7b4-0003-4c1a-9a51-000000000003', 'verified', 15, 'Meena Joshi')
        ..['prescriptionRead'] = {
          'status': 'done',
          'doctorName': 'Dr. A. Mehta',
          'date': '20/12/2026',
          'medicines': [
            {
              'name': 'Pan',
              'strength': '40mg',
              'quantity': '15',
              'match': {'medicineId': 3, 'name': 'Pan 40', 'strength': '40mg', 'price': '155.00', 'mrp': '170.00', 'rxRequired': true},
            },
            {'name': 'Vitamin syrup', 'strength': '', 'quantity': '1 bottle', 'match': null},
          ],
        },
      order('d8b1c6e3-0004-4c1a-9a51-000000000004', 'quoted', 30, 'Kiran Desai', items: lines),
      order('e2f7d9a1-0005-4c1a-9a51-000000000005', 'approved', 45, 'Farhan Ali', items: lines, pay: 'cash'),
      order('f6a4b2c8-0006-4c1a-9a51-000000000006', 'paid', 50, 'Nisha Rao', items: lines, pay: 'online'),
      order('a9c5e1d7-0007-4c1a-9a51-000000000007', 'packed', 70, 'Vikram Singh',
          items: lines, pay: 'online', partner: {'id': 21, 'name': 'Suresh Kumar', 'mobile': '9812345678', 'assignmentStatus': 'accepted'}, seal: 'SM-7K2Q9'),
      // A rider said no: the store assigns another.
      order('d5f9b3c7-0010-4c1a-9a51-000000000010', 'paid', 40, 'Sunita Verma', items: lines, pay: 'online')
        ..['lastDecline'] = {'partnerName': 'Imran Shaikh', 'reason': 'too_far', 'at': _ago(3)},
      order('b4d8f2a6-0008-4c1a-9a51-000000000008', 'delivered', 1500, 'Pooja Mehta', items: lines, pay: 'online'),
      order('c7d1e5f9-0014-4c1a-9a51-000000000014', 'delivered', 180, 'Neel Trivedi', items: lines, pay: 'cash'),
      // The rider could not deliver: the store sends it again or cancels.
      order('e8c2a4f6-0012-4c1a-9a51-000000000012', 'delivery_failed', 95, 'Rohan Gupta',
          items: lines, pay: 'cash', partner: {'id': 22, 'name': 'Imran Shaikh', 'mobile': '9823456789', 'assignmentStatus': 'accepted'}, seal: 'SM-4D8P1')
        ..['events'] = [
          {'event': 'delivery_failed', 'at': _ago(6), 'data': {'reason': 'customer_not_reachable', 'note': 'Called three times, no answer'}},
        ],
      // The rider left it with a neighbour and sent photos: the store approves.
      order('f3b7d1e9-0013-4c1a-9a51-000000000013', 'out_for_delivery', 80, 'Kavya Iyer',
          items: lines, pay: 'online', partner: {'id': 21, 'name': 'Suresh Kumar', 'mobile': '9812345678', 'assignmentStatus': 'accepted'}, seal: 'SM-9T3L6')
        ..['proofPending'] = true
        ..['proof'] = {
          'photos': ['sample://proof/1', 'sample://proof/2'],
          'reason': 'given_to_neighbour',
          'note': 'Flat 12B, Mrs. Shah',
          'at': _ago(4),
        },
      order('c1e5a9b3-0009-4c1a-9a51-000000000009', 'rejected', 2000, 'Arjun Nair')..['rejectReason'] = {'code': 'unclear_image'},
    ]);
    _store = {
      'id': 1,
      'name': 'Shree Medical Store',
      'ownerName': 'R. Mehta',
      'mobile': '9898989898',
      'locationDetails': {'addressLine': 'Waghawadi Road', 'city': 'Bhavnagar', 'pincode': '364002'},
      'pincodes': ['364002', '364001', '364003'],
      'isOpen': true,
      'opensAt': '09:00',
      'closesAt': '22:00',
    };
  }

  /// A new prescription comes in (tests, and the sample website's demo).
  /// Returns its id.
  String addNewPrescription({String patient = 'Lata Iyer'}) {
    final n = _orders.length + 1;
    final id = 'e7a1c3f5-${n.toString().padLeft(4, '0')}-4c1a-9a51-${n.toString().padLeft(12, '0')}';
    _orders.add({
      'publicId': id,
      'kind': 'prescription',
      'status': 'uploaded',
      'createdAt': _ago(0),
      'updatedAt': _ago(0),
      'patientName': patient,
      'patient': {'id': 2, 'name': patient},
      'customer': {'name': patient, 'mobile': '9876501234'},
      'deliveryAddress': {'addressLine': '4 Station Road', 'city': 'Bhavnagar', 'pincode': '364001'},
      'notes': '',
      'fileCount': 1,
      'items': const <Map<String, dynamic>>[],
      'itemCount': 0,
      'paymentMethod': '',
      'paymentStatus': 'unpaid',
      'totalAmount': '0.00',
      'deliveryFee': '0.00',
      'hasInvoice': false,
    });
    return id;
  }

  static const _riders = [
    {'id': 21, 'name': 'Suresh Kumar', 'mobile': '9812345678', 'online': true},
    {'id': 22, 'name': 'Imran Shaikh', 'mobile': '9823456789', 'online': true},
    {'id': 23, 'name': 'Deepak Patel', 'mobile': '9834567890'},
  ];

  static const _catalogue = [
    {'id': 1, 'name': 'Dolo 650', 'strength': '650mg', 'packSize': '15 tablets', 'price': '28.00', 'mrp': '32.00'},
    {'id': 2, 'name': 'Azithral 500', 'strength': '500mg', 'packSize': '3 tablets', 'price': '70.50', 'mrp': '78.00'},
    {'id': 3, 'name': 'Pan 40', 'strength': '40mg', 'packSize': '15 tablets', 'price': '155.00', 'mrp': '170.00'},
    {'id': 4, 'name': 'Paracetamol 500', 'strength': '500mg', 'packSize': '10 tablets', 'price': '12.00', 'mrp': '15.00'},
    {'id': 5, 'name': 'Cetirizine 10', 'strength': '10mg', 'packSize': '10 tablets', 'price': '18.00', 'mrp': '20.00'},
  ];

  /// Same salt and strength, by catalogue id (not in price order: the app sorts).
  static const _substitutes = {
    1: [
      {'medicineId': 31, 'name': 'Crocin 650', 'strength': '650mg', 'form': 'Tablet', 'manufacturer': 'GSK', 'price': '2.40', 'mrp': '2.70', 'rxRequired': false},
      {'medicineId': 32, 'name': 'Paracetamol 650', 'strength': '650mg', 'form': 'Tablet', 'manufacturer': 'Jan Aushadhi', 'price': '1.10', 'mrp': '1.20', 'rxRequired': false},
      {'medicineId': 33, 'name': 'Calpol 650', 'strength': '650mg', 'form': 'Tablet', 'manufacturer': 'GSK', 'price': '2.60', 'mrp': '2.90', 'rxRequired': false},
    ],
    2: [
      {'medicineId': 34, 'name': 'Azee 500', 'strength': '500mg', 'form': 'Tablet', 'manufacturer': 'Cipla', 'price': '21.00', 'mrp': '24.00', 'rxRequired': true},
      {'medicineId': 35, 'name': 'Azithromycin 500', 'strength': '500mg', 'form': 'Tablet', 'manufacturer': 'Jan Aushadhi', 'price': '9.50', 'mrp': '10.00', 'rxRequired': true},
    ],
    3: [
      {'medicineId': 36, 'name': 'Pantocid 40', 'strength': '40mg', 'form': 'Tablet', 'manufacturer': 'Sun Pharma', 'price': '148.00', 'mrp': '165.00', 'rxRequired': true},
      {'medicineId': 37, 'name': 'Pantoprazole 40', 'strength': '40mg', 'form': 'Tablet', 'manufacturer': 'Jan Aushadhi', 'price': '45.00', 'mrp': '50.00', 'rxRequired': true},
    ],
  };

  static String _total(List<Map<String, dynamic>> items, String fee) {
    if (items.isEmpty) return '0.00';
    var p = (double.parse(fee) * 100).round();
    for (final i in items) {
      if (i['status'] == 'available') p += (double.parse('${i['price']}') * 100).round() * (i['qty'] as int);
    }
    return (p / 100).toStringAsFixed(2);
  }

  Map<String, dynamic> _statsToday() {
    final today = [
      for (final o in _orders)
        if (_now.difference(DateTime.parse('${o['createdAt']}')).inHours < 24) o,
    ];
    int count(String s) => today.where((o) => o['status'] == s).length;
    var revenue = 0;
    for (final o in today) {
      if (o['status'] == 'delivered') revenue += (double.parse('${o['totalAmount']}') * 100).round();
    }
    return {
      'orders': today.length,
      'delivered': count('delivered'),
      'cancelled': count('cancelled'),
      'rejected': count('rejected'),
      'revenue': revenue,
      'avgVerifyMinutes': 4.2,
      'avgPackMinutes': 11.5,
      'date': _now.toIso8601String().substring(0, 10),
    };
  }

  Map<String, dynamic> _find(String id) =>
      _orders.firstWhere((o) => o['publicId'] == id, orElse: () => throw fakeError(404, 'not_found', 'Order not found'));

  void _need(Map<String, dynamic> o, List<String> from) {
    if (!from.contains(o['status'])) throw fakeError(409, 'invalid_status_change', 'This order cannot do that now');
  }

  @override
  Future<Object?> send(String method, String path, {Map<String, Object?>? query, Object? body}) async {
    await Future<void>.delayed(Duration.zero);
    final m = method.toUpperCase();
    calls.add('$m $path');
    final b = body is Map ? Map<String, dynamic>.from(body) : <String, dynamic>{};
    bodies.add(b);
    final seg = path.split('?').first.split('/').where((s) => s.isNotEmpty).toList();

    if (m == 'GET' && path == '/me') {
      return {
        'role': role,
        'profile': switch (role) {
          'medical' => {'id': 1, 'name': _store['name']},
          'admin' => {'id': 1, 'name': 'Neha Shah'},
          _ => {'id': 21, 'name': 'Suresh Kumar'},
        },
      };
    }
    if (path.startsWith('/admin/')) {
      if (role != 'admin') throw fakeError(403, 'forbidden', 'Only the SarvaMed team can do this');
      return admin.handle(m, path, query, b);
    }
    if (m == 'POST' && path == '/devices') return {'ok': true};
    if (m == 'GET' && path == '/app/version') {
      final v = appVersionInfo;
      if (v == null) throw fakeError(404, 'not_found', 'Route not found');
      return Map<String, dynamic>.from(v);
    }
    if (m == 'GET' && path == '/support') {
      final v = support;
      if (v == null) throw fakeError(404, 'not_found', 'Route not found');
      return Map<String, dynamic>.from(v);
    }
    if (m == 'GET' && seg.length == 4 && seg[0] == 'medical' && seg[1] == 'catalogue' && seg[3] == 'substitutes') {
      return {
        'items': [
          for (final x in _substitutes[int.tryParse(seg[2])] ?? const <Map<String, Object>>[])
            {...x, 'pricePaise': (double.parse('${x['price']}') * 100).round(), 'mrpPaise': (double.parse('${x['mrp']}') * 100).round()},
        ],
      };
    }
    if (m == 'GET' && path == '/medical/stats/today') return _statsToday();
    if (path == '/medical/store/pause') {
      if (m == 'POST') {
        final mins = b['minutes'];
        if (mins is! int || mins < 1 || mins > 240) throw fakeError(400, 'validation_failed', 'Pause for 1 to 240 minutes');
        _store['pausedUntil'] = _now.add(Duration(minutes: mins)).toIso8601String();
      } else if (m == 'DELETE') {
        _store.remove('pausedUntil');
      }
      return Map<String, dynamic>.from(_store);
    }
    if (m == 'POST' && path == '/uploads/presign') {
      return {'fileKey': 'invoice/sample-${_rng.nextInt(99999)}.jpg', 'uploadUrl': 'sample://upload', 'method': 'PUT', 'headers': {}};
    }
    if (m == 'GET' && path == '/medicines') {
      final q = '${query?['q'] ?? ''}'.toLowerCase();
      return {
        'items': [
          for (final c in _catalogue)
            if ('${c['name']}'.toLowerCase().contains(q)) c,
        ],
      };
    }
    if (m == 'GET' && path == '/medical/partners') return {'items': _riders};
    if (path == '/medical/store') {
      if (m == 'PUT') {
        for (final k in ['isOpen', 'opensAt', 'closesAt']) {
          if (b.containsKey(k)) _store[k] = b[k];
        }
      }
      return Map<String, dynamic>.from(_store);
    }
    if (m == 'GET' && path.startsWith('/partner/orders')) return {'items': const []};
    if (seg.length >= 2 && seg[0] == 'medical' && seg[1] == 'orders') {
      if (seg.length == 2 && m == 'GET') {
        final status = query?['status'];
        final rows = [
          for (final o in _orders.reversed)
            if (status == null || o['status'] == status) Map<String, dynamic>.from(o),
        ];
        rows.sort((a, b) => '${b['createdAt']}'.compareTo('${a['createdAt']}'));
        return {'items': rows, 'page': 1, 'total': rows.length};
      }
      final o = _find(seg[2]);
      final action = seg.length > 3 ? seg[3] : '';
      switch ((m, action)) {
        case ('GET', ''):
          return Map<String, dynamic>.from(o);
        case ('GET', 'prescription-files'):
          return {
            'files': [
              for (var i = 1; i <= (o['fileCount'] as int); i++) {'position': i, 'url': 'sample://rx/$i', 'expiresIn': 300},
            ],
          };
        case ('POST', 'verify'):
          _need(o, ['uploaded']);
          o['status'] = 'verified';
          o['pharmacistName'] = b['pharmacistName'];
          o['pharmacistRegNo'] = b['pharmacistRegNo'];
          return Map<String, dynamic>.from(o);
        case ('POST', 'reject'):
          _need(o, ['uploaded']);
          o['status'] = 'rejected';
          o['rejectReason'] = {'code': b['reasonCode'], if (b['note'] != null) 'note': b['note']};
          return Map<String, dynamic>.from(o);
        case ('POST', 'quote'):
          _need(o, ['verified', 'quoted']);
          var n = 100;
          final items = [
            for (final i in (b['items'] as List? ?? const []))
              {...Map<String, dynamic>.from(i as Map), 'id': n++},
          ];
          final taken = <int>{};
          for (final i in items) {
            final f = i['substituteFor'];
            if (f == null) continue;
            if (f is! int || f < 0 || f >= items.length || items[f]['unavailable'] != true || !taken.add(f)) {
              throw fakeError(400, 'invalid_substitute', 'A substitute must stand in for one unavailable line');
            }
            i['replaces'] = items[f]['medicineName'];
            i['substituteForItemId'] = items[f]['id'];
            items[f]['replacedBy'] = i['medicineName'];
          }
          if (!items.any((i) => i['status'] == 'available')) {
            throw fakeError(400, 'no_available_items', 'At least one medicine must be available');
          }
          final fee = '${b['deliveryFee'] ?? '0'}';
          o
            ..['status'] = 'quoted'
            ..['items'] = items
            ..['itemCount'] = items.length
            ..['deliveryFee'] = double.parse(fee.isEmpty ? '0' : fee).toStringAsFixed(2)
            ..['totalAmount'] = _total(items, fee.isEmpty ? '0' : fee)
            ..['quoteExpiresAt'] = _now.add(Duration(minutes: (b['validForMinutes'] as int?) ?? 120)).toIso8601String();
          return Map<String, dynamic>.from(o);
        case ('POST', 'pack'):
          _need(o, ['paid', 'approved']);
          if (o['status'] == 'approved' && o['paymentMethod'] != 'cash') throw fakeError(409, 'payment_pending', 'This order is not paid yet');
          o['status'] = 'packed';
          o['sealCode'] = 'SM-${_rng.nextInt(90000) + 10000}';
          return {'sealCode': o['sealCode']};
        case ('POST', 'assign-partner'):
          _need(o, ['approved', 'paid', 'packed']);
          // The rider gets an offer and has to accept it.
          o['partner'] = {
            ...Map<String, dynamic>.from(_riders.firstWhere((r) => r['id'] == b['partnerId'], orElse: () => _riders.first)),
            'assignmentStatus': 'offered',
          };
          return Map<String, dynamic>.from(o);
        case ('POST', 'cancel'):
          _need(o, ['uploaded', 'verified', 'quoted', 'approved', 'paid', 'packed', 'out_for_delivery', 'delivery_failed']);
          o['status'] = 'cancelled';
          o['cancelledReason'] = b['reason'];
          return Map<String, dynamic>.from(o);
        case ('POST', 'invoice'):
          o['hasInvoice'] = true;
          return {'ocrStatus': 'done', 'ocrText': ''};
        case ('GET', 'invoice-file'):
          return {'url': 'sample://invoice', 'expiresIn': 300};
        case ('GET', 'slip'):
          if (!const {'packed', 'out_for_delivery', 'delivery_failed'}.contains(o['status']) &&
              !(const {'approved', 'paid'}.contains(o['status']) && o['partner'] != null)) {
            throw fakeError(409, 'not_packed', 'Pack the order first');
          }
          final addr = Map<String, dynamic>.from(o['deliveryAddress'] as Map? ?? const {});
          final cash = o['paymentMethod'] == 'cash';
          return {
            'orderNo': '${o['publicId']}'.substring(0, 8).toUpperCase(),
            'createdAt': o['createdAt'],
            'customerFirstName': '${o['patientName'] ?? ''}'.split(' ').first,
            'area': addr['area'] ?? addr['city'] ?? '',
            'pincode': addr['pincode'] ?? '',
            'items': [
              for (final i in (o['items'] as List? ?? const []))
                if ((i as Map)['status'] != 'unavailable') {'name': i['medicineName'], 'strength': i['strength'] ?? '', 'quantity': i['qty']},
            ],
            'sealCode': o['sealCode'],
            'paymentMethod': o['paymentMethod'],
            'amountToCollect': cash ? (double.parse('${o['totalAmount']}') * 100).round() : 0,
          };
        case ('POST', 'reattempt'):
          _need(o, ['delivery_failed']);
          o['status'] = 'out_for_delivery';
          return Map<String, dynamic>.from(o);
        case ('POST', 'proof'):
          if (o['proofPending'] != true) throw fakeError(409, 'no_proof_pending', 'No proof to check');
          final verb = seg.length > 4 ? seg[4] : '';
          o['proofPending'] = false;
          if (verb == 'approve') {
            o['status'] = 'delivered';
          } else if (verb == 'reject') {
            if ('${b['note'] ?? ''}'.trim().isEmpty) throw fakeError(400, 'validation_failed', 'Add a note');
            o['proofRejectedNote'] = b['note'];
            o.remove('proof');
          } else {
            throw fakeError(404, 'not_found', 'Route not found');
          }
          return Map<String, dynamic>.from(o);
        case ('POST', 'call'):
          if (!const {'approved', 'paid', 'packed', 'out_for_delivery', 'delivery_failed'}.contains(o['status'])) {
            throw fakeError(409, 'call_not_allowed', 'Calls work while the order is open');
          }
          if (!callingConfigured) throw fakeError(503, 'calling_not_configured', 'Calling is not set up');
          final to = b['to'];
          if (to == 'rider') {
            if (o['partner'] == null) throw fakeError(409, 'no_partner', 'No rider on this order');
            return {'mode': 'bridge', 'number': '+918045671234'};
          }
          if (to == 'customer') return {'mode': 'callback'};
          throw fakeError(400, 'validation_failed', 'Call the customer or the rider');
      }
    }
    throw fakeError(404, 'not_found', 'Route not found');
  }
}
