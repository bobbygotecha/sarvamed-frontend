import 'package:flutter_test/flutter_test.dart';
import 'package:sarvamed/core/data/api_exception.dart';
import 'package:sarvamed/features/auth/fake_auth_repository.dart';

void main() {
  final repo = FakeAuthRepository(delay: Duration.zero);

  test('accepts the sample code', () async {
    final s = await repo.verifyOtp('+91 98765 43210', '123456');
    expect(s.mobile, '9876543210');
    expect(s.accessToken, isNotEmpty);
  });

  test('rejects a wrong code with invalid_otp', () async {
    await expectLater(
      repo.verifyOtp('9876543210', '000000'),
      throwsA(isA<ApiException>().having((e) => e.code, 'code', 'invalid_otp')),
    );
  });

  test('rejects a bad mobile number', () async {
    await expectLater(
      repo.requestOtp('123'),
      throwsA(isA<ApiException>().having((e) => e.code, 'code', 'invalid_mobile')),
    );
  });

  test('friendlyError maps codes to plain language', () {
    expect(friendlyError(const ApiException('invalid_otp')), contains('try again'));
    expect(friendlyError(Exception('x')), contains('Something went wrong'));
  });

  test('Google and Apple sample sign-ins have no mobile yet', () async {
    final g = await repo.signInWithGoogle('t');
    expect(g.hasMobile, isFalse);
    expect(g.needsDetails, isTrue);
    final a = await repo.signInWithApple('t', fullName: 'Ananya');
    expect(a.name, 'Ananya');
  });
}
