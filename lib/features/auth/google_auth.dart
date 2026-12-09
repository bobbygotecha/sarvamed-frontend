import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_sign_in/google_sign_in.dart';

import '../../core/data/api_exception.dart';

/// The Google OAuth clients, given at build time:
///
///   --dart-define=SARVAMED_GOOGLE_SERVER_CLIENT_ID=<web client id>
///   --dart-define=SARVAMED_GOOGLE_IOS_CLIENT_ID=<ios client id>
///
/// The server client id is the "audience" the API checks the token against,
/// so it must be the same one the backend is configured with. The iOS client
/// id also goes into Info.plist (`tool/patch_platforms.sh` does that).
class GoogleConfig {
  const GoogleConfig._();
  static const serverClientId = String.fromEnvironment('SARVAMED_GOOGLE_SERVER_CLIENT_ID');
  static const iosClientId = String.fromEnvironment('SARVAMED_GOOGLE_IOS_CLIENT_ID');
  static bool get configured => serverClientId.isNotEmpty;
}

/// Asks Google who the person is and returns the id token for `/auth/google`,
/// or null when they close the Google sheet. Replaced in tests.
final googleIdTokenProvider = Provider<Future<String?> Function()>((ref) => _googleIdToken);

GoogleSignIn? _client;

Future<String?> _googleIdToken() async {
  if (!GoogleConfig.configured) throw const ApiException('google_not_configured', status: 0);
  final g = _client ??= GoogleSignIn(
    scopes: const ['email', 'profile'],
    serverClientId: GoogleConfig.serverClientId,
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
