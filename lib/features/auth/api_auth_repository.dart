import 'dart:io' show Platform;

import '../../core/api/http_api.dart';
import '../../core/data/api_exception.dart';
import '../../core/mobile_number.dart';
import 'auth_repository.dart';

/// Sign-in against the real API: `POST /auth/login` sends a code and
/// `POST /auth/verify` finishes any method (`otp` or `google`), then
/// `/auth/logout`.
///
/// Until the server ships the unified pair, a 404 on either route falls back
/// to the deprecated ones (`/auth/otp/send`, `/auth/otp/verify`,
/// `/auth/google`) and the app keeps using those for the rest of the run.
class ApiAuthRepository implements AuthRepository {
  ApiAuthRepository(this._api, {this.appVersion = '0.1.0'});

  final HttpApi _api;
  final String appVersion;
  String? _requestId;
  bool _oldLogin = false;
  bool _oldVerify = false;

  static bool _missing(ApiException e) => e.status == 404;

  @override
  Future<int> requestOtp(String mobile) async {
    final n = MobileNumber.normalize(mobile);
    if (n == null) throw const ApiException('invalid_mobile', status: 422);
    Object? r;
    if (!_oldLogin) {
      try {
        r = await _api.send('POST', '/auth/login', body: {'channel': 'otp', 'mobile': '+91$n', 'deliverVia': 'sms'}, authed: false);
      } on ApiException catch (e) {
        if (!_missing(e)) rethrow;
        _oldLogin = true;
      }
    }
    if (_oldLogin) {
      r = await _api.send('POST', '/auth/otp/send', body: {'mobile': '+91$n', 'channel': 'sms'}, authed: false);
    }
    final id = r is Map ? r['requestId'] : null;
    _requestId = id == null ? '' : '$id';
    final wait = r is Map ? r['resendIn'] : null;
    return wait is int && wait > 0 ? wait : 30;
  }

  @override
  Future<AuthSession> verifyOtp(String mobile, String otp) async {
    final n = MobileNumber.normalize(mobile);
    if (n == null) throw const ApiException('invalid_mobile', status: 422);
    if (_requestId == null) await requestOtp(n);
    final body = {'channel': 'otp', 'requestId': _requestId, 'otp': otp, 'device': _device()};
    final r = await _verify(body, oldPath: '/auth/otp/verify', oldBody: {
      ...body,
      // The live server (0.2.0) still identifies the code by mobile and
      // reads flat device fields.
      'mobile': n,
      'deviceId': _api.deviceId,
      'deviceName': Platform.isIOS ? 'iPhone' : 'Android phone',
    });
    return _session(r, fallbackMobile: n);
  }

  @override
  Future<AuthSession> signInWithGoogle(String idToken) async {
    final body = {'channel': 'google', 'idToken': idToken, 'device': _device()};
    return _session(await _verify(body, oldPath: '/auth/google', oldBody: {'idToken': idToken, 'device': _device()}));
  }

  /// `POST /auth/verify`, or the deprecated route for this method on a server
  /// that doesn't have it yet.
  Future<Map<String, dynamic>> _verify(Map<String, Object?> body, {required String oldPath, required Map<String, Object?> oldBody}) async {
    Object? r;
    if (!_oldVerify) {
      try {
        r = await _api.send('POST', '/auth/verify', body: body, authed: false);
      } on ApiException catch (e) {
        if (!_missing(e)) rethrow;
        _oldVerify = true;
      }
    }
    if (_oldVerify) r = await _api.send('POST', oldPath, body: oldBody, authed: false);
    return Map<String, dynamic>.from(r as Map);
  }

  Map<String, Object?> _device() => {
        'deviceId': _api.deviceId,
        'platform': Platform.isIOS ? 'ios' : 'android',
        'appVersion': appVersion,
        'osVersion': Platform.operatingSystemVersion,
      };

  /// `AuthTokens` → the app's session. A Google account may have no mobile yet.
  AuthSession _session(Map<String, dynamic> r, {String fallbackMobile = ''}) {
    final profile = r['profile'] is Map ? Map<String, dynamic>.from(r['profile'] as Map) : const <String, dynamic>{};
    final details = profile['personalDetails'] is Map ? profile['personalDetails'] as Map : const {};
    final mobile = '${profile['mobile'] ?? ''}'.replaceAll(RegExp(r'\D'), '');
    return AuthSession(
      mobile: mobile.length >= 10 ? mobile.substring(mobile.length - 10) : fallbackMobile,
      accessToken: '${r['accessToken']}',
      refreshToken: r['refreshToken'] as String?,
      name: details['name'] as String?,
      isNewUser: r['isNewUser'] == true,
    );
  }

  @override
  Future<void> signOut() async {
    try {
      await _api.send('POST', '/auth/logout', body: {'refreshToken': _api.auth.session?.refreshToken});
    } on ApiException {
      // Signing out works offline; the server session simply expires.
    }
  }
}
