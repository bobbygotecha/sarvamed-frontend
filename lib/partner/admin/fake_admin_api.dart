import '../../core/api/api_client.dart';

/// The sample server's `/admin/*` routes: stores, riders and orders across
/// stores in memory, with the rules the real server follows for each admin
/// action and an audit entry on the order's timeline for each. Used in
/// sample mode (sign in as Admin) and by the tests, through FakePartnerApi.
class FakeAdminServer {
  FakeAdminServer({required DateTime Function() clock}) : _clock = clock {
    _seed();
  }

  final DateTime Function() _clock;
  final List<Map<String, dynamic>> stores = [];
  final List<Map<String, dynamic>> riders = [];
  final List<Map<String, dynamic>> orders = [];

  DateTime get _now => _clock().toUtc();
  String _ago(int minutes) => _now.subtract(Duration(minutes: minutes)).toIso8601String();

  void _seed() {
    stores.addAll([
      {
        'id': 1,
        'name': 'Shree Medical Store',
        'mobile': '9898989898',
        'ownerName': 'R. Mehta',
        'locationDetails': {'addressLine': 'Waghawadi Road', 'area': 'Kaliyabid', 'city': 'Bhavnagar', 'pincode': '364002'},
        'pincodes': ['364002', '364001', '364003'],
        'isOpen': true,
        'opensAt': '09:00',
        'closesAt': '22:00',
        'active': true,
      },
      {
        'id': 2,
        'name': 'Jivan Pharmacy',
        'mobile': '9797979797',
        'ownerName': 'S. Trivedi',
        'locationDetails': {'addressLine': 'Kalanala Chowk', 'city': 'Bhavnagar', 'pincode': '364001'},
        'pincodes': ['364001', '364004'],
        'isOpen': true,
        'opensAt': '08:30',
        'closesAt': '23:00',
        'active': true,
      },
      {
        'id': 3,
        'name': 'Sardarnagar Chemist',
        'mobile': '9696969696',
        'locationDetails': {'addressLine': 'Sardarnagar Circle', 'city': 'Bhavnagar', 'pincode': '364003'},
        'pincodes': ['364003'],
        'isOpen': false,
        'opensAt': '10:00',
        'closesAt': '21:00',
        'active': true,
      },
    ]);
    riders.addAll([
      {
        'id': 21,
        'name': 'Suresh Kumar',
        'mobile': '9812345678',
        'servicePincodes': ['364001', '364002'],
        'active': true,
        'online': true,
        'busy': true,
        'activeDeliveries': 1,
        'cashToHandOver': 124050,
      },
      {
        'id': 22,
        'name': 'Imran Shaikh',
        'mobile': '9823456789',
        'servicePincodes': ['364002', '364003'],
        'active': true,
        'online': true,
        'busy': false,
        'activeDeliveries': 0,
        'cashToHandOver': 0,
      },
      {
        'id': 23,
        'name': 'Deepak Patel',
        'mobile': '9834567890',
        'servicePincodes': ['364004'],
        'active': true,
        'online': false,
        'busy': false,
        'activeDeliveries': 0,
        'cashToHandOver': 38000,
      },
    ]);

    Map<String, dynamic> order(String id, String status, int minutes, String patient, int storeId,
        {int? riderId, String pay = 'online', String total = '118.50', bool stuck = false, String stuckReason = ''}) {
      final store = stores.firstWhere((s) => s['id'] == storeId);
      final rider = riderId == null ? null : riders.firstWhere((r) => r['id'] == riderId);
      final steps = adminStatusesBefore(status);
      return {
        'publicId': id,
        'kind': 'prescription',
        'status': status,
        'createdAt': _ago(minutes),
        'updatedAt': _ago(minutes ~/ 3),
        'patientName': patient,
        'customerFirstName': patient.split(' ').first,
        'amount': status == 'uploaded' || status == 'verified' ? 0 : (double.parse(total) * 100).round(),
        'customer': {'name': patient, 'mobile': '9876543210'},
        'store': {'id': store['id'], 'name': store['name'], 'mobile': store['mobile']},
        if (rider != null) 'partner': {'id': rider['id'], 'name': rider['name'], 'mobile': rider['mobile'], 'assignmentStatus': 'accepted'},
        'deliveryAddress': {'addressLine': '12 Crescent Road', 'area': 'Kaliyabid', 'city': 'Bhavnagar', 'pincode': '364002'},
        'items': status == 'uploaded' || status == 'verified'
            ? const <Map<String, dynamic>>[]
            : [
                {'id': 11, 'medicineName': 'Dolo 650', 'qty': 10, 'price': '2.80', 'status': 'available', 'lineTotal': '28.00'},
                {'id': 12, 'medicineName': 'Azithral 500', 'qty': 3, 'price': '23.50', 'status': 'available', 'lineTotal': '70.50'},
              ],
        'totalAmount': status == 'uploaded' || status == 'verified' ? '0.00' : total,
        'deliveryFee': '20.00',
        'paymentMethod': pay,
        'paymentStatus': const {'paid', 'packed', 'out_for_delivery', 'delivered'}.contains(status) && pay == 'online' ? 'paid' : 'unpaid',
        'payment': {
          'method': pay,
          'status': const {'paid', 'packed', 'out_for_delivery', 'delivered'}.contains(status) && pay == 'online' ? 'paid' : 'unpaid',
          if (pay == 'online' && const {'paid', 'packed', 'out_for_delivery', 'delivered'}.contains(status)) ...{
            'amount': (double.parse(total) * 100).round(),
            'reference': 'pay_${id.substring(0, 8)}',
          },
        },
        if (stuck) 'stuck': true,
        if (stuckReason.isNotEmpty) 'stuckReason': stuckReason,
        if (stuck) 'stuckSince': _ago(minutes ~/ 2),
        'timeline': [
          for (var i = 0; i < steps.length; i++)
            {'at': _ago(minutes - (minutes * i ~/ (steps.length + 1))), 'status': steps[i], 'actor': {'role': i == 0 ? 'customer' : 'medical'}},
        ],
      };
    }

    orders.addAll([
      order('a1f3c9e2-0001-4c1a-9a51-000000000001', 'uploaded', 26, 'Asha Patel', 1,
          stuck: true, stuckReason: 'unverified'),
      order('b7d2e4f1-0002-4c1a-9a51-000000000002', 'uploaded', 3, 'Ravi Shah', 2),
      order('c3e9a7b4-0003-4c1a-9a51-000000000003', 'verified', 18, 'Meena Joshi', 1)
        ..['prescriptionRead'] = {
          'status': 'done',
          'doctorName': 'Dr. A. Mehta',
          'date': '20/12/2026',
          'medicines': [
            {'name': 'Pan', 'strength': '40mg', 'quantity': '15'},
            {'name': 'Vitamin syrup', 'quantity': '1 bottle'},
          ],
        },
      order('d8b1c6e3-0004-4c1a-9a51-000000000004', 'quoted', 40, 'Kiran Desai', 2),
      order('d5f9b3c7-0010-4c1a-9a51-000000000010', 'paid', 55, 'Sunita Verma', 1,
          stuck: true, stuckReason: 'no_rider')
        ..['lastDecline'] = {'partnerName': 'Imran Shaikh', 'reason': 'too_far', 'at': _ago(20)},
      order('a9c5e1d7-0007-4c1a-9a51-000000000007', 'out_for_delivery', 70, 'Vikram Singh', 1, riderId: 21),
      order('e2f7d9a1-0005-4c1a-9a51-000000000005', 'approved', 35, 'Farhan Ali', 2, pay: 'cash'),
      order('b4d8f2a6-0008-4c1a-9a51-000000000008', 'delivered', 180, 'Pooja Mehta', 1, riderId: 21, total: '342.00'),
      order('f1a2b3c4-0011-4c1a-9a51-000000000011', 'delivered', 240, 'Hetal Shah', 2, riderId: 22, pay: 'cash', total: '512.00'),
      order('c1e5a9b3-0009-4c1a-9a51-000000000009', 'cancelled', 300, 'Arjun Nair', 3)..['cancelledReason'] = 'Customer asked to cancel',
      order('e8c2a4f6-0012-4c1a-9a51-000000000012', 'delivery_failed', 95, 'Rohan Gupta', 1, riderId: 22, pay: 'cash')
        ..['deliveryFailure'] = {'reason': 'customer_not_reachable', 'note': 'Called three times, no answer', 'at': _ago(6)},
      order('f3b7d1e9-0013-4c1a-9a51-000000000013', 'out_for_delivery', 80, 'Kavya Iyer', 2, riderId: 21)
        ..['proofPending'] = true
        ..['proof'] = {'photos': ['sample://proof/1'], 'reason': 'given_to_neighbour', 'note': 'Flat 12B, Mrs. Shah', 'at': _ago(4)},
    ]);
  }

