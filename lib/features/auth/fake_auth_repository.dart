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
  Future<int> requestOtp(String mobile) async {
    await Future<void>.delayed(delay);
    if (MobileNumber.normalize(mobile) == null) {
      throw const ApiException('invalid_mobile', status: 422);
    }
    return 30;
  }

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
    return const AuthSession(mobile: '9876543210', accessToken: 'sample-token', name: 'Rohan', isNewUser: true);
  }

  @override
  Future<void> signOut() async {}
}
