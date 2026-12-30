/// Bridges the live server and the app's contract.
///
/// The app is written against contract 2.0.0 (`docs/api/openapi.json`). The
/// server at api.sarvamed.xyz (swagger 0.2.0) has every route but still
/// names some fields the old way. [ServerCompat] translates in one place:
/// requests gain the server's names next to the contract's, and responses
/// gain the contract's names next to the server's. The original fields are
/// kept, so once the server sends the contract's names these rules simply
/// stop doing anything, and this file can be deleted.
///
/// Only [HttpApi] uses this; the sample-data [FakeApi] already speaks the
/// contract.
library;

typedef _Json = Map<String, dynamic>;

class ServerCompat {
  const ServerCompat._();

  /// The route as the rules below name it: ids become `{}`.
  /// `/orders/SM-482913/rating` → `/orders/{}/rating`.
  static String route(String path) {
    final segs = path.split('?').first.split('/');
    return [
      for (final s in segs)
        if (s.isNotEmpty && RegExp(r'\d').hasMatch(s) && !RegExp(r'^v\d+$').hasMatch(s)) '{}' else s
    ].join('/');
  }

  /// Adds the server's field names to a request body.
  static Object? request(String method, String path, Object? body) {
    final r = '${method.toUpperCase()} ${route(path)}';
    if (body is! Map) {
      if (r == 'DELETE /me') return const {'confirm': 'DELETE'};
      return body;
    }
    final b = _Json.from(body);
    void alias(String from, String to) {
      if (b.containsKey(from) && !b.containsKey(to)) b[to] = b[from];
    }

    switch (r) {
      case 'POST /addresses' || 'PATCH /addresses/{}':
        alias('name', 'contactName');
        alias('mobile', 'contactMobile');
      case 'POST /orders/from-prescription':
        alias('note', 'notes');
      case 'POST /orders/from-cart':
        alias('note', 'notes');
        if (b['prescriptionFileKeys'] is List && b['fileKeys'] == null) b['fileKeys'] = b['prescriptionFileKeys'];
        final pm = b['paymentMethod'];
        if (pm is String && pm != 'cash' && pm != 'online') b['paymentMethod'] = 'online';
      case 'POST /orders/{}/rating':
        if (b['review'] == null) {
          final tags = (b['tags'] as List? ?? const []).whereType<String>().map((t) => t.replaceAll('_', ' ')).join(', ');
          final words = [if (b['comment'] is String) b['comment'], if (tags.isNotEmpty) tags].join(' · ');
          if (words.isNotEmpty) b['review'] = words;
        }
      case 'POST /payments':
        final ref = b['referenceId'];
        switch (b['purpose']) {
          case 'order':
            b['orderId'] ??= ref;
          case 'consultation':
            b['consultationId'] ??= ref;
          case 'lab_booking' || 'lab':
            b['labBookingId'] ??= ref;
        }
      case 'POST /consultations' || 'POST /consultations/instant':
        alias('symptoms', 'reason');
        if (b['startAt'] == null && b['slotId'] is String) b['startAt'] = b['slotId'];
      case 'POST /lab-bookings':
        if (b['slotStart'] == null && b['slotId'] is String) b['slotStart'] = b['slotId'];
        final ids = b['familyMemberIds'];
        if (b['familyMemberId'] == null && ids is List && ids.isNotEmpty) b['familyMemberId'] = ids.first;
      case 'POST /lab-bookings/{}/reschedule':
        if (b['slotStart'] == null && b['slotId'] is String) b['slotStart'] = b['slotId'];
      case 'POST /records':
        alias('type', 'kind');
        if (b['fileKey'] == null && b['fileKeys'] is List && (b['fileKeys'] as List).isNotEmpty) b['fileKey'] = (b['fileKeys'] as List).first;
        if (b['fileKeys'] == null && b['fileKey'] is String) b['fileKeys'] = [b['fileKey']];
      case 'POST /support/tickets':
        // The server files tickets under one of a few categories.
        if (b['category'] == null) b['category'] = _ticketCategory('${b['topic'] ?? ''}');
        if (b['subject'] == null && b['message'] is String) {
          final m = (b['message'] as String).trim();
          b['subject'] = m.length <= 60 ? m : '${m.substring(0, 57)}…';
        }
      case 'POST /support/tickets/{}/messages':
        alias('text', 'message');
      case 'POST /abha/otp':
        alias('method', 'mode');
      case 'PUT /family-members/{}/health-profile':
        if (b['emergencyContacts'] == null && (b['emergencyName'] != null || b['emergencyMobile'] != null)) {
          b['emergencyContacts'] = [
            {'name': b['emergencyName'], 'mobile': b['emergencyMobile']}
          ];
        }
      case 'POST /consultations/{}/rating':
        alias('stars', 'rating');
        alias('comment', 'review');
      case 'POST /swara/messages/{}/feedback':
        if (b['value'] == null && b['helpful'] is bool) b['value'] = b['helpful'] == true ? 'up' : 'down';
      case 'POST /devices':
        alias('locale', 'language');
      case 'DELETE /me':
        b['confirm'] = 'DELETE';
    }
    return b;
  }

