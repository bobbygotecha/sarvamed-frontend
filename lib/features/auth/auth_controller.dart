import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/providers.dart';
import 'auth_repository.dart';
import 'fake_auth_repository.dart';

const _kOnboarded = 'onboarded';

final authRepositoryProvider = Provider<AuthRepository>((ref) {
  // The real, Dio-based repository replaces this when sample data is off.
  return FakeAuthRepository();
});

/// Tells the router when to re-check where a person should be.
class AuthState extends ChangeNotifier {
  AuthState(this._ref);

  final Ref _ref;
  AuthSession? _session;

  AuthSession? get session => _session;
  bool get signedIn => _session != null;
  bool get onboarded =>
      _ref.read(keyValueStoreProvider).getString(_kOnboarded) == '1';

  Future<void> markOnboarded() async {
    await _ref.read(keyValueStoreProvider).setString(_kOnboarded, '1');
    notifyListeners();
  }

  void signIn(AuthSession session) {
    _session = session;
    notifyListeners();
  }

  Future<void> signOut() async {
    await _ref.read(authRepositoryProvider).signOut();
    _session = null;
    notifyListeners();
  }
}

final authStateProvider = Provider<AuthState>((ref) {
  final state = AuthState(ref);
  ref.onDispose(state.dispose);
  return state;
});