  /// The statuses an order passed through to reach [status].
  static List<String> adminStatusesBefore(String status) {
    const flow = ['uploaded', 'verified', 'quoted', 'approved', 'paid', 'packed', 'out_for_delivery', 'delivered'];
    final i = flow.indexOf(status);
    if (i >= 0) return flow.sublist(0, i + 1);
    return ['uploaded', status];
  }

  Map<String, dynamic> _order(String id) =>
      orders.firstWhere((o) => o['publicId'] == id, orElse: () => throw fakeError(404, 'not_found', 'Order not found'));

  Map<String, dynamic> _byId(List<Map<String, dynamic>> rows, Object? id, String what) =>
      rows.firstWhere((r) => '${r['id']}' == '$id', orElse: () => throw fakeError(404, 'not_found', '$what not found'));

  /// An admin audit entry in `events`, as the server writes it.
  void _audit(Map<String, dynamic> o, String event, String note) {
    ((o['events'] ??= <Map<String, dynamic>>[]) as List).add(<String, dynamic>{
      'createdAt': _now.toIso8601String(),
      'action': event,
      'note': note,
      'actorType': 'admin',
      'actorName': 'Neha Shah',
    });
    o['updatedAt'] = _now.toIso8601String();
  }

  static bool _sameDay(String? iso, DateTime day) {
    final d = DateTime.tryParse(iso ?? '')?.toUtc();
    return d != null && d.year == day.year && d.month == day.month && d.day == day.day;
  }