  /// Adds the contract's field names to a response.
  static Object? response(String method, String path, Object? data, {Map<String, Object?>? query, String? origin}) {
    final r = '${method.toUpperCase()} ${route(path)}';
    switch (r) {
      case 'GET /addresses':
        return _rows(data, _address);
      case 'POST /addresses' || 'PATCH /addresses/{}' || 'POST /addresses/{}/default':
        return _one(data, _address);
      case 'GET /app/config':
        return _one(data, (m) {
          if (m['features'] == null && m['featureFlags'] is Map) m['features'] = m['featureFlags'];
        });
      case 'GET /me' || 'PATCH /me' || 'POST /me/mobile':
        // {role, profile} → the flat profile, keeping role.
        if (data is Map && data['profile'] is Map) return {..._Json.from(data['profile'] as Map), 'role': data['role']};
        return data;
      case 'DELETE /me':
        return _one(data, (m) => m['deleteAt'] ??= m['scheduledFor']);
      case 'GET /doctors':
        return _rows(data, _doctor);
      case 'GET /doctors/{}':
        return _one(data, _doctor);
      case 'GET /doctors/{}/slots':
        return _rows(data, _slot);
      case 'GET /lab-slots':
        return _rows(data, _slot);
      case 'GET /lab-tests':
        return _rows(data, _labTest);
      case 'GET /lab-tests/{}':
        return _one(data, _labTest);
      case 'GET /notifications':
        return _rows(data, (m) {
          final d = m['data'] is Map ? m['data'] as Map : const {};
          m['type'] ??= m['kind'];
          m['deeplink'] ??= d['deeplink'] ?? d['link'];
          m['familyMemberId'] ??= d['familyMemberId'];
        });
      case 'GET /notifications/unread-count':
        return _one(data, (m) => m['unread'] ??= m['count']);
      case 'GET /wallet/transactions':
        return _rows(data, (m) {
          final amt = double.tryParse('${m['amount'] ?? 0}') ?? 0;
          m['type'] ??= (amt < 0 || m['kind'] == 'payment') ? 'debit' : 'credit';
          m['reason'] ??= m['kind'];
          m['description'] ??= m['note'];
        });
      case 'GET /doses':
        // A bare list → {date, doses, members}.
        if (data is Map && data['doses'] == null && data['items'] is List) {
          final rows = [for (final e in data['items'] as List) _Json.from(e as Map)];
          final members = <Object?, _Json>{};
          for (final d in rows) {
            final id = d['familyMemberId'];
            if (id != null && d['memberName'] != null) members[id] = {'id': id, 'name': d['memberName']};
          }
          return {'date': query?['date'], 'doses': rows, 'members': members.values.toList()};
        }
        return data;
      case 'POST /doses/{}/taken' || 'POST /doses/{}/skipped' || 'POST /doses/{}/snooze':
        return data ?? const {'ok': true};
      case 'GET /family-members/{}/emergency-card':
        return _one(data, _card);
      case 'POST /family-members/{}/emergency-card/share':
        return _one(data, (m) {
          if (m['url'] == null && m['path'] is String && origin != null) m['url'] = '$origin${m['path']}';
          if (m['card'] is Map) _card(m['card'] as _Json);
        });
      case 'POST /orders/{}/reorder' || 'POST /medications/{}/refill':
        if (data is Map && data['cart'] is Map) return _Json.from(data['cart'] as Map);
        return data;
      case 'GET /consultations':
        return _rows(data, _consult);
      case 'GET /consultations/{}' || 'POST /consultations' || 'POST /consultations/{}/cancel':
        return _one(data, _consult);
      case 'GET /specialties':
        return _rows(data, (m) => m['doctorCount'] ??= m['doctors']);
      case 'GET /support/topics':
        return _rows(data, (m) {
          if (m['articles'] == null && m['faqs'] is List) {
            var i = 0;
            m['articles'] = [
              for (final f in m['faqs'] as List)
                if (f is Map) {'id': '${m['id']}-${i++}', 'title': f['question'], 'body': f['answer']}
            ];
          }
        });
      case 'GET /support/tickets':
        return _rows(data, _ticket);
      case 'POST /support/tickets' ||
            'GET /support/tickets/{}' ||
            'POST /support/tickets/{}/messages' ||
            'POST /support/tickets/{}/close':
        return _one(data, _ticket);
      case 'GET /serviceability':
        return _one(data, (m) {
          final ok = m['serviceable'] == true;
          m['codAvailable'] ??= ok;
          m['labCollection'] ??= ok;
          m['deliveryFee'] ??= '0.00';
        });
      case 'GET /family-members/{}/insights':
        return _one(data, (m) {
          m['familyMemberId'] ??= int.tryParse(path.split('/').where((e) => e.isNotEmpty).elementAt(1));
          m['generatedAt'] ??= DateTime.now().toUtc().toIso8601String();
          m['disclaimer'] ??= m['note'];
          m['trends'] ??= const <Object?>[];
          if (m['bodySystems'] == null) {
            m['bodySystems'] = [
              for (final i in (m['insights'] as List? ?? const []))
                if (i is Map)
                  {
                    'system': i['system'] ?? i['category'] ?? 'general',
                    'status': i['status'] ?? i['level'] ?? 'watch',
                    'headline': i['headline'] ?? i['title'] ?? i['message'] ?? '',
                    'findings': i['findings'] ?? const <Object?>[],
                    'recordIds': i['recordIds'] ?? const <Object?>[],
                  }
            ];
          }
          final systems = m['bodySystems'] as List;
          m['overall'] ??= {
            'status': systems.any((e) => e is Map && e['status'] == 'attention')
                ? 'attention'
                : (systems.any((e) => e is Map && e['status'] == 'watch') ? 'watch' : 'good'),
            'headline': systems.isEmpty ? '' : '${(systems.first as Map)['headline']}',
          };
        });
      case 'GET /family-members/{}/health-profile' || 'PUT /family-members/{}/health-profile':
        return _one(data, (m) {
          final c = m['emergencyContacts'];
          if (c is List && c.isNotEmpty && c.first is Map) {
            m['emergencyName'] ??= (c.first as Map)['name'];
            m['emergencyMobile'] ??= (c.first as Map)['mobile'];
          }
        });
      case 'GET /abha':
        return _rows(data, (m) => m['linked'] ??= true);
      case 'POST /abha/verify':
        return _one(data, (m) => m['linked'] ??= true);
      case 'GET /orders/{}/delivery-code':
        return _one(data, (m) => m['code'] ??= m['deliveryCode']);
      case 'POST /payments' || 'GET /payments/{}' || 'POST /wallet/topup':
        return _one(data, (m) {
          if (m['checkout'] is Map) {
            final c = Map<String, dynamic>.from(m['checkout'] as Map);
            c['upiIntentUrl'] ??= c['upiIntent'];
            m['checkout'] = c;
          }
          m['purpose'] ??= switch (m['type']) { 'lab' => 'lab_booking', final t => t };
          m['referenceId'] ??= m['orderId'] ?? m['consultationId'] ?? m['labBookingId'] ?? m['topupId'];
        });
      case 'POST /orders/{}/rating':
        return data;
    }
    return data;
  }

