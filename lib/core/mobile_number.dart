/// Indian mobile numbers. The API stores 10 digits and accepts `+91`,
/// spaces and dashes on input.
abstract final class MobileNumber {
  /// Returns the 10-digit number, or null when [input] is not a valid
  /// Indian mobile number (10 digits starting with 6 to 9).
  static String? normalize(String input) {
    var digits = input.replaceAll(RegExp(r'\D'), '');
    if (digits.length == 12 && digits.startsWith('91')) {
      digits = digits.substring(2);
    } else if (digits.length == 11 && digits.startsWith('0')) {
      digits = digits.substring(1);
    }
    if (digits.length != 10) return null;
    if (!RegExp(r'^[6-9]').hasMatch(digits)) return null;
    return digits;
  }

  /// "9876543210" becomes "98xxxxxx10".
  static String mask(String tenDigits) {
    if (tenDigits.length != 10) return tenDigits;
    return '${tenDigits.substring(0, 2)}xxxxxx${tenDigits.substring(8)}';
  }

  /// "9876543210" becomes "+91 98765 43210".
  static String pretty(String tenDigits) {
    if (tenDigits.length != 10) return tenDigits;
    return '+91 ${tenDigits.substring(0, 5)} ${tenDigits.substring(5)}';
  }
}
