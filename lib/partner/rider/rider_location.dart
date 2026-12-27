import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:geolocator/geolocator.dart';

/// A position fix.
class RiderFix {
  const RiderFix(this.lat, this.lng);
  final double lat;
  final double lng;
}

/// Whether the app may read the phone's position.
enum RiderLocationAccess {
  granted,

  /// The rider said no (or "never ask again"): only Settings can change it.
  denied,

  /// Location is switched off for the whole phone.
  serviceOff,
}

/// Where the phone is. Behind an interface so tests use a fake.
abstract class RiderLocationSource {
  /// Asks for location if needed.
  Future<RiderLocationAccess> ensurePermission();

  /// Whether location may still be read, without asking (it can be taken
  /// away in Settings or switched off while the app runs).
  Future<RiderLocationAccess> check();

  /// Opens the phone's settings where location can be allowed.
  Future<void> openSettings(RiderLocationAccess why);

  /// Positions while listened to. Keeps the phone reporting with the app in
  /// the background where the build allows it (see [kRiderBackgroundLocation]).
  Stream<RiderFix> watch();
}

/// Built with `--dart-define=RIDER_BACKGROUND_LOCATION=true` (and the
/// platform settings from `SARVAMED_APP=partner bash tool/patch_platforms.sh`)
/// the position keeps coming with the screen off: an Android foreground
/// service with a notification, and iOS background location updates. Without
/// it the position is sent while the app is open, which needs no extra
/// permission in the customer app's build.
const kRiderBackgroundLocation = bool.fromEnvironment('RIDER_BACKGROUND_LOCATION');

/// The phone's GPS through geolocator.
class GeolocatorRiderLocation implements RiderLocationSource {
  const GeolocatorRiderLocation({this.notificationTitle = 'SarvaMed delivery', this.notificationText = 'Sharing your location for the delivery'});

  /// The Android notification shown while location is shared in the background.
  final String notificationTitle;
  final String notificationText;

  @override
  Future<RiderLocationAccess> ensurePermission() async {
    try {
      if (!await Geolocator.isLocationServiceEnabled()) return RiderLocationAccess.serviceOff;
      var p = await Geolocator.checkPermission();
      if (p == LocationPermission.denied) p = await Geolocator.requestPermission();
      final ok = p == LocationPermission.whileInUse || p == LocationPermission.always;
      return ok ? RiderLocationAccess.granted : RiderLocationAccess.denied;
    } catch (_) {
      return RiderLocationAccess.denied;
    }
  }

  @override
  Future<RiderLocationAccess> check() async {
    try {
      if (!await Geolocator.isLocationServiceEnabled()) return RiderLocationAccess.serviceOff;
      final p = await Geolocator.checkPermission();
      final ok = p == LocationPermission.whileInUse || p == LocationPermission.always;
      return ok ? RiderLocationAccess.granted : RiderLocationAccess.denied;
    } catch (_) {
      return RiderLocationAccess.denied;
    }
  }

  @override
  Future<void> openSettings(RiderLocationAccess why) async {
    try {
      if (why == RiderLocationAccess.serviceOff) {
        await Geolocator.openLocationSettings();
      } else {
        await Geolocator.openAppSettings();
      }
    } catch (_) {}
  }

  @override
  Stream<RiderFix> watch() {
    final LocationSettings settings;
    if (defaultTargetPlatform == TargetPlatform.android) {
      settings = AndroidSettings(
        accuracy: LocationAccuracy.high,
        distanceFilter: 15,
        intervalDuration: const Duration(seconds: 10),
        foregroundNotificationConfig: kRiderBackgroundLocation
            ? ForegroundNotificationConfig(notificationTitle: notificationTitle, notificationText: notificationText, enableWakeLock: true)
            : null,
      );
    } else if (defaultTargetPlatform == TargetPlatform.iOS) {
      settings = AppleSettings(
        accuracy: LocationAccuracy.high,
        distanceFilter: 15,
        activityType: ActivityType.automotiveNavigation,
        pauseLocationUpdatesAutomatically: false,
        allowBackgroundLocationUpdates: kRiderBackgroundLocation,
        showBackgroundLocationIndicator: kRiderBackgroundLocation,
      );
    } else {
      settings = const LocationSettings(accuracy: LocationAccuracy.high, distanceFilter: 15);
    }
    return Geolocator.getPositionStream(locationSettings: settings).map((p) => RiderFix(p.latitude, p.longitude));
  }
}