  // ----------------------------------------------------------------- shapes

  static Object? _rows(Object? data, void Function(_Json) fix) {
    if (data is Map && data['items'] is List) {
      return {
        ...data,
        'items': [
          for (final e in data['items'] as List)
            if (e is Map) (() {
              final m = _Json.from(e);
              fix(m);
              return m;
            })() else e
        ],
      };
    }
    if (data is List) return _rows({'items': data}, fix);
    return data;
  }

  static Object? _one(Object? data, void Function(_Json) fix) {
    if (data is! Map) return data;
    final m = _Json.from(data);
    fix(m);
    return m;
  }

  static void _address(_Json m) {
    m['name'] ??= m['contactName'];
    m['mobile'] ??= m['contactMobile'];
  }

  static void _doctor(_Json m) {
    m['consultFee'] ??= m['fee'];
    m['about'] ??= m['bio'];
    if (m['qualifications'] == null && m['qualification'] is String) {
      m['qualifications'] = [
        for (final q in (m['qualification'] as String).split(',')) if (q.trim().isNotEmpty) q.trim()
      ];
    }
  }

  /// `{startAt, endAt, available}` → also `{slotId, date, startTime, endTime}`
  /// in the phone's local time (India for SarvaMed).
  static void _slot(_Json m) {
    final s = DateTime.tryParse('${m['startAt']}')?.toLocal();
    final e = DateTime.tryParse('${m['endAt']}')?.toLocal();
    m['slotId'] ??= m['startAt'];
    String two(int v) => v.toString().padLeft(2, '0');
    if (s != null) {
      m['date'] ??= '${s.year}-${two(s.month)}-${two(s.day)}';
      m['startTime'] ??= '${two(s.hour)}:${two(s.minute)}';
    }
    if (e != null) m['endTime'] ??= '${two(e.hour)}:${two(e.minute)}';
  }

