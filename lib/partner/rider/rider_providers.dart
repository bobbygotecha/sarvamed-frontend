import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';

import '../../core/device/media.dart';

import '../../core/i18n.dart';
import '../../core/providers.dart';
import '../partner_providers.dart';
import 'rider_api.dart';
import 'rider_links.dart';
import 'rider_location.dart';
import 'rider_outbox.dart';
import 'rider_sample.dart';

/// The sample rider backend, one per app run (sample mode only).
final riderSampleApiProvider = Provider<RiderSampleApi>((ref) => RiderSampleApi(clock: ref.watch(clockProvider)));

/// The rider's API: the Partner app's signed-in client ([partnerApiProvider],
/// raw contract shapes), or the rider sample in sample mode (the shell's
/// sample server has no rider deliveries).
final riderApiProvider = Provider<RiderApi>((ref) {
  final connection = ref.watch(riderConnectionProvider);
  if (ref.watch(sampleModeProvider)) return RiderApi(ref.watch(riderSampleApiProvider), connection: connection);
  return RiderApi(ref.watch(partnerApiProvider), connection: connection);
});

/// Whether the rider's calls reach the server (the offline banner).
final riderConnectionProvider = Provider<RiderConnection>((ref) {
  final c = RiderConnection();
  ref.onDispose(c.dispose);
  return c;
});

/// Pickups, handovers, failed deliveries and proofs waiting for the
/// internet, sent again with the same Idempotency-Key once it is back.
final riderOutboxProvider = Provider<RiderOutbox>((ref) {
  final api = ref.watch(riderApiProvider);
  final box = RiderOutbox(api, retryEvery: ref.watch(riderOutboxRetryProvider), connection: api.connection);
  ref.onDispose(box.dispose);
  return box;
});

/// How often the outbox tries again while something waits. Tests shorten it.
final riderOutboxRetryProvider = Provider<Duration>((ref) => const Duration(seconds: 15));

/// Opens Maps and the phone's dialler. Tests swap in a recorder.
final riderLinksProvider = Provider<RiderLinks>((ref) => const RiderLinks());

/// Takes one photo at the door. Tests swap in a fake camera.
final riderCameraProvider = Provider<Future<PickedPage?> Function()>((ref) => () async {
      final x = await ImagePicker().pickImage(source: ImageSource.camera, maxWidth: 1600, maxHeight: 1600, imageQuality: 80);
      if (x == null) return null;
      return PickedPage(path: x.path, mime: 'image/jpeg', size: await x.length());
    });

/// Calls through SarvaMed aren't set up on the server (it said
/// calling_not_configured): "Call customer" hides, "Call store" dials the
/// store's own number.
final riderCallingOffProvider = StateProvider<bool>((ref) => false);

/// One week of pay, by its Monday. Null from a server without earnings.
final riderWeekProvider = FutureProvider.autoDispose.family<RiderWeek?, DateTime>((ref, start) => ref.watch(riderApiProvider).earnings(start));

/// Where the phone is. Tests swap in a fake.
final riderLocationSourceProvider = Provider<RiderLocationSource>(
  (ref) => GeolocatorRiderLocation(notificationTitle: tr('SarvaMed delivery'), notificationText: tr('Sharing your location for the delivery')),
);

/// How often the position is sent ([riderSharesLocation]). Tests shorten it.
final riderLocationIntervalProvider = Provider<Duration>((ref) => kRiderLocationInterval);

/// My unfinished deliveries.
final riderJobsProvider = FutureProvider.autoDispose<List<RiderJob>>((ref) => ref.watch(riderApiProvider).activeJobs());

/// Today's totals.
final riderTodayProvider = FutureProvider.autoDispose<RiderTotals>((ref) => ref.watch(riderApiProvider).today());

/// The newest past deliveries (the first page of the history), for the Today tab.
final riderRecentProvider = FutureProvider.autoDispose<List<RiderPast>>((ref) => ref.watch(riderApiProvider).history(page: 1, pageSize: 20));

/// What the rider's screens share with `riderSignOut`: the location tracker
/// of the open home, whether the rider is Available, and that a sign-out is
/// under way (no sharing starts again then). One per app run; the home
/// resets it when it opens.
class RiderDuty {
  RiderLocationTracker? tracker;
  bool online = false;
  bool signingOut = false;

  /// Accepted deliveries not yet delivered (for the sign-out warning).
  int carrying = 0;
}

final riderDutyProvider = Provider<RiderDuty>((ref) => RiderDuty());

/// How often deliveries are looked at again when no live event came.
final riderPollIntervalProvider = Provider<Duration>((ref) => const Duration(seconds: 45));
