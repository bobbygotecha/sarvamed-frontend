import 'package:flutter/foundation.dart' show TargetPlatform, defaultTargetPlatform, kIsWeb;
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/api/api_client.dart';
import '../core/live_config.dart' show appVersion;
import '../core/providers.dart';
import '../features/auth/auth_controller.dart';
import 'partner_providers.dart';

/// Push for the Partner app. [NoPush] is the default: builds without the
/// Firebase files (google-services.json, GoogleService-Info.plist), the web
/// build and tests. `lib/partner/fcm_push.dart` is the Firebase version;
/// `main_partner.dart` swaps it in when Firebase starts (docs/PARTNER_APP.md).
abstract interface class PartnerPush {
  /// The device's push token, or null when push is not set up or not allowed.
  Future<String?> token();

  /// Creates the loud Android channel the server's partner pushes use
  /// ([partnerChannelId]) and asks to show notifications.
  Future<void> createChannels();

  /// Forgets this phone's token (on sign-out), so the old token gets nothing.
  Future<void> deleteToken();

  /// A new token after the old one was rotated.
  Stream<String> get tokenRefreshed;

  /// A push that came while the app was open (its data: orderId, event…).
  Stream<Map<String, dynamic>> get messages;

  /// The order of a notification the person tapped (also the one that
  /// opened the app).
  Stream<String> get opened;
}

class NoPush implements PartnerPush {
  const NoPush();

  @override
  Future<String?> token() async => null;

  @override
  Future<void> createChannels() async {}

  @override
  Future<void> deleteToken() async {}

  @override
  Stream<String> get tokenRefreshed => const Stream<String>.empty();

  @override
  Stream<Map<String, dynamic>> get messages => const Stream<Map<String, dynamic>>.empty();

  @override
  Stream<String> get opened => const Stream<String>.empty();
}

final partnerPushProvider = Provider<PartnerPush>((ref) => const NoPush());

/// The order whose notification was tapped last, for the signed-in home to
/// open (pharmacy: the order; rider: the delivery or offer). Set back to
/// null once it is open.
final pushOpenedOrderProvider = StateProvider<String?>((ref) => null);

/// Pushes that came while the app was open (their data), for screens to
/// refresh on.
final partnerPushMessagesProvider = StreamProvider<Map<String, dynamic>>((ref) => ref.watch(partnerPushProvider).messages);

/// Orders of tapped notifications. [PartnerHome] copies each into
/// [pushOpenedOrderProvider].
final partnerPushOpenedProvider = StreamProvider<String>((ref) => ref.watch(partnerPushProvider).opened);

/// The order a push is about: `orderId` (or `order_id`, `publicId`,
/// `deliveryId`), else the order in its link (`…/orders/<id>`). Every
/// partner push names it this way, the new events too (`delivery_failed`,
/// `proof_submitted`, `partner_declined`…), so a tap opens that order.
String? pushOrderId(Map<String, dynamic> data) {
  final v = data['orderId'] ?? data['order_id'] ?? data['publicId'] ?? data['deliveryId'];
  if (v != null && '$v'.isNotEmpty) return '$v';
  final link = '${data['deeplink'] ?? data['link'] ?? data['url'] ?? ''}';
  final m = RegExp(r'/orders/([^/?#]+)').firstMatch(link);
  return m?.group(1);
}

/// Android notification channel of partner pushes; the server sends to it.
const partnerChannelId = 'partner_orders';

/// The channel's sound: `android/app/src/main/res/raw/partner_order.wav`
/// (copied from assets/sounds by tool/patch_platforms.sh).
const partnerSoundName = 'partner_order';

String? _platform() {
  if (kIsWeb) return null;
  return switch (defaultTargetPlatform) {
    TargetPlatform.iOS => 'ios',
    TargetPlatform.android => 'android',
    _ => null,
  };
}

/// Registers this phone for the signed-in store or rider (`POST /devices`)
/// and again whenever the token changes. Best effort: a failure never blocks
/// the screens. Nothing to do on the web or without a push token.
Future<void> registerPartnerDevice(WidgetRef ref) async {
  if (ref.read(sampleModeProvider)) return;
  final platform = _platform();
  if (platform == null) return;
  try {
    final push = ref.read(partnerPushProvider);
    await push.createChannels();
    final token = await push.token();
    if (token == null || token.isEmpty) return;
    await _sendDevice(ref.read(partnerApiProvider), ref.read(deviceIdProvider), platform, token);
  } catch (_) {}
}

Future<void> _sendDevice(ApiClient api, String deviceId, String platform, String token) => api.send('POST', '/devices', body: {
      'deviceId': deviceId,
      'platform': platform,
      'pushToken': token,
      'appVersion': appVersion,
    });

/// Keeps the server's copy of the token current while signed in.
final partnerTokenRefreshProvider = StreamProvider<void>((ref) async* {
  if (ref.watch(sampleModeProvider)) return;
  final platform = _platform();
  if (platform == null) return;
  final api = ref.watch(partnerApiProvider);
  final deviceId = ref.watch(deviceIdProvider);
  await for (final t in ref.watch(partnerPushProvider).tokenRefreshed) {
    if (!ref.read(authStateProvider).signedIn) continue;
    try {
      await _sendDevice(api, deviceId, platform, t);
    } catch (_) {}
    yield null;
  }
});

/// Stops push to this phone (`DELETE /devices/{deviceId}`) and forgets the
/// token, then signs out. Use this for every Partner sign-out button.
Future<void> partnerSignOut(WidgetRef ref) async {
  if (!ref.read(sampleModeProvider) && _platform() != null) {
    try {
      await ref.read(partnerApiProvider).send('DELETE', '/devices/${ref.read(deviceIdProvider)}').timeout(const Duration(seconds: 5));
    } catch (_) {}
  }
  try {
    await ref.read(partnerPushProvider).deleteToken();
  } catch (_) {}
  await ref.read(authStateProvider).signOut();
}
