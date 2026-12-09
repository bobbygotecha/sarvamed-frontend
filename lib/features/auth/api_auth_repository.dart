import 'dart:io' show Platform;

import '../../core/api/http_api.dart';
import '../../core/data/api_exception.dart';
import '../../core/mobile_number.dart';
import 'auth_repository.dart';

/// Sign-in against the real API: `POST /auth/login` sends a code and
/// `POST /auth/verify` finishes any method (`otp`, `google` or `apple`), then
/// `/auth/logout`.
///
/// Until the server ships the unified pair, a 404 on either route falls back
/// to the deprecated ones (`/auth/otp/send`, `/auth/otp/verify`,
/// `/auth/google`) and the app keeps using those for the rest of the run.
/// Apple has no deprecated route, so it just isn't available there.
class ApiAuthRepository implements AuthRepository {
  ApiAuthRepository(
    this._api, {
    this.appVersion = '0.1.0',
    this.consentVersion,
    this.pushToken,
    this.retryDelay = const Duration(milliseconds: 800),
  });

  final HttpApi _api;
  final String appVersion;

  /// The consent version from `/app/config`, recorded with a sign-in.
  final String? Function()? consentVersion;

  /// The phone's push token, when it has one.
  final String? Function()? pushToken;

  /// Wait before the one retry of a code request that failed on the network.
  final Duration retryDelay;

  String? _requestId;
  bool _oldLogin = false;
  bool _oldVerify = false;

  static bool _missing(ApiException e) => e.status == 404;

  @override
  void resume(String requestId) => _requestId = requestId;

  @override
  Future<OtpSent> requestOtp(String mobile, {DeliverVia via = DeliverVia.sms, bool resend = false}) async {
    final n = MobileNumber.normalize(mobile);
    if (n == null) throw const ApiException('invalid_mobile', status: 422);
    Object? r;
    try {
      r = await _login(n, via, resend);
    } on ApiException catch (e) {
      // One quiet retry for a dropped connection; the same idempotency
      // window on the server keeps it to one message.
      if (e.code != 'network') rethrow;
      await Future<void>.delayed(retryDelay);
      r = await _login(n, via, resend);
    }
    final m = r is Map ? r : const {};
    final id = m['requestId'];
    _requestId = id == null ? '' : '$id';
    final wait = m['resendIn'];
    final len = m['otpLength'];
    return OtpSent(
      requestId: _requestId!,
      resendIn: wait is int && wait > 0 ? wait : 30,
      length: len == 4 || len == 6 ? len as int : null,
      maskedMobile: m['maskedMobile'] as String?,
    );
  }

  Future<Object?> _login(String n, DeliverVia via, bool resend) async {
    if (!_oldLogin) {
      try {
        return await _api.send('POST', '/auth/login',
            body: {
              'channel': 'otp',
              'mobile': '+91$n',
              'deliverVia': via.name,
              if (resend && (_requestId ?? '').isNotEmpty) 'resendOf': _requestId,
            },
            authed: false);
      } on ApiException catch (e) {
        if (!_missing(e)) rethrow;
        _oldLogin = true;
      }
    }
    // The old route only knows sms and whatsapp.
    return _api.send('POST', '/auth/otp/send', body: {'mobile': '+91$n', 'channel': via == DeliverVia.whatsapp ? 'whatsapp' : 'sms'}, authed: false);
  }

  @override
  Future<AuthSession> verifyOtp(String mobile, String otp) async {
    final n = MobileNumber.normalize(mobile);
    if (n == null) throw const ApiException('invalid_mobile', status: 422);
    if (_requestId == null) await requestOtp(n);
    final body = {'channel': 'otp', 'requestId': _requestId, 'otp': otp, 'device': _device(), ..._consent()};
    final r = await _verify(body, oldPath: '/auth/otp/verify', oldBody: {
      'requestId': _requestId,
      'otp': otp,
      'device': _device(),
      // The live server (0.2.0) still identifies the code by mobile and
      // reads flat device fields.
      'mobile': n,
      'deviceId': _api.deviceId,
      'deviceName': Platform.isIOS ? 'iPhone' : 'Android phone',
    });
    _requestId = null; // a code works once
    return _session(r, fallbackMobile: n);
  }

