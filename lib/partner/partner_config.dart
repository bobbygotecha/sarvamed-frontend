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

/// Which Partner app this build is, from `--dart-define=SARVAMED_APP=`
/// (the same setting that gives each app its own id and name, see
/// tool/patch_platforms.sh and docs/TEST_ON_ONE_PHONE.md):
/// * `pharmacy`: SarvaMed Pharmacy, for medical stores only;
/// * `rider`: SarvaMed Rider, for delivery partners only;
/// * `partner` (or not set): SarvaMed Partner, every role including the
///   SarvaMed team's admin screens.
enum PartnerAppKind {
  partner,
  pharmacy,
  rider;

  static PartnerAppKind parse(String value) => switch (value) {
        'pharmacy' => PartnerAppKind.pharmacy,
        'rider' => PartnerAppKind.rider,
        _ => PartnerAppKind.partner,
      };

  static final fromBuild = parse(const String.fromEnvironment('SARVAMED_APP', defaultValue: 'partner'));

  /// The `/me` role this app is for, or null for any role.
  String? get role => switch (this) {
        PartnerAppKind.pharmacy => 'medical',
        PartnerAppKind.rider => 'partner',
        PartnerAppKind.partner => null,
      };

  String get title => switch (this) {
        PartnerAppKind.pharmacy => 'SarvaMed Pharmacy',
        PartnerAppKind.rider => 'SarvaMed Rider',
        PartnerAppKind.partner => 'SarvaMed Partner',
      };

  String get intro => switch (this) {
        PartnerAppKind.pharmacy => 'For pharmacies. Sign in with the store’s registered mobile number.',
        PartnerAppKind.rider => 'For delivery partners. Sign in with your registered mobile number.',
        PartnerAppKind.partner => 'For pharmacies and delivery partners. Sign in with your registered mobile number.',
      };
}

final partnerAppKindProvider = Provider<PartnerAppKind>((ref) => PartnerAppKind.fromBuild);

/// Why a number with this `/me` role can't use [app], or null when it can.
/// The Partner app takes every role; the Pharmacy and Rider apps only their own.
String? wrongAppMessage(PartnerAppKind app, String role) {
  final want = app.role;
  if (want == null || role == want) return null;
  switch (role) {
    case 'partner':
      return 'This number is a rider account — use the SarvaMed Rider app';
    case 'medical':
      return 'This number is a pharmacy account — use the SarvaMed Pharmacy app';
    case 'admin':
      return 'This number is a SarvaMed team account — use the SarvaMed Partner app';
  }
  return app == PartnerAppKind.pharmacy
      ? 'This number is not registered as a pharmacy. Customers use the SarvaMed app.'
      : 'This number is not registered as a delivery partner. Customers use the SarvaMed app.';
}

/// Shown on the sign-in screen after the app signed a number out because it
/// belongs to another app ([wrongAppMessage]). Cleared by the next sign-in.
final partnerSignInNoticeProvider = StateProvider<String?>((ref) => null);
