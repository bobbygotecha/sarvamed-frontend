import 'dart:io' show Platform;

import '../../core/api/http_api.dart';
import '../../core/data/api_exception.dart';
import '../../core/mobile_number.dart';
import 'auth_repository.dart';

/// Sign-in against the real API (`/auth/otp/send`, `/auth/otp/verify`,
/// `/auth/google`, `/auth/logout`).
class ApiAuthRepository implements AuthRepository {
  ApiAuthRepository(this._api, {this.appVersion = '0.1.0'});

  final HttpApi _api;
  final String appVersion;
  String? _requestId;

  @override
  Future<int> requestOtp(String mobile) async {
    final n = MobileNumber.normalize(mobile);
    if (n == null) throw const ApiException('invalid_mobile', status: 422);
    final r = await _api.send('POST', '/auth/otp/send', body: {'mobile': '+91$n', 'channel': 'sms'}, authed: false);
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
    final r = Map<String, dynamic>.from(await _api.send('POST', '/auth/otp/verify',
        body: {
          'requestId': _requestId,
          // The live server (0.2.0) still identifies the code by mobile and
          // reads flat device fields; send both until it takes the contract body.
          'mobile': n,
          'deviceId': _api.deviceId,
          'deviceName': Platform.isIOS ? 'iPhone' : 'Android phone',
          'otp': otp,
          'device': _device(),
        },
        authed: false) as Map);
    return _session(r, fallbackMobile: n);
  }

  @override
  Future<AuthSession> signInWithGoogle(String idToken) async {
    final r = Map<String, dynamic>.from(await _api.send('POST', '/auth/google',
        body: {'idToken': idToken, 'device': _device()}, authed: false) as Map);
    return _session(r);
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
