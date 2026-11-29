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
  final code = error is ApiException ? error.code : null;
  return switch (code) {
    'invalid_mobile' => 'Enter a 10-digit mobile number.',
    'invalid_otp' => "That code isn't right. Please try again.",
    'otp_expired' => 'That code has expired. Send a new one.',
    'otp_rate_limited' => 'Too many codes sent. Please wait a few minutes.',
    'too_many_attempts' => 'Too many tries. Please wait a few minutes.',
    'account_blocked' => 'This account is blocked. Please contact support.',
    'network' => "You're offline. Check your connection and try again.",
    _ => 'Something went wrong. Please try again.',
  };
}
