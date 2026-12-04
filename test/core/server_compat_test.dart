import 'package:flutter_test/flutter_test.dart';
import 'package:sarvamed/core/api/server_compat.dart';

// Shapes copied from the live server's swagger (0.2.0) on 4 December 2026.
void main() {
  test('route turns ids into {}', () {
    expect(ServerCompat.route('/orders/SM-482913/rating'), '/orders/{}/rating');
    expect(ServerCompat.route('/family-members/12/health-profile'), '/family-members/{}/health-profile');
    expect(ServerCompat.route('/doses/3/taken'), '/doses/{}/taken');
    expect(ServerCompat.route('/addresses'), '/addresses');
  });

  group('requests gain the server names', () {
    test('address name and mobile', () {
      final b = ServerCompat.request('POST', '/addresses', {'name': 'Asha', 'mobile': '9876543210', 'pincode': '364001'}) as Map;
      expect(b['contactName'], 'Asha');
      expect(b['contactMobile'], '9876543210');
      expect(b['name'], 'Asha');
    });

    test('cart order pays online and notes', () {
      final b = ServerCompat.request('POST', '/orders/from-cart', {'paymentMethod': 'upi', 'note': 'Ring twice'}) as Map;
      expect(b['paymentMethod'], 'online');
      expect(b['notes'], 'Ring twice');
      expect((ServerCompat.request('POST', '/orders/from-cart', {'paymentMethod': 'cash'}) as Map)['paymentMethod'], 'cash');
    });

    test('payments name the order', () {
      final b = ServerCompat.request('POST', '/payments', {'purpose': 'order', 'referenceId': 'SM-1', 'method': 'upi'}) as Map;
      expect(b['orderId'], 'SM-1');
    });

    test('lab booking and consultation slots', () {
      final lab = ServerCompat.request('POST', '/lab-bookings', {'slotId': '2026-12-05T02:30:00Z', 'familyMemberIds': [4, 5], 'testIds': [1]}) as Map;
      expect(lab['slotStart'], '2026-12-05T02:30:00Z');
      expect(lab['familyMemberId'], 4);
      final c = ServerCompat.request('POST', '/consultations', {'doctorId': 1, 'slotId': '2026-12-05T05:00:00Z', 'symptoms': 'Cough'}) as Map;
      expect(c['startAt'], '2026-12-05T05:00:00Z');
      expect(c['reason'], 'Cough');
    });

    test('order rating becomes a review', () {
      final b = ServerCompat.request('POST', '/orders/SM-1/rating', {'rating': 5, 'tags': ['on_time', 'well_packed']}) as Map;
      expect(b['review'], 'on time, well packed');
    });

    test('account deletion confirms with DELETE', () {
      expect((ServerCompat.request('DELETE', '/me', {'confirm': true}) as Map)['confirm'], 'DELETE');
      expect((ServerCompat.request('DELETE', '/me', null) as Map)['confirm'], 'DELETE');
    });
  });

  group('responses gain the contract names', () {
    test('addresses', () {
      final r = ServerCompat.response('GET', '/addresses', {
        'items': [
          {'id': 1, 'contactName': 'Asha', 'contactMobile': '9876543210', 'pincode': '364001'}
        ]
      }) as Map;
      final a = (r['items'] as List).single as Map;
      expect(a['name'], 'Asha');
      expect(a['mobile'], '9876543210');
    });

    test('profile is unwrapped from {role, profile}', () {
      final r = ServerCompat.response('PATCH', '/me', {
        'role': 'customer',
        'profile': {'mobile': '9876543210'}
      }) as Map;
      expect(r['mobile'], '9876543210');
      expect(r['role'], 'customer');
    });

    test('config features', () {
      final r = ServerCompat.response('GET', '/app/config', {'featureFlags': {'wallet': true}}) as Map;
      expect(r['features'], {'wallet': true});
    });

    test('doctors', () {
      final r = ServerCompat.response('GET', '/doctors', {
        'items': [
          {'id': 1, 'fee': '500.00', 'bio': 'Heart doctor', 'qualification': 'MBBS, MD'}
        ]
      }) as Map;
      final d = (r['items'] as List).single as Map;
      expect(d['consultFee'], '500.00');
      expect(d['about'], 'Heart doctor');
      expect(d['qualifications'], ['MBBS', 'MD']);
    });

    test('slots get ids, a date and local times', () {
      final r = ServerCompat.response('GET', '/lab-slots', {
        'items': [
          {'startAt': '2026-12-05T02:30:00Z', 'endAt': '2026-12-05T04:30:00Z', 'available': true}
        ]
      }) as Map;
      final s = (r['items'] as List).single as Map;
      final local = DateTime.parse('2026-12-05T02:30:00Z').toLocal();
      expect(s['slotId'], '2026-12-05T02:30:00Z');
      expect(s['startTime'], '${local.hour.toString().padLeft(2, '0')}:${local.minute.toString().padLeft(2, '0')}');
      expect(s['date'], isA<String>());
      expect(s['endTime'], isA<String>());
    });

    test('doses list becomes the day view', () {
      final r = ServerCompat.response('GET', '/doses', {
        'items': [
          {'id': 3, 'familyMemberId': 2, 'memberName': 'Rajesh Sharma', 'status': 'pending'}
        ],
        'page': 1,
      }) as Map;
      expect((r['doses'] as List).single['id'], 3);
      expect(r['members'], [
        {'id': 2, 'name': 'Rajesh Sharma'}
      ]);
    });

    test('notifications, badge and wallet history', () {
      final n = ServerCompat.response('GET', '/notifications', {
        'items': [
          {'id': 1, 'kind': 'order.packed', 'data': {'deeplink': 'sarvamed://orders/SM-1'}}
        ]
      }) as Map;
      expect((n['items'] as List).single['type'], 'order.packed');
      expect((n['items'] as List).single['deeplink'], 'sarvamed://orders/SM-1');
      expect((ServerCompat.response('GET', '/notifications/unread-count', {'count': 3}) as Map)['unread'], 3);
      final w = ServerCompat.response('GET', '/wallet/transactions', {
        'items': [
          {'amount': '-50.00', 'kind': 'payment', 'note': 'Order SM-1'}
        ]
      }) as Map;
      final t = (w['items'] as List).single as Map;
      expect(t['type'], 'debit');
      expect(t['description'], 'Order SM-1');
    });

    test('emergency card and share link', () {
      final c = ServerCompat.response('GET', '/family-members/2/emergency-card', {
        'name': 'Rajesh',
        'emergencyName': 'Ananya',
        'emergencyMobile': '9876543210'
      }) as Map;
      expect(c['memberName'], 'Rajesh');
      expect((c['emergencyContacts'] as List).single['mobile'], '9876543210');
      final s = ServerCompat.response('POST', '/family-members/2/emergency-card/share', {'path': '/emergency/abc', 'expiresAt': 'x'},
          origin: 'https://api.sarvamed.xyz') as Map;
      expect(s['url'], 'https://api.sarvamed.xyz/emergency/abc');
    });

    test('reorder returns the cart; payments name their purpose', () {
      final r = ServerCompat.response('POST', '/orders/SM-1/reorder', {
        'added': 2,
        'cart': {'total': '120.00'}
      }) as Map;
      expect(r['total'], '120.00');
      final p = ServerCompat.response('POST', '/payments', {'type': 'order', 'orderId': 'SM-1', 'status': 'created'}) as Map;
      expect(p['purpose'], 'order');
      expect(p['referenceId'], 'SM-1');
      final c = ServerCompat.response('POST', '/payments', {
        'type': 'order',
        'orderId': 'SM-1',
        'checkout': {'upiIntent': 'upi://pay?pa=x'}
      }) as Map;
      expect((c['checkout'] as Map)['upiIntentUrl'], 'upi://pay?pa=x');
      expect((ServerCompat.response('GET', '/orders/SM-1/delivery-code', {'deliveryCode': '4821'}) as Map)['code'], '4821');
    });

    test('specialties, help topics, tickets, serviceability, insights, health profile, ABHA', () {
      final sp = ServerCompat.response('GET', '/specialties', {
        'items': [
          {'id': 1, 'name': 'General Physician', 'doctors': 2}
        ]
      }) as Map;
      expect((sp['items'] as List).first['doctorCount'], 2);
      final tp = ServerCompat.response('GET', '/support/topics', {
        'items': [
          {
            'id': 'orders',
            'title': 'Orders',
            'faqs': [
              {'question': 'Q?', 'answer': 'A.'}
            ]
          }
        ]
      }) as Map;
      final art = ((tp['items'] as List).first['articles'] as List).first as Map;
      expect(art['title'], 'Q?');
      expect(art['body'], 'A.');
      final tk = ServerCompat.response('GET', '/support/tickets/e4941c0d-05d5', {
        'id': 'e4941c0d-05d5',
        'category': 'order',
        'messages': [
          {'sender': 'customer', 'message': 'Hi', 'createdAt': 'x'}
        ]
      }) as Map;
      expect(tk['topic'], 'order');
      expect((tk['messages'] as List).first['from'], 'customer');
      expect((tk['messages'] as List).first['text'], 'Hi');
      final req = ServerCompat.request('POST', '/support/tickets', {'topic': 'payments', 'message': 'Refund not received'}) as Map;
      expect(req['category'], 'payment');
      expect(req['subject'], 'Refund not received');
      expect((ServerCompat.request('POST', '/support/tickets', {'topic': 'x', 'message': 'm'}) as Map)['category'], 'other');
      final sv = ServerCompat.response('GET', '/serviceability', {'pincode': '380015', 'serviceable': false}) as Map;
      expect(sv['codAvailable'], false);
      expect(sv['deliveryFee'], '0.00');
      final ins = ServerCompat.response('GET', '/family-members/5/insights', {'latest': {}, 'insights': [], 'note': 'Not a diagnosis'}) as Map;
      expect(ins['familyMemberId'], 5);
      expect(ins['disclaimer'], 'Not a diagnosis');
      expect((ins['overall'] as Map)['status'], 'good');
      final hp = ServerCompat.response('GET', '/family-members/5/health-profile', {
        'emergencyContacts': [
          {'name': 'Asha', 'mobile': '98'}
        ]
      }) as Map;
      expect(hp['emergencyName'], 'Asha');
      final put = ServerCompat.request('PUT', '/family-members/5/health-profile', {'emergencyName': 'Asha', 'emergencyMobile': '98'}) as Map;
      expect((put['emergencyContacts'] as List).first['mobile'], '98');
      expect((ServerCompat.request('POST', '/abha/otp', {'method': 'mobile', 'value': '98'}) as Map)['mode'], 'mobile');
      final ab = ServerCompat.response('GET', '/abha', [
        {'abhaNumber': '91-2231', 'familyMemberId': 5}
      ]) as Map;
      expect((ab['items'] as List).first['linked'], true);
    });

    test('contract-shaped responses pass through unchanged', () {
      final m = {'id': 1, 'name': 'Asha', 'mobile': '9876543210'};
      expect(ServerCompat.response('POST', '/addresses', m), m);
      expect(ServerCompat.response('GET', '/wallet', {'balance': '1.00'}), {'balance': '1.00'});
    });
  });
}
