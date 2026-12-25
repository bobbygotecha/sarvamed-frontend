import 'package:flutter/foundation.dart' show TargetPlatform, defaultTargetPlatform, kIsWeb;
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../features/auth/auth_controller.dart';
import '../live_config.dart' show appVersion;
import '../providers.dart';

/// A tapped notification: the `sarvamed://` link it carries (and its type),
/// for the app to open (`lib/native/data/app_link.dart`).
class PushTap {
  const PushTap({this.link, this.type});
  final String? link;
  final String? type;

  /// From a push's data: `link` (or `deeplink`, `url`), `type`, or just an
  /// `orderId`.
  static PushTap? fromData(Map<String, dynamic> data) {
    String? s(Object? v) => v == null || '$v'.isEmpty ? null : '$v';
    final order = s(data['orderId']) ?? s(data['order_id']);
    final type = s(data['type']) ?? s(data['action']);
    // A lab report that was read: its analysis, or the record when it couldn't be read.
    final record = s(data['recordId']);
    final recordLink = record == null || type != 'record.analysed'
        ? null
        : (data['status'] == null || data['status'] == 'done' ? 'sarvamed://records/$record/analysis' : 'sarvamed://records/$record');
    final link = s(data['link']) ?? s(data['deeplink']) ?? s(data['url']) ?? recordLink ?? (order == null ? null : 'sarvamed://orders/$order');
    if (link == null && type == null) return null;
    return PushTap(link: link, type: type);
  }
}

/// Push notifications for the customer app. [NoPush] is the default: builds
/// without the Firebase files (google-services.json,
/// GoogleService-Info.plist), the web build, tests, and iOS until push is
/// switched on there. `fcm_push.dart` is the Firebase version; `main` swaps
/// it in when Firebase starts. See docs/PUSH.md.
abstract interface class CustomerPush {
  /// True once push can deliver to this phone (Firebase started).
  bool get enabled;

  /// Asks to show notifications (Android 13+, iOS). True when allowed.
  Future<bool> requestPermission();

  /// The device's push token, or null when push is off or not allowed.
  Future<String?> token();

  /// Forgets this phone's token (on sign-out), so the old token gets nothing.
  Future<void> deleteToken();

  /// A new token after the old one was rotated.
  Stream<String> get tokenRefreshed;

  /// Notifications the person tapped (also the one that opened the app).
  Stream<PushTap> get opened;
}

class NoPush implements CustomerPush {
  const NoPush();

  @override
  bool get enabled => false;

  @override
  Future<bool> requestPermission() async => false;

  @override
  Future<String?> token() async => null;

  @override
  Future<void> deleteToken() async {}

  @override
  Stream<String> get tokenRefreshed => const Stream<String>.empty();

  @override
  Stream<PushTap> get opened => const Stream<PushTap>.empty();
}

final customerPushProvider = Provider<CustomerPush>((ref) => const NoPush());

/// iOS push stays off until the Apple developer account and its push key
/// exist: build with `--dart-define=SARVAMED_IOS_PUSH=true` to try it.
const iosPushOn = bool.fromEnvironment('SARVAMED_IOS_PUSH');

/// Whether this platform may start push at all.
bool get pushPlatformAllowed {
  if (kIsWeb) return false;
  return switch (defaultTargetPlatform) {
    TargetPlatform.android => true,
    TargetPlatform.iOS => iosPushOn,
    _ => false,
  };
}

String? _platform() {
  if (kIsWeb) return null;
  return switch (defaultTargetPlatform) {
    TargetPlatform.iOS => 'ios',
    TargetPlatform.android => 'android',
    _ => null,
  };
}

/// Reads a provider from a widget's or a provider's ref (`ref.read`).
typedef Read = T Function<T>(ProviderListenable<T> provider);

/// Registers this phone's push token for the signed-in person
/// (`POST /devices`). Best effort: a failure never blocks anything, and
/// nothing is sent while push is off or with sample data.
Future<void> registerPushDevice(Read read, {bool ask = false}) async {
  if (read(sampleModeProvider)) return;
  final push = read(customerPushProvider);
  final platform = _platform();
  if (!push.enabled || platform == null) return;
  try {
    if (ask) await push.requestPermission();
    final token = await push.token();
    if (token == null || token.isEmpty) return;
    read(pushTokenProvider.notifier).state = token;
    await _send(read, platform, token);
  } catch (_) {}
}

Future<void> _send(Read read, String platform, String token) => read(apiClientProvider).send('POST', '/devices', body: {
      'deviceId': read(deviceIdProvider),
      'platform': platform,
      'pushToken': token,
      'appVersion': appVersion,
    });

/// Stops push to this phone before signing out (`DELETE /devices/{id}`,
/// while the session still works) and forgets the token.
Future<void> unregisterPushDevice(Read read) async {
  if (read(sampleModeProvider)) return;
  final push = read(customerPushProvider);
  if (!push.enabled) return;
  try {
    await read(apiClientProvider).send('DELETE', '/devices/${read(deviceIdProvider)}').timeout(const Duration(seconds: 5));
  } catch (_) {}
  try {
    await push.deleteToken();
  } catch (_) {}
  read(pushTokenProvider.notifier).state = null;
}

/// Keeps the server's copy of the token current while signed in.
final pushTokenRefreshProvider = StreamProvider<void>((ref) async* {
  if (ref.watch(sampleModeProvider)) return;
  final platform = _platform();
  final push = ref.watch(customerPushProvider);
  if (platform == null || !push.enabled) return;
  await for (final t in push.tokenRefreshed) {
    if (!ref.read(authStateProvider).signedIn) continue;
    ref.read(pushTokenProvider.notifier).state = t;
    try {
      await _send(ref.read, platform, t);
    } catch (_) {}
    yield null;
  }
});

/// Tapped notifications, for the app to open.
final pushOpenedProvider = StreamProvider<PushTap>((ref) => ref.watch(customerPushProvider).opened);
