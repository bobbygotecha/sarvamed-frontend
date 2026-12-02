import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sarvamed/native/data/cabinet.dart';
import 'package:sarvamed/native/kit/pickers.dart' show clock;
import 'package:sarvamed/native/screens/cabinet.dart';

void main() {
  setUp(() => clock = () => DateTime(2026, 12, 2, 10));
  tearDown(() => clock = DateTime.now);

  test('sample cabinet: one expired, one expiring next month, sorted by expiry', () {
    final c = ProviderContainer();
    addTearDown(c.dispose);
    final items = c.read(cabinetProvider);
    expect(items.first.name, 'Azithromycin 500 mg');
    expect(items.first.expired, isTrue);
    expect(items[1].name, 'Shelcal 500');
    expect(items[1].soon, isTrue);
    expect(expiryText(items[1]), 'Expires next month');
  });

  test('adding and removing keep the list in order and saved', () async {
    final c = ProviderContainer();
    addTearDown(c.dispose);
    final n = c.read(cabinetProvider.notifier);
    await n.add('Crocin 650', 'You', DateTime(2027, 1, 31));
    expect(c.read(cabinetProvider)[2].name, 'Crocin 650');
    await n.remove(c.read(cabinetProvider).first);
    expect(c.read(cabinetProvider).any((i) => i.expired), isFalse);
  });
}
