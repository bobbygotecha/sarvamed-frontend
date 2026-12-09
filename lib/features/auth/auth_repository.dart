import 'dart:convert';

/// A signed-in person's session.
class AuthSession {
  const AuthSession({
    required this.mobile,
    required this.accessToken,
    this.refreshToken,
    this.name,
    this.email,
    this.isNewUser = false,
    this.expiresAt,
    this.next,
  });

  /// 10 digits, no country code. Empty for a Google or Apple sign-up that
  /// hasn't added a mobile number yet.
  final String mobile;
  final String accessToken;

  /// Single use: every refresh returns a new one. Null for sample sessions.
  final String? refreshToken;
  final String? name;
  final String? email;

  /// True when this sign-in created the account (show onboarding).
  final bool isNewUser;

  /// When the access token stops working; the app refreshes just before.
  final DateTime? expiresAt;

  /// The server's answer to "where next": `home` or `profile`. Sign-in only.
  final String? next;

  bool get hasMobile => mobile.length >= 10;

  /// Whether to show the details step after sign-in. The server's `next`
  /// wins; without it, a new account or one with no name goes there.
  bool get needsDetails => next != null ? next == 'profile' : (isNewUser || (name ?? '').trim().isEmpty);

  AuthSession copyWith({
    String? mobile,
    String? accessToken,
    String? refreshToken,
    String? name,
    String? email,
    DateTime? expiresAt,
  }) =>
      AuthSession(
        mobile: mobile ?? this.mobile,
        accessToken: accessToken ?? this.accessToken,
        refreshToken: refreshToken ?? this.refreshToken,
        name: name ?? this.name,
        email: email ?? this.email,
        isNewUser: isNewUser,
        expiresAt: expiresAt ?? this.expiresAt,
        next: next,
      );

  String encode() => jsonEncode({
        'mobile': mobile,
        'accessToken': accessToken,
        'refreshToken': refreshToken,
        'name': name,
        'email': email,
        'expiresAt': expiresAt?.toUtc().toIso8601String(),
      });

  static AuthSession? decode(String? s) {
    if (s == null || s.isEmpty) return null;
    try {
      final j = jsonDecode(s) as Map<String, dynamic>;
      return AuthSession(
        mobile: '${j['mobile']}',
        accessToken: '${j['accessToken']}',
        refreshToken: j['refreshToken'] as String?,
        name: j['name'] as String?,
        email: j['email'] as String?,
        expiresAt: j['expiresAt'] is String ? DateTime.tryParse(j['expiresAt'] as String) : null,
      );
    } catch (_) {
      return null;
    }
  }
}

/// What the server said about the code it just sent.
class OtpSent {
  const OtpSent({this.resendIn = 30, this.length, this.requestId = '', this.maskedMobile});

  /// Seconds before another code can be sent.
  final int resendIn;

  /// Digits in the code, or null when the server doesn't say (the older
  /// server's test code has 4 digits, real ones 6).
  final int? length;
  final String requestId;
  final String? maskedMobile;
}

/// How a code is delivered.
enum DeliverVia { sms, whatsapp, auto }

/// The ways to sign in; the last one used is remembered.
enum LoginMethod { otp, google, apple }

/// Sign-in with a mobile number and a one-time code, or with Google or
/// Apple. The Fake version works without a server; [ApiAuthRepository] calls
/// `POST /auth/login` and `POST /auth/verify` from the API contract.
abstract interface class AuthRepository {
  /// Sends a code. [resend] ties it to the code already sent, so the server
  /// keeps one window and enforces the wait.
  Future<OtpSent> requestOtp(String mobile, {DeliverVia via = DeliverVia.sms, bool resend = false});

  /// Carries on with a code sent earlier (the app was closed in between).
  void resume(String requestId);

  Future<AuthSession> verifyOtp(String mobile, String otp);

  /// Signs in with the id token Google gave the app.
  Future<AuthSession> signInWithGoogle(String idToken);

  /// Signs in with Apple's identity token. [fullName] only exists the first
  /// time a person uses Apple with this app.
  Future<AuthSession> signInWithApple(String identityToken, {String? authorizationCode, String? fullName});

  /// Signs out this device, or every device when [all].
  Future<void> signOut({bool all = false});
}
