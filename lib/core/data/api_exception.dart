import 'package:flutter/foundation.dart' show kDebugMode;

import '../i18n.dart';

/// An error from the API, using the same shape as the contract:
/// `{ "error": { "code", "message", "details"? } }`. Screens switch on [code].
class ApiException implements Exception {
  const ApiException(this.code, {this.message = '', this.status = 400, this.details});

  final String code;
  final String message;
  final int status;
  final Map<String, Object?>? details;

  @override
  String toString() => 'ApiException($status $code: $message)';
}

/// Plain-language messages for the error codes screens show to people.
/// Short, warm and specific, as in the design system's voice guide.
String friendlyError(Object? error) {
  final text = _friendly(error);
  // While testing a debug build, show what the server actually said.
  if (kDebugMode && error is ApiException && error.code != 'network') {
    final said = error.message.isNotEmpty ? ' ${error.message}' : '';
    return '$text\n(${error.status} ${error.code}$said)';
  }
  return text;
}

String _friendly(Object? error) {
  final code = error is ApiException ? error.code : null;
  final details = error is ApiException ? error.details : null;
  final wait = details == null ? null : details['retryAfter'];
  final masked = details == null ? null : details['maskedMobile'];
  if ((code == 'otp_rate_limited' || code == 'too_many_attempts' || code == 'rate_limited') && wait is int && wait > 0) {
    final mins = (wait / 60).ceil();
    return mins <= 1 ? tr('Too many tries. Try again in a minute.') : tr('Too many tries. Try again in {0} minutes.').replaceAll('{0}', '$mins');
  }
  if (code == 'account_conflict' && masked is String && masked.isNotEmpty) {
    return tr('This account is linked to {0}. Sign in with that number.').replaceAll('{0}', masked);
  }
  return switch (code) {
    'invalid_mobile' => 'Enter a 10-digit mobile number.',
    'invalid_otp' => "That code isn't right. Please try again.",
    'otp_expired' => 'That code has expired. Send a new one.',
    'otp_rate_limited' => 'Too many codes sent. Please wait a few minutes.',
    'too_many_attempts' => 'Too many tries. Please wait a few minutes.',
    'account_blocked' => 'This account is blocked. Please contact support.',
    'validation_failed' || 'http_422' => 'Please check what you entered and try again.',
    'server_error' => 'Our servers are having a problem. Please try again in a moment.',
    'invalid_token' => "We couldn't confirm your Google account. Please try again.",
    'account_conflict' => 'This Google account is already linked to another SarvaMed account. Sign in with your mobile number.',
    'google_not_configured' => 'Google sign-in is not set up in this build yet. Use your mobile number.',
    'mobile_required' => 'Add your mobile number first so the pharmacist can reach you.',
    'method_unavailable' => 'That sign-in method isn\'t available yet. Use your mobile number.',
    'network' => "You're offline. Check your connection and try again.",
    _ => 'Something went wrong. Please try again.',
  };
}
