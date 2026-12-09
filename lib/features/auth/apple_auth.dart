import 'dart:io' show Platform;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:sign_in_with_apple/sign_in_with_apple.dart';

import '../../core/data/api_exception.dart';

/// What Apple gave the app after the person agreed.
class AppleCredential {
  const AppleCredential({required this.identityToken, this.authorizationCode, this.fullName});
  final String identityToken;
  final String? authorizationCode;

  /// Apple only sends the name the first time a person uses it with this app.
  final String? fullName;
}

/// Sign in with Apple is offered on iOS only; Android hides the button.
bool get appleSignInAvailable => Platform.isIOS;

/// Opens Apple's sheet and returns the credential for `/auth/verify`, or null
/// when the person closes it. Replaced in tests.
final appleCredentialProvider = Provider<Future<AppleCredential?> Function()>((ref) => _appleCredential);

Future<AppleCredential?> _appleCredential() async {
  try {
    final c = await SignInWithApple.getAppleIDCredential(
      scopes: [AppleIDAuthorizationScopes.email, AppleIDAuthorizationScopes.fullName],
    );
    final token = c.identityToken;
    if (token == null || token.isEmpty) throw const ApiException('invalid_token', status: 0);
    final name = [c.givenName, c.familyName].whereType<String>().where((e) => e.trim().isNotEmpty).join(' ');
    return AppleCredential(identityToken: token, authorizationCode: c.authorizationCode, fullName: name.isEmpty ? null : name);
  } on SignInWithAppleAuthorizationException catch (e) {
    if (e.code == AuthorizationErrorCode.canceled) return null;
    throw const ApiException('invalid_token', status: 0);
  }
}
