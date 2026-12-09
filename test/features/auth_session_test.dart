import 'package:flutter_test/flutter_test.dart';
import 'package:sarvamed/features/auth/auth_repository.dart';

void main() {
  test('the server decides the next step; without it a new or unnamed account sets up', () {
    expect(const AuthSession(mobile: '9876543210', accessToken: 'a', name: 'A', next: 'home', isNewUser: true).needsDetails, isFalse);
    expect(const AuthSession(mobile: '9876543210', accessToken: 'a', name: 'A', next: 'profile').needsDetails, isTrue);
    expect(const AuthSession(mobile: '9876543210', accessToken: 'a', name: 'A').needsDetails, isFalse);
    expect(const AuthSession(mobile: '9876543210', accessToken: 'a', name: '  ').needsDetails, isTrue);
    expect(const AuthSession(mobile: '9876543210', accessToken: 'a', name: 'A', isNewUser: true).needsDetails, isTrue);
  });

  test('a session keeps its email and expiry through storage', () {
    final at = DateTime.utc(2026, 12, 9, 10);
    final back = AuthSession.decode(AuthSession(mobile: '', accessToken: 'a', email: 'a@b.com', expiresAt: at).encode())!;
    expect(back.email, 'a@b.com');
    expect(back.expiresAt, at);
    expect(back.hasMobile, isFalse);
  });
}