  @override
  Future<AuthSession> signInWithGoogle(String idToken) async {
    final body = {'channel': 'google', 'idToken': idToken, 'device': _device(), ..._consent()};
    return _session(await _verify(body, oldPath: '/auth/google', oldBody: {'idToken': idToken, 'device': _device()}));
  }

  @override
  Future<AuthSession> signInWithApple(String identityToken, {String? authorizationCode, String? fullName}) async {
    final body = {
      'channel': 'apple',
      'identityToken': identityToken,
      if (authorizationCode != null) 'authorizationCode': authorizationCode,
      if ((fullName ?? '').trim().isNotEmpty) 'fullName': fullName!.trim(),
      'device': _device(),
      ..._consent(),
    };
    return _session(await _verify(body));
  }

  /// `POST /auth/verify`, or the deprecated route for this method on a server
  /// that doesn't have it yet (none for Apple).
  Future<Map<String, dynamic>> _verify(Map<String, Object?> body, {String? oldPath, Map<String, Object?>? oldBody}) async {
    Object? r;
    if (!_oldVerify || oldPath == null) {
      try {
        r = await _api.send('POST', '/auth/verify', body: body, authed: false);
      } on ApiException catch (e) {
        if (!_missing(e)) rethrow;
        if (oldPath == null) throw const ApiException('method_unavailable', status: 404);
        _oldVerify = true;
      }
    }
    if (_oldVerify && oldPath != null) r = await _api.send('POST', oldPath, body: oldBody, authed: false);
    return Map<String, dynamic>.from(r as Map);
  }

  Map<String, Object?> _consent() {
    final v = consentVersion?.call();
    return v == null || v.isEmpty ? const {} : {'consentVersion': v};
  }

  Map<String, Object?> _device() {
    final token = pushToken?.call();
    return {
      'deviceId': _api.deviceId,
      'platform': Platform.isIOS ? 'ios' : 'android',
      'appVersion': appVersion,
      'osVersion': osVersionLabel(Platform.operatingSystemVersion),
      if (token != null && token.isNotEmpty) 'pushToken': token,
    };
  }

  /// `AuthTokens` → the app's session. A Google or Apple account may have no
  /// mobile yet.
  AuthSession _session(Map<String, dynamic> r, {String fallbackMobile = ''}) {
    final profile = r['profile'] is Map ? Map<String, dynamic>.from(r['profile'] as Map) : const <String, dynamic>{};
    final details = profile['personalDetails'] is Map ? profile['personalDetails'] as Map : const {};
    final mobile = '${profile['mobile'] ?? ''}'.replaceAll(RegExp(r'\D'), '');
    final secs = r['accessTokenExpiresIn'];
    return AuthSession(
      mobile: mobile.length >= 10 ? mobile.substring(mobile.length - 10) : fallbackMobile,
      accessToken: '${r['accessToken']}',
      refreshToken: r['refreshToken'] as String?,
      name: details['name'] as String?,
      email: profile['email'] as String?,
      isNewUser: r['isNewUser'] == true,
      expiresAt: secs is int && secs > 0 ? DateTime.now().toUtc().add(Duration(seconds: secs)) : null,
      next: r['next'] is String ? r['next'] as String : null,
    );
  }

  @override
  Future<void> signOut({bool all = false}) async {
    try {
      await _api.send('POST', '/auth/logout', body: {'refreshToken': _api.auth.session?.refreshToken, if (all) 'all': true});
    } on ApiException {
      // Signing out works offline; the server session simply expires.
    }
  }
}

/// The short OS version the server accepts (at most 24 characters).
/// `Platform.operatingSystemVersion` is a long sentence on iOS
/// ("Version 18.1 (Build 22B83)"), so only the number is sent.
String osVersionLabel(String raw) {
  final m = RegExp(r'\d+(\.\d+)+').firstMatch(raw);
  final v = (m?.group(0) ?? raw).trim();
  return v.length <= 24 ? v : v.substring(0, 24);
}