  Map<String, dynamic> _page(List<Map<String, dynamic>> rows, Map<String, Object?>? query) {
    final page = int.tryParse('${query?['page'] ?? 1}') ?? 1;
    final size = int.tryParse('${query?['pageSize'] ?? 20}') ?? 20;
    final start = (page - 1) * size;
    return {
      'items': [for (final r in rows.skip(start).take(size)) Map<String, dynamic>.from(r)],
      'page': page,
      'pageSize': size,
      'total': rows.length,
    };
  }

  static String _digits(Object? v) => '${v ?? ''}'.replaceAll(RegExp(r'\D'), '');

  void _checkMobile(Object? v) {
    if (_digits(v).length != 10) throw fakeError(400, 'validation_failed', 'Enter a 10-digit mobile number');
  }

  /// Answers an `/admin/*` call.
  Object? handle(String m, String path, Map<String, Object?>? query, Map<String, dynamic> b) {
    final seg = path.split('?').first.split('/').where((s) => s.isNotEmpty).toList();
    // seg[0] == 'admin'
    final what = seg.length > 1 ? seg[1] : '';

    if (m == 'GET' && what == 'stats') {
      final today = _now;
      final todays = [for (final o in orders) if (_sameDay(o['createdAt'] as String?, today)) o];
      return {
        'orders': todays.length,
        'delivered': todays.where((o) => o['status'] == 'delivered').length,
        'cancelled': todays.where((o) => o['status'] == 'cancelled').length,
        'stuck': orders.where((o) => o['stuck'] == true).length,
        'gmv': todays
            .where((o) => o['status'] == 'delivered')
            .fold<int>(0, (t, o) => t + ((double.tryParse('${o['totalAmount']}') ?? 0) * 100).round()),
        'cashWithRiders': riders.fold<int>(0, (t, r) => t + (r['cashToHandOver'] as int? ?? 0)),
        'storesOpen': stores.where((s) => s['isOpen'] == true && s['active'] != false).length,
        'ridersOnline': riders.where((r) => r['online'] == true).length,
      };
    }

    if (what == 'orders') {
      if (seg.length == 2 && m == 'GET') {
        final status = query?['status'];
        final storeId = query?['storeId'];
        final partnerId = query?['partnerId'];
        final q = '${query?['q'] ?? ''}'.trim().toLowerCase();
        final stuck = '${query?['stuck']}' == 'true';
        final from = DateTime.tryParse('${query?['from'] ?? ''}');
        final to = DateTime.tryParse('${query?['to'] ?? ''}');
        final rows = [
          for (final o in orders)
            if ((status == null || o['status'] == status) &&
                (storeId == null || '${(o['store'] as Map?)?['id']}' == '$storeId') &&
                (partnerId == null || '${(o['partner'] as Map?)?['id']}' == '$partnerId') &&
                (!stuck || o['stuck'] == true) &&
                (from == null || !DateTime.parse('${o['createdAt']}').isBefore(from)) &&
                (to == null || DateTime.parse('${o['createdAt']}').isBefore(to.add(const Duration(days: 1)))) &&
                (q.isEmpty ||
                    '${o['publicId']}'.toLowerCase().startsWith(q) ||
                    '${o['patientName']}'.toLowerCase().contains(q) ||
                    '${(o['customer'] as Map?)?['mobile']}'.contains(q)))
              o,
        ]..sort((a, b) => '${b['createdAt']}'.compareTo('${a['createdAt']}'));
        // The list leaves the timeline out, as the real one does.
        final page = _page(rows, query);
        for (final r in page['items'] as List) {
          (r as Map)
            ..remove('timeline')
            ..remove('events');
        }
        return page;
      }
      final o = _order(seg[2]);
      final action = seg.length > 3 ? seg[3] : '';
      final open = !const {'delivered', 'cancelled', 'rejected'}.contains(o['status']);
      switch ((m, action)) {
        case ('GET', ''):
          return Map<String, dynamic>.from(o);
        case ('POST', 'reassign-store'):
          if (o['status'] != 'uploaded') throw fakeError(409, 'invalid_status_change', 'Only a new order can move to another store');
          final s = _byId(stores, b['medicalId'], 'Store');
          if (s['active'] == false) throw fakeError(409, 'store_inactive', 'This store is switched off');
          final before = '${(o['store'] as Map?)?['name'] ?? ''}';
          o['store'] = {'id': s['id'], 'name': s['name'], 'mobile': s['mobile']};
          o.remove('partner');
          o.remove('stuck');
          o.remove('stuckReason');
          _audit(o, 'reassign_store', '$before → ${s['name']}');
          return Map<String, dynamic>.from(o);
        case ('POST', 'assign-partner'):
          if (!const {'approved', 'paid', 'packed'}.contains(o['status'])) {
            throw fakeError(409, 'invalid_status_change', 'A rider can be assigned once the order is approved or paid');
          }
          final r = _byId(riders, b['partnerId'], 'Rider');
          o['partner'] = {'id': r['id'], 'name': r['name'], 'mobile': r['mobile'], 'assignmentStatus': 'offered'};
          o.remove('stuck');
          o.remove('stuckReason');
          _audit(o, 'assign_partner', '${r['name']}');
          return Map<String, dynamic>.from(o);
        case ('POST', 'cancel'):
          if (!open) throw fakeError(409, 'invalid_status_change', 'This order is finished');
          final reason = '${b['reason'] ?? ''}'.trim();
          if (reason.isEmpty) throw fakeError(400, 'validation_failed', 'Say why');
          final refund = b['refund'] != false && (o['payment'] as Map?)?['status'] == 'paid';
          o['status'] = 'cancelled';
          o['cancelledReason'] = reason;
          o.remove('stuck');
          o.remove('stuckReason');
          if (refund) (o['payment'] as Map)['refund'] = {'status': 'pending', 'amount': (o['payment'] as Map)['amount']};
          _audit(o, 'cancel', refund ? '$reason (refund)' : reason);
          return Map<String, dynamic>.from(o);
        case ('POST', 'reattempt'):
          if (o['status'] != 'delivery_failed') throw fakeError(409, 'invalid_status_change', 'Only a failed delivery goes out again');
          o['status'] = 'out_for_delivery';
          _audit(o, 'reattempt', '');
          return Map<String, dynamic>.from(o);
        case ('POST', 'proof'):
          if (o['proofPending'] != true) throw fakeError(409, 'no_proof_pending', 'No proof to check');
          final verb = seg.length > 4 ? seg[4] : '';
          if (verb == 'reject' && '${b['note'] ?? ''}'.trim().isEmpty) throw fakeError(400, 'validation_failed', 'Add a note');
          if (verb != 'approve' && verb != 'reject') throw fakeError(404, 'not_found', 'Route not found');
          o['proofPending'] = false;
          if (verb == 'approve') {
            o['status'] = 'delivered';
            (o['timeline'] as List).add({'at': _now.toIso8601String(), 'status': 'delivered', 'actor': {'role': 'admin'}});
          } else {
            o.remove('proof');
          }
          _audit(o, verb == 'approve' ? 'proof_approved' : 'proof_rejected', '${b['note'] ?? ''}');
          return Map<String, dynamic>.from(o);
        case ('POST', 'status'):
          final status = '${b['status'] ?? ''}';
          final note = '${b['note'] ?? ''}'.trim();
          if (note.isEmpty) throw fakeError(400, 'validation_failed', 'Add a note');
          const steps = {'packed': 'out_for_delivery', 'out_for_delivery': 'delivered'};
          if (steps[o['status']] != status) throw fakeError(409, 'invalid_status_change', 'Pick another status');
          o['status'] = status;
          o.remove('stuck');
          o.remove('stuckReason');
          (o['timeline'] as List).add({'at': _now.toIso8601String(), 'status': status, 'actor': {'role': 'admin'}});
          _audit(o, 'status', note);
          return Map<String, dynamic>.from(o);
      }
    }

    if (what == 'stores' || what == 'partners') {
      final rows = what == 'stores' ? stores : riders;
      final label = what == 'stores' ? 'Store' : 'Rider';
      if (seg.length == 2 && m == 'GET') {
        final q = '${query?['q'] ?? ''}'.trim().toLowerCase();
        final found = [
          for (final r in rows)
            if (q.isEmpty || '${r['name']}'.toLowerCase().contains(q) || '${r['mobile']}'.contains(q)) r,
        ];
        return _page(found, query);
      }
      if (seg.length == 2 && m == 'POST') {
        if ('${b['name'] ?? ''}'.trim().isEmpty) throw fakeError(400, 'validation_failed', 'Enter a name');
        _checkMobile(b['mobile']);
        if (rows.any((r) => r['mobile'] == _digits(b['mobile']))) throw fakeError(409, 'mobile_taken', 'This number is already registered');
        final row = <String, dynamic>{
          ...b,
          'id': rows.fold<int>(0, (t, r) => (r['id'] as int) > t ? r['id'] as int : t) + 1,
          'mobile': _digits(b['mobile']),
          'active': b['active'] ?? true,
          if (what == 'partners') ...{'online': false, 'busy': false, 'activeDeliveries': 0, 'cashToHandOver': 0},
          if (what == 'stores') 'isOpen': b['isOpen'] ?? false,
        };
        rows.add(row);
        return Map<String, dynamic>.from(row);
      }
      final row = _byId(rows, seg[2], label);
      final action = seg.length > 3 ? seg[3] : '';
      if (m == 'PATCH' && action.isEmpty) {
        if (b.containsKey('mobile')) _checkMobile(b['mobile']);
        for (final e in b.entries) {
          row[e.key] = e.key == 'mobile' ? _digits(e.value) : e.value;
        }
        return Map<String, dynamic>.from(row);
      }
      if (m == 'POST' && action == 'cash-handover' && what == 'partners') {
        final due = row['cashToHandOver'] as int? ?? 0;
        if (due <= 0) throw fakeError(409, 'nothing_to_hand_over', 'This rider has no cash to hand over');
        if (b['amount'] != null && '${b['amount']}' != '$due') {
          throw fakeError(409, 'amount_changed', 'The amount changed. Check it again.');
        }
        row['cashToHandOver'] = 0;
        return {'handedOver': due, 'partner': Map<String, dynamic>.from(row)};
      }
    }
    throw fakeError(404, 'not_found', 'Route not found');
  }
}