/// How often the position is sent while [riderSharesLocation] holds.
const kRiderLocationInterval = Duration(seconds: 20);

/// THE rule for sharing the rider's position (owner's decision, keep it in
/// this one place): while they are Available, so nearby deliveries can be
/// offered, or carrying an accepted delivery, so the customer can follow the
/// bike, even off duty. Never otherwise, and never once signed out.
bool riderSharesLocation({required bool available, required bool carrying}) => available || carrying;

/// Sends the rider's position to the server every [interval] while
/// [riderSharesLocation] holds. Stops when it no longer holds, when location
/// is taken away (checked before every send), and for good on [stopForSignOut].
class RiderLocationTracker {
  RiderLocationTracker({required this.source, required this.send, this.interval = kRiderLocationInterval});

  final RiderLocationSource source;
  final Future<void> Function(double lat, double lng) send;
  final Duration interval;

  /// The newest fix (for distances on screen).
  final ValueNotifier<RiderFix?> last = ValueNotifier(null);

  /// Whether location may be read (granted until asked).
  final ValueNotifier<RiderLocationAccess> access = ValueNotifier(RiderLocationAccess.granted);

  StreamSubscription<RiderFix>? _sub;
  Timer? _timer;
  bool _wanted = false;
  bool _halted = false;
  bool _disposed = false;

  bool get running => _sub != null;

  /// Starts or stops sharing for the rider's current state.
  Future<void> update({required bool available, required bool onDelivery}) async {
    final want = !_halted && riderSharesLocation(available: available, carrying: onDelivery);
    if (want == _wanted) return;
    _wanted = want;
    if (!want) {
      _stop();
      return;
    }
    await _start();
  }

  /// Back in the app (from Settings): starts if location is allowed now, or
  /// stops if it was taken away meanwhile.
  Future<void> retry() async {
    if (!_wanted || _disposed) return;
    if (running) {
      await _checkStillAllowed();
      return;
    }
    await _start();
  }

  /// Signing out: stops sharing and never starts again on this screen.
  void stopForSignOut() {
    _halted = true;
    _wanted = false;
    _stop();
  }

  /// Whether sharing is wanted right now.
  bool get wanted => _wanted;

  Future<void> _start() async {
    final got = await source.ensurePermission();
    if (_disposed || !_wanted || running) return;
    access.value = got;
    if (got != RiderLocationAccess.granted) return;
    _sub = source.watch().listen((fix) {
      final first = last.value == null;
      last.value = fix;
      if (first) _push();
    }, onError: (_) => _checkStillAllowed());
    _timer = Timer.periodic(interval, (_) => _push());
  }

  /// Stops when location was taken away; [retry] starts again once it is back.
  Future<bool> _checkStillAllowed() async {
    final now = await source.check();
    if (_disposed) return false;
    if (now == RiderLocationAccess.granted) return true;
    access.value = now;
    _stop();
    last.value = null;
    return false;
  }

  Future<void> _push() async {
    if (last.value == null || !_wanted || !running) return;
    if (!await _checkStillAllowed()) return;
    final fix = last.value;
    if (fix == null || !_wanted || !running) return;
    try {
      await send(fix.lat, fix.lng);
    } catch (_) {
      // a lost update is fine; the next one follows shortly
    }
  }

  void _stop() {
    _timer?.cancel();
    _timer = null;
    final sub = _sub;
    _sub = null;
    if (sub != null) unawaited(sub.cancel());
  }

  void dispose() {
    _disposed = true;
    _wanted = false;
    _stop();
    last.dispose();
    access.dispose();
  }
}
