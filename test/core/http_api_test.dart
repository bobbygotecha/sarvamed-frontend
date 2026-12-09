import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:sarvamed/core/api/http_api.dart';
import 'package:sarvamed/core/data/api_exception.dart';
import 'package:sarvamed/features/auth/auth_repository.dart';

class _Auth implements SessionAccess {
  _Auth(this.session);
  @override
  AuthSession? session;
  bool didExpire = false;

  @override
  Future<void> refreshed(AuthSession s) async => session = s;

  @override
  Future<void> expired() async {
    didExpire = true;
    session = null;
  }
}

http.Response _json(int code, Object body) => http.Response(jsonEncode(body), code, headers: {'content-type': 'application/json'});

void main() {
  const s = AuthSession(mobile: '9876543210', accessToken: 'old', refreshToken: 'rt1');

  test('unwraps data envelopes and sends the token', () async {
    final api = HttpApi(
      baseUrl: 'https://x/api/v1',
      auth: _Auth(s),
      deviceId: 'd1',
      client: MockClient((r) async {
        expect(r.headers['Authorization'], 'Bearer old');
        expect(r.headers['X-Device-Id'], 'd1');
        return r.url.path.endsWith('/orders')
            ? _json(200, {
                'data': [
                  {'id': 1}
                ],
                'page': 1,
                'total': 1
              })
            : _json(200, {
                'data': {'balance': '420.00'}
              });
      }),
    );
    expect(await api.getMap('/wallet'), {'balance': '420.00'});
    final list = await api.getMap('/orders');
    expect(list['items'], [
      {'id': 1}
    ]);
    expect(list['total'], 1);
  });

  test('maps error bodies to ApiException', () async {
    final api = HttpApi(
      baseUrl: 'https://x',
      auth: _Auth(null),
      deviceId: 'd',
      client: MockClient((_) async => _json(429, {
            'error': {'code': 'otp_rate_limited', 'message': 'Slow down'}
          })),
    );
    expect(
      () => api.send('POST', '/auth/otp/send', body: {}, authed: false),
      throwsA(isA<ApiException>().having((e) => e.code, 'code', 'otp_rate_limited').having((e) => e.status, 'status', 429)),
    );
  });

  test('lost connection becomes the network code', () async {
    final api =
        HttpApi(baseUrl: 'https://x', auth: _Auth(null), deviceId: 'd', client: MockClient((_) => throw http.ClientException('down')));
    expect(() => api.getMap('/me'), throwsA(isA<ApiException>().having((e) => e.code, 'code', 'network')));
  });

  test('refreshes once on 401 and retries with the new token', () async {
    final auth = _Auth(s);
    var refreshes = 0;
    final api = HttpApi(
      baseUrl: 'https://x',
      auth: auth,
      deviceId: 'd',
      client: MockClient((r) async {
        if (r.url.path == '/auth/refresh') {
          refreshes++;
          expect(jsonDecode(r.body), {'refreshToken': 'rt1', 'deviceId': 'd'});
          return _json(200, {
            'data': {'accessToken': 'new', 'refreshToken': 'rt2'}
          });
        }
        return r.headers['Authorization'] == 'Bearer new'
            ? _json(200, {
                'data': {'ok': true}
              })
            : _json(401, {
                'error': {'code': 'unauthorized', 'message': ''}
              });
      }),
    );
    expect(await api.getMap('/me'), {'ok': true});
    expect(refreshes, 1);
    expect(auth.session!.refreshToken, 'rt2');
  });

  test('a refused refresh signs the person out', () async {
    final auth = _Auth(s);
    final api = HttpApi(
      baseUrl: 'https://x',
      auth: auth,
      deviceId: 'd',
      client: MockClient((r) async => _json(401, {
            'error': {'code': 'unauthorized', 'message': ''}
          })),
    );
    await expectLater(api.getMap('/me'), throwsA(isA<ApiException>()));
    expect(auth.didExpire, isTrue);
  });

  test('sessions survive a round trip through storage', () {
    final back = AuthSession.decode(s.encode())!;
    expect(back.accessToken, 'old');
    expect(back.refreshToken, 'rt1');
    expect(AuthSession.decode('not json'), isNull);
  });

  test('POST sends one Idempotency-Key, reused on the retry after a refresh', () async {
    final keys = <String?>[];
    final api = HttpApi(
      baseUrl: 'https://x/api/v1',
      auth: _Auth(s),
      deviceId: 'd1',
      client: MockClient((r) async {
        if (r.url.path.endsWith('/auth/refresh')) {
          return _json(200, {
            'data': {'accessToken': 'new', 'refreshToken': 'rt2', 'expiresIn': 900, 'tokenType': 'Bearer'}
          });
        }
        keys.add(r.headers['Idempotency-Key']);
        if (r.headers['Authorization'] == 'Bearer old') return _json(401, {'error': {'code': 'token_expired', 'message': ''}});
        return _json(201, {'data': {'publicId': 'o1'}});
      }),
    );
    expect(await api.send('POST', '/orders/from-prescription', body: const {}), {'publicId': 'o1'});
    expect(keys, hasLength(2));
    expect(keys.first, matches(RegExp(r'^[0-9a-f]{8}-[0-9a-f]{4}-4[0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$')));
    expect(keys.last, keys.first);
    keys.clear();
    await api.getMap('/wallet').catchError((_) => <String, dynamic>{});
    expect(keys.single, isNull);
  });

  test('refreshes before the token runs out instead of waiting for a 401', () async {
    final auth = _Auth(AuthSession(
        mobile: '9876543210', accessToken: 'old', refreshToken: 'rt1', expiresAt: DateTime.now().toUtc().add(const Duration(seconds: 20))));
    final seen = <String>[];
    final api = HttpApi(
      baseUrl: 'https://x',
      auth: auth,
      deviceId: 'd',
      client: MockClient((r) async {
        seen.add('${r.url.path} ${r.headers['Authorization'] ?? ''}');
        if (r.url.path == '/auth/refresh') {
          return _json(200, {
            'data': {'accessToken': 'new', 'accessTokenExpiresIn': 900, 'refreshToken': 'rt2', 'refreshTokenExpiresIn': 1000}
          });
        }
        return _json(200, {
          'data': {'ok': true}
        });
      }),
    );
    expect(await api.getMap('/me'), {'ok': true});
    expect(seen, ['/auth/refresh ', '/me Bearer new']);
    expect(auth.session!.expiresAt!.isAfter(DateTime.now().toUtc().add(const Duration(minutes: 14))), isTrue);
  });
}
