import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../features/auth/auth_repository.dart';
import 'key_value_store.dart';

/// Flags and cached values, kept across launches.
class PrefsStore implements KeyValueStore {
  PrefsStore(this._p);
  final SharedPreferences _p;

  @override
  String? getString(String key) => _p.getString(key);

  @override
  Future<void> setString(String key, String value) => _p.setString(key, value);

  @override
  Future<void> remove(String key) => _p.remove(key);
}

/// Where the signed-in session lives. Health data: tokens go in the
/// Keychain (iOS) or the Keystore (Android), never in plain preferences.
abstract interface class SessionStore {
  Future<AuthSession?> read();
  Future<void> write(AuthSession session);
  Future<void> clear();
}

class SecureSessionStore implements SessionStore {
  static const _key = 'session';
  final _s = const FlutterSecureStorage(
    iOptions: IOSOptions(accessibility: KeychainAccessibility.first_unlock_this_device),
    aOptions: AndroidOptions(encryptedSharedPreferences: true),
  );

  @override
  Future<AuthSession?> read() async {
    try {
      return AuthSession.decode(await _s.read(key: _key));
    } catch (_) {
      return null;
    }
  }

  @override
  Future<void> write(AuthSession session) => _s.write(key: _key, value: session.encode());

  @override
  Future<void> clear() => _s.delete(key: _key);
}

class InMemorySessionStore implements SessionStore {
  AuthSession? _s;

  @override
  Future<AuthSession?> read() async => _s;

  @override
  Future<void> write(AuthSession session) async => _s = session;

  @override
  Future<void> clear() async => _s = null;
}
