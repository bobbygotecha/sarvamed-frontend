import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/api/http_api.dart';
import '../../core/device/push.dart';
import '../../core/live_config.dart';
import '../../core/providers.dart';
import 'api_auth_repository.dart';
import 'auth_repository.dart';
import 'fake_auth_repository.dart';

const _kOnboarded = 'onboarded';

final authRepositoryProvider = Provider<AuthRepository>((ref) {
  if (ref.watch(appConfigProvider).useSampleData) return FakeAuthRepository();
  return ApiAuthRepository(
    ref.watch(httpApiProvider),
    appVersion: appVersion,
    consentVersion: () => ref.read(liveConfigProvider).raw['consentVersion'] as String?,
    pushToken: () => ref.read(pushTokenProvider),
  );
});

/// The phone's push token, once push has one (`core/device/push.dart`).
/// Empty while push is off; sign-in then simply leaves it out.
final pushTokenProvider = StateProvider<String?>((ref) => null);

/// The session found in secure storage at launch (set by `main`).
final restoredSessionProvider = Provider<AuthSession?>((ref) => null);

/// Tells the router when to re-check where a person should be, and keeps
/// the session in secure storage so people stay signed in.
class AuthState extends ChangeNotifier implements SessionAccess {
  AuthState(this._ref) : _session = _ref.read(restoredSessionProvider);

  final Ref _ref;
  AuthSession? _session;

  @override
  AuthSession? get session => _session;
  bool get signedIn => _session != null;

  /// A Google or Apple sign-up that hasn't added a mobile number yet. Orders
  /// need one so the pharmacist and the delivery person can reach the person.
  bool get needsMobile => _session != null && !_session!.hasMobile && _session!.accessToken != 'demo';
  bool get onboarded => _ref.read(keyValueStoreProvider).getString(_kOnboarded) == '1';

  Future<void> markOnboarded() async {
    await _ref.read(keyValueStoreProvider).setString(_kOnboarded, '1');
    notifyListeners();
  }

  Future<void> signIn(AuthSession session) async {
    _session = session;
    notifyListeners();
    await _ref.read(sessionStoreProvider).write(session);
    // Push for this person (nothing happens while push is off).
    unawaited(registerPushDevice(_ref.read));
  }

  @override
  Future<void> refreshed(AuthSession session) async {
    _session = session;
    await _ref.read(sessionStoreProvider).write(session);
  }

  @override
  Future<void> expired() async {
    _session = null;
    notifyListeners();
    await _ref.read(sessionStoreProvider).clear();
  }

  Future<void> signOut({bool all = false}) async {
    // While the session still works: stop push to this phone.
    await unregisterPushDevice(_ref.read);
    await _ref.read(authRepositoryProvider).signOut(all: all);
    await expired();
  }

  /// Saves the details step's results on the session.
  Future<void> updateProfile({String? mobile, String? name, String? email}) async {
    final s = _session;
    if (s == null) return;
    _session = s.copyWith(mobile: mobile, name: name, email: email);
    await _ref.read(sessionStoreProvider).write(_session!);
    notifyListeners();
  }
}

final authStateProvider = Provider<AuthState>((ref) {
  final state = AuthState(ref);
  ref.onDispose(state.dispose);
  return state;
});
