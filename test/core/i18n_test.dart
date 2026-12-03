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

  test('Hindi: the most specific rule wins, and its parts are translated', () async {
    await loadLanguage(InMemoryStore());
    await setLanguage(InMemoryStore(), 'hi');
    // "Consult in {0} min" over "{0} min"
    expect(tr('Consult in 10 min'), '10 मिनट में सलाह');
    // dates: month names inside longer text
    expect(tr('Delivered 18 Nov'), '18 नव॰ को पहुँचा');
    expect(tr('Ordered · 18 Nov'), 'ऑर्डर किया · 18 नव॰');
    expect(tr('12 Aug 1994'), '12 अग॰ 1994');
    // names inside a rule, medicine names untouched
    expect(tr('For Papa · Telmisartan, Metformin'), 'पापा के लिए · Telmisartan, Metformin');
    expect(tr('Papa’s Telma 40 expires today'), 'पापा की Telma 40 आज एक्सपायर हो रही है');
    // widget labels with placeholders stay rules
    expect(tr('Next dose · {0}'), 'अगली ख़ुराक · {0}');
    await setLanguage(InMemoryStore(), 'en');
  });
}
