import '../../core/data/api_exception.dart';
import '../../core/mobile_number.dart';
import 'auth_repository.dart';

/// Sample-data sign-in. Any valid Indian mobile number works and the code is
/// always [validOtp].
class FakeAuthRepository implements AuthRepository {
  FakeAuthRepository({this.delay = const Duration(milliseconds: 600)});

  static const String validOtp = '123456';

  final Duration delay;

  @override
  Future<OtpSent> requestOtp(String mobile, {DeliverVia via = DeliverVia.sms, bool resend = false}) async {
    await Future<void>.delayed(delay);
    if (MobileNumber.normalize(mobile) == null) {
      throw const ApiException('invalid_mobile', status: 422);
    }
    return const OtpSent(requestId: 'sample', length: 6);
  }

  @override
  void resume(String requestId) {}

  @override
  Future<AuthSession> verifyOtp(String mobile, String otp) async {
    await Future<void>.delayed(delay);
    final number = MobileNumber.normalize(mobile);
    if (number == null) {
      throw const ApiException('invalid_mobile', status: 422);
    }
    if (otp != validOtp) {
      throw const ApiException('invalid_otp', status: 401);
    }
    return AuthSession(mobile: number, accessToken: 'sample-token', name: 'Rohan', isNewUser: true);
  }

  @override
  Future<AuthSession> signInWithGoogle(String idToken) async {
    await Future<void>.delayed(delay);
    return const AuthSession(mobile: '', accessToken: 'sample-token', name: 'Rohan', email: 'rohan@example.com', isNewUser: true);
  }

  @override
  Future<AuthSession> signInWithApple(String identityToken, {String? authorizationCode, String? fullName}) async {
    await Future<void>.delayed(delay);
    return AuthSession(mobile: '', accessToken: 'sample-token', name: fullName ?? 'Rohan', email: 'rohan@example.com', isNewUser: true);
  }

  @override
  Future<void> signOut({bool all = false}) async {}
}
