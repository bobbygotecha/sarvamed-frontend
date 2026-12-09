import 'dart:convert';

/// A signed-in person's session.
class AuthSession {
  const AuthSession({
    required this.mobile,
    required this.accessToken,
    this.refreshToken,
    this.name,
    this.isNewUser = false,
  });

  /// 10 digits, no country code.
  final String mobile;
  final String accessToken;

  /// Single use: every refresh returns a new one. Null for sample sessions.
  final String? refreshToken;
  final String? name;

  /// True when this sign-in created the account (show onboarding).
  final bool isNewUser;

  AuthSession copyWith({String? accessToken, String? refreshToken}) => AuthSession(
        mobile: mobile,
        accessToken: accessToken ?? this.accessToken,
        refreshToken: refreshToken ?? this.refreshToken,
        name: name,
        isNewUser: isNewUser,
      );

  String encode() => jsonEncode({'mobile': mobile, 'accessToken': accessToken, 'refreshToken': refreshToken, 'name': name});

  static AuthSession? decode(String? s) {
    if (s == null || s.isEmpty) return null;
    try {
      final j = jsonDecode(s) as Map<String, dynamic>;
      return AuthSession(
        mobile: '${j['mobile']}',
        accessToken: '${j['accessToken']}',
        refreshToken: j['refreshToken'] as String?,
        name: j['name'] as String?,
      );
    } catch (_) {
      return null;
    }
  }
}

/// Sign-in with a mobile number and a one-time code. The Fake version works
/// without a server; [ApiAuthRepository] calls `/auth/otp/send` and
/// `/auth/otp/verify` from the API contract.
abstract interface class AuthRepository {
  /// Sends a code; returns how many seconds before another can be sent.
  Future<int> requestOtp(String mobile);
  Future<AuthSession> verifyOtp(String mobile, String otp);

  /// Signs in with the id token Google gave the app (`/auth/google`).
  Future<AuthSession> signInWithGoogle(String idToken);
  Future<void> signOut();
}
