import 'package:flutter_test/flutter_test.dart';
import 'package:sarvamed/core/greeting.dart';
import 'package:sarvamed/core/mobile_number.dart';

void main() {
  group('MobileNumber.normalize', () {
    test('accepts 10 digits', () {
      expect(MobileNumber.normalize('9876543210'), '9876543210');
    });
    test('strips +91, spaces and dashes', () {
      expect(MobileNumber.normalize('+91 98765-43210'), '9876543210');
    });
    test('strips a leading 0', () {
      expect(MobileNumber.normalize('09876543210'), '9876543210');
    });
    test('rejects short, long and non-mobile numbers', () {
      expect(MobileNumber.normalize('98765'), isNull);
      expect(MobileNumber.normalize('98765432101'), isNull);
      expect(MobileNumber.normalize('1234567890'), isNull);
      expect(MobileNumber.normalize(''), isNull);
    });
    test('formats for display', () {
      expect(MobileNumber.pretty('9876543210'), '+91 98765 43210');
      expect(MobileNumber.mask('9876543210'), '98xxxxxx10');
    });
  });

  group('greetingFor', () {
    test('changes through the day', () {
      expect(greetingFor(DateTime(2026, 1, 1, 8)), 'Good morning');
      expect(greetingFor(DateTime(2026, 1, 1, 14)), 'Good afternoon');
      expect(greetingFor(DateTime(2026, 1, 1, 20)), 'Good evening');
    });
  });
}
