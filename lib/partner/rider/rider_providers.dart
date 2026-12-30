import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/i18n.dart';
import '../../core/providers.dart';
import '../partner_providers.dart';
import 'rider_api.dart';
import 'rider_location.dart';
import 'rider_sample.dart';

/// The sample rider backend, one per app run (sample mode only).
final riderSampleApiProvider = Provider<RiderSampleApi>((ref) => RiderSampleApi(clock: ref.watch(clockProvider)));

/// The rider's API: the Partner app's signed-in client ([partnerApiProvider],
/// raw contract shapes), or the rider sample in sample mode (the shell's
/// sample server has no rider deliveries).
final riderApiProvider = Provider<RiderApi>((ref) {
  if (ref.watch(sampleModeProvider)) return RiderApi(ref.watch(riderSampleApiProvider));
  return RiderApi(ref.watch(partnerApiProvider));
});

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