  static void _labTest(_Json m) {
    m['reportInHours'] ??= m['reportHours'];
    m['type'] ??= 'test';
    m['homeCollection'] ??= true;
    m['parameterCount'] ??= (m['parameters'] as List?)?.length ?? 0;
  }

  /// "order_late" or "orders" → the server's "order"; anything else → "other".
  static String _ticketCategory(String topic) {
    final t = topic.toLowerCase();
    for (final c in const ['order', 'payment', 'consultation', 'lab', 'account']) {
      if (t.startsWith(c)) return c;
    }
    if (t.startsWith('refund') || t.startsWith('wallet')) return 'payment';
    if (t.startsWith('doctor')) return 'consultation';
    if (t.startsWith('family') || t.startsWith('login') || t.startsWith('profile')) return 'account';
    return 'other';
  }

  static void _ticket(_Json m) {
    m['topic'] ??= m['category'];
    if (m['messages'] is List) {
      var i = 0;
      m['messages'] = [
        for (final e in m['messages'] as List)
          if (e is Map)
            {
              ...e,
              'id': e['id'] ?? ++i,
              'from': e['from'] ?? e['sender'],
              'text': e['text'] ?? e['message'],
            }
      ];
    } else {
      m['messages'] ??= const <Object?>[];
    }
  }

  static void _consult(_Json m) {
    if (m['doctor'] is Map) {
      final d = _Json.from(m['doctor'] as Map);
      _doctor(d);
      m['doctor'] = d;
    }
    if (m['patient'] == null && m['patientName'] != null) {
      m['patient'] = {'id': m['familyMemberId'], 'name': m['patientName']};
    }
  }

  static void _card(_Json m) {
    m['memberName'] ??= m['name'];
    if (m['emergencyContacts'] == null && (m['emergencyName'] != null || m['emergencyMobile'] != null)) {
      m['emergencyContacts'] = [
        {'name': m['emergencyName'], 'mobile': m['emergencyMobile'], 'relation': null}
      ];
    }
    m['currentMedications'] ??= const <Object?>[];
  }
}
