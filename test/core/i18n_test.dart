import 'package:flutter_test/flutter_test.dart';
import 'package:sarvamed/core/data/key_value_store.dart';
import 'package:sarvamed/core/i18n.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('Hindi: exact strings, templates and untranslated fallbacks', () async {
    await loadLanguage(InMemoryStore());
    await setLanguage(InMemoryStore(), 'hi');
    expect(tr('Try again'), 'फिर से कोशिश करें');
    expect(tr('6 records for your family'), 'आपके परिवार के 6 रिकॉर्ड');
    expect(tr('Order #SM-1'), 'ऑर्डर #SM-1');
    expect(tr('Telmisartan 40 mg'), 'Telmisartan 40 mg');
    await setLanguage(InMemoryStore(), 'en');
    expect(tr('Try again'), 'Try again');
  });
}
