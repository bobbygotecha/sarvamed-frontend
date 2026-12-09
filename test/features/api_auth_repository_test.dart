import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:sarvamed/core/api/http_api.dart';
import 'package:sarvamed/core/data/api_exception.dart';
import 'package:sarvamed/features/auth/api_auth_repository.dart';
import 'package:sarvamed/features/auth/auth_repository.dart';

class _Auth implements SessionAccess {
  _Auth([this.session]);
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
  test('sends the code, then signs in with the request id and device', () async {
    final seen = <String, Map<String, dynamic>>{};
    final api = HttpApi(
      baseUrl: 'https://x/api/v1',
      auth: _Auth(),
      deviceId: 'dev-1',
      client: MockClient((r) async {
        seen[r.url.path] = jsonDecode(r.body) as Map<String, dynamic>;
        if (r.url.path.endsWith('/auth/login')) {
          return _json(200, {
            'data': {'requestId': 'otp_1', 'expiresIn': 300, 'resendIn': 45, 'maskedMobile': '98xxxxxx10'}
          });
        }
        return _json(200, {
          'data': {
            'accessToken': 'at',
            'refreshToken': 'rt',
            'isNewUser': false,
            'role': 'customer',
            'profile': {
              'personalDetails': {'name': 'Ananya Sharma'}
            }
          }
        });
      }),
    );
    final repo = ApiAuthRepository(api);
    expect(await repo.requestOtp('98765 43210'), 45);
    expect(seen['/api/v1/auth/login'], {'channel': 'otp', 'mobile': '+919876543210', 'deliverVia': 'sms'});

    final s = await repo.verifyOtp('9876543210', '482913');
    final body = seen['/api/v1/auth/verify']!;
    expect(body['channel'], 'otp');
    expect(body['requestId'], 'otp_1');
    expect(body['otp'], '482913');
    expect((body['device'] as Map)['deviceId'], 'dev-1');
    expect(s.accessToken, 'at');
    expect(s.refreshToken, 'rt');
    expect(s.name, 'Ananya Sharma');
    expect(s.isNewUser, isFalse);
  });

  test('a wrong code comes back as invalid_otp', () async {
    final api = HttpApi(
      baseUrl: 'https://x',
      auth: _Auth(),
      deviceId: 'd',
      client: MockClient((r) async => r.url.path.endsWith('/login')
          ? _json(200, {
              'data': {'requestId': 'otp_1', 'expiresIn': 300, 'resendIn': 30}
            })
          : _json(400, {
              'error': {'code': 'invalid_otp', 'message': 'Wrong code'}
            })),
    );
    final repo = ApiAuthRepository(api);
    await repo.requestOtp('9876543210');
    await expectLater(
        repo.verifyOtp('9876543210', '000000'), throwsA(isA<ApiException>().having((e) => e.code, 'code', 'invalid_otp')));
  });

  test('a server error while refreshing keeps the person signed in', () async {
    const s = AuthSession(mobile: '9876543210', accessToken: 'old', refreshToken: 'rt1');
    final auth = _Auth(s);
    final api = HttpApi(
      baseUrl: 'https://x',
      auth: auth,
      deviceId: 'd',
      client: MockClient((r) async => r.url.path == '/auth/refresh'
          ? _json(503, {
              'error': {'code': 'unavailable', 'message': ''}
            })
          : _json(401, {
              'error': {'code': 'token_expired', 'message': ''}
            })),
    );
    await expectLater(api.getMap('/me'), throwsA(isA<ApiException>()));
    expect(auth.didExpire, isFalse);
    expect(auth.session, isNotNull);
  });

  test('Google sign-in posts the id token and device, and reads the session', () async {
    Map<String, dynamic>? body;
    final api = HttpApi(
      baseUrl: 'https://x/api/v1',
      auth: _Auth(),
      deviceId: 'dev-1',
      client: MockClient((r) async {
        expect(r.url.path, '/api/v1/auth/verify');
        body = jsonDecode(r.body) as Map<String, dynamic>;
        return _json(200, {
          'data': {
            'accessToken': 'at',
            'refreshToken': 'rt',
            'isNewUser': true,
            'role': 'customer',
            'profile': {
              'mobile': null,
              'personalDetails': {'name': 'Ananya'}
            }
          }
        });
      }),
    );
    final s = await ApiAuthRepository(api).signInWithGoogle('google-id-token');
    expect(body!['channel'], 'google');
    expect(body!['idToken'], 'google-id-token');
    expect((body!['device'] as Map)['deviceId'], 'dev-1');
    expect(s.accessToken, 'at');
    expect(s.isNewUser, isTrue);
    expect(s.mobile, '');
  });

  test('a Google account that belongs to someone else comes back as account_conflict', () async {
    final api = HttpApi(
      baseUrl: 'https://x',
      auth: _Auth(),
      deviceId: 'd',
      client: MockClient((_) async => _json(403, {
            'error': {'code': 'account_conflict', 'message': 'linked'}
          })),
    );
    await expectLater(ApiAuthRepository(api).signInWithGoogle('t'),
        throwsA(isA<ApiException>().having((e) => e.code, 'code', 'account_conflict')));
    expect(friendlyError(const ApiException('account_conflict')), contains('mobile number'));
  });

  test('falls back to the deprecated routes while the server has no /auth/login', () async {
    final paths = <String>[];
    final api = HttpApi(
      baseUrl: 'https://x',
      auth: _Auth(),
      deviceId: 'd',
      client: MockClient((r) async {
        paths.add(r.url.path);
        if (r.url.path == '/auth/login' || r.url.path == '/auth/verify') {
          return http.Response('Not found', 404);
        }
        if (r.url.path == '/auth/otp/send') {
          return _json(200, {
            'data': {'requestId': 'otp_9', 'expiresIn': 300, 'resendIn': 30}
          });
        }
        final b = jsonDecode(r.body) as Map<String, dynamic>;
        if (r.url.path == '/auth/otp/verify') {
          expect(b['mobile'], '9876543210'); // the old server reads the flat fields
          expect(b['requestId'], 'otp_9');
        }
        return _json(200, {
          'data': {'accessToken': 'at', 'refreshToken': 'rt', 'isNewUser': false, 'role': 'customer', 'profile': {}}
        });
      }),
    );
    final repo = ApiAuthRepository(api);
    await repo.requestOtp('9876543210');
    await repo.verifyOtp('9876543210', '1234');
    await repo.requestOtp('9876543210'); // the second call goes straight to the old route
    await repo.signInWithGoogle('tok');
    expect(paths, [
      '/auth/login',
      '/auth/otp/send',
      '/auth/verify',
      '/auth/otp/verify',
      '/auth/otp/send',
      '/auth/google',
    ]);
  });

  test('a real error from /auth/verify is not mistaken for a missing route', () async {
    final paths = <String>[];
    final api = HttpApi(
      baseUrl: 'https://x',
      auth: _Auth(),
      deviceId: 'd',
      client: MockClient((r) async {
        paths.add(r.url.path);
        return r.url.path == '/auth/login'
            ? _json(200, {
                'data': {'requestId': 'otp_1', 'expiresIn': 300, 'resendIn': 30}
              })
            : _json(400, {
                'error': {'code': 'otp_expired', 'message': ''}
              });
      }),
    );
    final repo = ApiAuthRepository(api);
    await repo.requestOtp('9876543210');
    await expectLater(repo.verifyOtp('9876543210', '000000'), throwsA(isA<ApiException>().having((e) => e.code, 'code', 'otp_expired')));
    expect(paths, ['/auth/login', '/auth/verify']);
  });
}
