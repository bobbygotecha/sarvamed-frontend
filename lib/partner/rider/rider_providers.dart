import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/i18n.dart';
import '../../core/providers.dart';
import 'rider_api.dart';
import 'rider_location.dart';
import 'rider_sample.dart';

/// The sample rider backend, one per app run (sample mode only).
final riderSampleApiProvider = Provider<RiderSampleApi>((ref) => RiderSampleApi(clock: ref.watch(clockProvider)));

/// The rider's API: the sample one in sample mode, else the real server.
final riderApiProvider = Provider<RiderApi>((ref) {
  if (ref.watch(sampleModeProvider)) return RiderApi(ref.watch(riderSampleApiProvider));
  return RiderApi(ref.watch(apiClientProvider));
});

/// Where the phone is. Tests swap in a fake.
final riderLocationSourceProvider = Provider<RiderLocationSource>(
  (ref) => GeolocatorRiderLocation(notificationTitle: tr('SarvaMed delivery'), notificationText: tr('Sharing your location for the delivery')),
);

/// How often the position is sent while on a delivery.
final riderLocationIntervalProvider = Provider<Duration>((ref) => const Duration(seconds: 20));

/// My unfinished deliveries.
final riderJobsProvider = FutureProvider.autoDispose<List<RiderJob>>((ref) => ref.watch(riderApiProvider).activeJobs());

/// Today's totals.
final riderTodayProvider = FutureProvider.autoDispose<RiderToday>((ref) => ref.watch(riderApiProvider).today());
