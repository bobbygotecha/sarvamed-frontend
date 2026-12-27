import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_sign_in/google_sign_in.dart';

import '../../core/data/api_exception.dart';

/// The Google OAuth clients, given at build time:
///
/// The iOS client id is built in, and `tool/patch_platforms.sh` writes the same
/// id into Info.plist. The API accepts tokens issued for it (its
/// GOOGLE_CLIENT_ID lists every client id). To use other clients, override with:
///
///   --dart-define=SARVAMED_GOOGLE_IOS_CLIENT_ID=<ios client id>
///   --dart-define=SARVAMED_GOOGLE_SERVER_CLIENT_ID=<web client id>   (optional)
class GoogleConfig {
  const GoogleConfig._();
  /// Optional. Only a build for another environment needs to set it; the
  /// server accepts tokens issued for the app's own client id.
  static const serverClientId = String.fromEnvironment('SARVAMED_GOOGLE_SERVER_CLIENT_ID');

  /// The iOS client id. It is built in, so no build flag is needed. A Google
  /// iOS client belongs to one bundle id: the customer app is
  /// com.sarvamed.customer now, so it needs a client made for that id
  /// (docs/TEST_ON_ONE_PHONE.md, "After changing the ids").
  static const iosClientId = String.fromEnvironment('SARVAMED_GOOGLE_IOS_CLIENT_ID', defaultValue: '752492988950-keac3tgbk0bgstck73m7va0m2ggska5m.apps.googleusercontent.com'); // i18n: keep
  static bool get configured => iosClientId.isNotEmpty || serverClientId.isNotEmpty;
}

/// Asks Google who the person is and returns the id token for `/auth/google`,
/// or null when they close the Google sheet. Replaced in tests.
final googleIdTokenProvider = Provider<Future<String?> Function()>((ref) => _googleIdToken);

GoogleSignIn? _client;

Future<String?> _googleIdToken() async {
  if (!GoogleConfig.configured) throw const ApiException('google_not_configured', status: 0);
  final g = _client ??= GoogleSignIn(
    scopes: const ['email', 'profile'],
    serverClientId: GoogleConfig.serverClientId.isEmpty ? null : GoogleConfig.serverClientId,
    clientId: GoogleConfig.iosClientId.isEmpty ? null : GoogleConfig.iosClientId,
  );
  try {
    // A fresh choice of account every time, not the last one silently.
    await g.signOut();
    final account = await g.signIn();
    if (account == null) return null;
    final token = (await account.authentication).idToken;
    if (token == null || token.isEmpty) throw const ApiException('invalid_token', status: 0);
    return token;
  } on ApiException {
    rethrow;
  } catch (_) {
    throw const ApiException('invalid_token', status: 0);
  }
}
