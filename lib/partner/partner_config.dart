import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Switches of the Partner app that are not for everyone yet. Each is off
/// unless the build turns it on with a dart-define; tests override
/// [partnerConfigProvider].
class PartnerConfig {
  const PartnerConfig({this.pharmacyStaff = false});

  /// Several pharmacists per store (docs/PARTNER_APP.md, "Several
  /// pharmacists per store"). Off: one sign-in per store, and the pharmacist
  /// types their name and registration number at verification, as today.
  /// On: the store settings show who is on duty and let them switch, kept on
  /// this device only (no server calls yet).
  /// `--dart-define=PARTNER_PHARMACY_STAFF=true`.
  final bool pharmacyStaff;

  static const fromBuild = PartnerConfig(pharmacyStaff: bool.fromEnvironment('PARTNER_PHARMACY_STAFF'));
}

final partnerConfigProvider = Provider<PartnerConfig>((ref) => PartnerConfig.fromBuild);
