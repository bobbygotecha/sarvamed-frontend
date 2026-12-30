import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/api/api_client.dart';
import '../core/api/http_api.dart';
import '../core/providers.dart';
import '../features/auth/auth_controller.dart';
import 'live_events.dart';
import 'partner_config.dart';
import 'pharmacy/fake_pharmacy_api.dart';

/// Shared plumbing of the SarvaMed Partner app (pharmacy, rider and admin
/// screens).
///
/// Rider screens use these too:
/// * [partnerApiProvider] for every API call (signed in, raw contract shapes);
/// * [partnerMeProvider] for the signed-in role and profile;
/// * [partnerEventsProvider] for live order updates (`/events`);
/// * `partnerSignOut(ref)` (lib/partner/push.dart) to sign out: the one
///   sign-out of the app, which also stops push to this phone. Never call
///   `authStateProvider.signOut()` directly.

/// The role the sample server signs people in as (sample data only):
/// `medical`, `partner` or `admin`. The sign-in screen lets the tester pick;
/// a build can start on one with `--dart-define=SARVAMED_SAMPLE_ROLE=admin`.
/// Otherwise the Pharmacy and Rider apps start on their own role, the
/// Partner app on the store.
final sampleRoleProvider = StateProvider<String>((ref) {
  const fromBuild = String.fromEnvironment('SARVAMED_SAMPLE_ROLE');
  if (fromBuild.isNotEmpty) return fromBuild;
  return ref.watch(partnerAppKindProvider).role ?? 'medical';
});

/// The in-memory server behind sample mode, kept for the whole run.
final fakePartnerApiProvider = Provider<FakePartnerApi>((ref) => FakePartnerApi(role: ref.watch(sampleRoleProvider)));

/// The API for partner screens: the real server with the signed-in session,
/// or the sample server. Unlike the customer app it talks the contract as it
/// is, without the customer app's field translations.
final partnerApiProvider = Provider<ApiClient>((ref) {
  if (ref.watch(sampleModeProvider)) return ref.watch(fakePartnerApiProvider);
  final config = ref.watch(appConfigProvider);
  return HttpApi(
    baseUrl: config.apiBaseUrl,
    auth: ref.watch(authStateProvider),
    deviceId: ref.watch(deviceIdProvider),
    compat: false,
  );
});

/// Who is signed in: `role` (medical, partner, customer…) and `profile`,
/// from `GET /me`. Keyed by the signed-in number so a new sign-in reloads it.
final partnerMeProvider = FutureProvider.family<PartnerMe, String>((ref, mobile) async {
  final me = await ref.watch(partnerApiProvider).getMap('/me');
  return PartnerMe.from(me);
});

class PartnerMe {
  const PartnerMe({required this.role, required this.id, required this.name, this.profile = const {}});

  factory PartnerMe.from(Map<String, dynamic> m) {
    final p = m['profile'] is Map ? Map<String, dynamic>.from(m['profile'] as Map) : <String, dynamic>{};
    final id = p['id'] ?? m['id'];
    return PartnerMe(
      role: '${m['role'] ?? ''}',
      id: id is int ? id : int.tryParse('$id') ?? 0,
      name: '${p['name'] ?? ''}',
      profile: p,
    );
  }

  final String role;
  final int id;
  final String name;
  final Map<String, dynamic> profile;

  bool get isPharmacy => role == 'medical';
  bool get isRider => role == 'partner';

  /// The SarvaMed team: the admin screens.
  bool get isAdmin => role == 'admin';
}

/// Live order updates while the app is open. Empty in sample mode, on the
/// web (the browser's http client only hands over a response once it ends,
/// so the pharmacy screens poll there instead) and when the server has no
/// `/events` for this role; screens also refresh on a timer.
final partnerEventsProvider = StreamProvider<PartnerEvent>((ref) {
  if (ref.watch(sampleModeProvider) || kIsWeb) return const Stream<PartnerEvent>.empty();
  final config = ref.watch(appConfigProvider);
  final api = ref.watch(partnerApiProvider);
  final events = LiveEvents(baseUrl: config.apiBaseUrl, auth: ref.watch(authStateProvider), api: api);
  ref.onDispose(events.close);
  return events.stream;
});
