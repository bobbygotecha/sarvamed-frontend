import 'dart:io' show Platform;

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/live_config.dart' show appVersion;
import '../core/providers.dart';
import 'partner_providers.dart';

/// Push for the Partner app. Firebase is not in the app yet, so the default
/// does nothing; the FCM version (with google-services.json, see
/// docs/PARTNER_APP.md) implements this and is swapped in from main.
abstract interface class PartnerPush {
  /// The device's push token, or null when push is not set up or not allowed.
  Future<String?> token();

  /// Creates the loud Android channel the server's partner pushes use
  /// (`partner_orders`).
  Future<void> createChannels();
}

class NoPush implements PartnerPush {
  const NoPush();

  @override
  Future<String?> token() async => null;

  @override
  Future<void> createChannels() async {}
}

final partnerPushProvider = Provider<PartnerPush>((ref) => const NoPush());

/// Android notification channel of partner pushes; the server sends it.
const partnerChannelId = 'partner_orders';

/// Registers this phone for the signed-in store or rider (`POST /devices`).
/// Best effort: a failure never blocks the screens.
Future<void> registerPartnerDevice(WidgetRef ref) async {
  if (ref.read(sampleModeProvider)) return;
  try {
    final push = ref.read(partnerPushProvider);
    await push.createChannels();
    final token = await push.token();
    await ref.read(partnerApiProvider).send('POST', '/devices', body: {
      'deviceId': ref.read(deviceIdProvider),
      'platform': Platform.isIOS ? 'ios' : 'android',
      'appVersion': appVersion,
      if (token != null && token.isNotEmpty) 'pushToken': token,
    });
  } catch (_) {}
}
