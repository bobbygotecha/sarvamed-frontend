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
final riderTodayProvider = FutureProvider.autoDispose<RiderToday>((ref) => ref.watch(riderApiProvider).today());

/// How often deliveries are looked at again when no live event came.
final riderPollIntervalProvider = Provider<Duration>((ref) => const Duration(seconds: 45));
