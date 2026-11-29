/// A signed-in person's session.
class AuthSession {
  const AuthSession({required this.mobile, required this.accessToken, this.name});

  /// 10 digits, no country code.
  final String mobile;
  final String accessToken;
  final String? name;
}

/// Sign-in with a mobile number and a one-time code. The Fake version works
/// without a server; the real one calls `/auth/otp/request` and
/// `/auth/otp/verify` from the API contract.
abstract interface class AuthRepository {
  Future<void> requestOtp(String mobile);
  Future<AuthSession> verifyOtp(String mobile, String otp);
  Future<void> signOut();
}
