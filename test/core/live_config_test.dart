import 'package:flutter_test/flutter_test.dart';
import 'package:sarvamed/core/live_config.dart';

void main() {
  group('features', () {
    test('the server decides when it names a feature', () {
      const c = LiveConfig({
        'features': {'labTests': true, 'records': false},
      });
      expect(c.on(Feature.labTests), isTrue);
      expect(c.on(Feature.records), isFalse);
    });

    test('a missing phase-1 feature stays on; anything else stays off', () {
      const c = LiveConfig({'features': <String, Object?>{}});
      expect(c.on(Feature.medicineOrders), isTrue);
      expect(c.on(Feature.cashOnDelivery), isTrue);
      expect(c.on(Feature.wallet), isFalse);
      expect(c.on(Feature.swara), isFalse);
      expect(c.on('somethingNew'), isFalse);
    });

    test('no config at all (first launch offline) is phase 1', () {
      const c = LiveConfig({});
      for (final f in Feature.all) {
        expect(c.on(f), Feature.phaseOne.contains(f), reason: f);
      }
    });

    test('sample data shows everything', () {
      const c = LiveConfig.everything();
      expect(Feature.all.every(c.on), isTrue);
      expect(c.maintenance, isFalse);
      expect(c.mustUpdate('0.0.1'), isFalse);
    });

    test('screens of a feature that is off do not open', () {
      const c = LiveConfig({
        'features': {'labTests': false, 'family': false},
      });
      expect(c.allows('LabHome'), isFalse);
      expect(c.allows('FamilyHub'), isFalse);
      expect(c.allows('Orders'), isTrue);
      expect(c.allows('Search'), isTrue);
      // Health insights stays off until the server turns it on.
      expect(c.allows('Analysis'), isFalse);
      expect(const LiveConfig({'features': {'healthInsights': true}}).allows('Analysis'), isTrue);
    });
  });

  group('versions', () {
    test('compare number by number', () {
      expect(compareVersions('1.2.10', '1.10.0'), -1);
      expect(compareVersions('1.10.0', '1.2.10'), 1);
      expect(compareVersions('1.2', '1.2.0'), 0);
      expect(compareVersions('1.2.0+7', '1.2.0'), 0);
    });

    test('maintenance and forced update', () {
      const c = LiveConfig({
        'maintenance': {'active': true, 'message': 'Back at 6 pm'},
        'minAppVersion': {'ios': '1.1.0', 'android': '1.1.0'},
        'latestAppVersion': {'ios': '1.2.0', 'android': '1.2.0'},
      });
      expect(c.maintenance, isTrue);
      expect(c.maintenanceMessage, 'Back at 6 pm');
      expect(c.mustUpdate('1.0.9'), isTrue);
      expect(c.mustUpdate('1.1.0'), isFalse);
      expect(c.canUpdate('1.1.0'), isTrue);
      expect(c.canUpdate('1.2.0'), isFalse);
    });
  });
}
