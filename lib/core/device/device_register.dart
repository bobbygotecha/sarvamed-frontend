import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../features/auth/auth_controller.dart';
import '../live_config.dart' show appVersion;
import '../providers.dart';
import 'push.dart';

/// Tells the server about this phone (`POST /devices`) so it can send
/// reminders and order updates. Sends the push token once the app has one.
/// Best effort: a failure here must never block the person.
Future<void> registerDevice(WidgetRef ref) async {
  if (ref.read(sampleModeProvider)) return;
  try {
    final api = ref.read(apiClientProvider);
    final push = ref.read(customerPushProvider);
    if (push.enabled) {
      await push.requestPermission();
      final t = await push.token();
      if (t != null && t.isNotEmpty) ref.read(pushTokenProvider.notifier).state = t;
    }
    final token = ref.read(pushTokenProvider);
    await api.send('POST', '/devices', body: {
      'deviceId': ref.read(deviceIdProvider),
      'platform': Platform.isIOS ? 'ios' : 'android',
      'appVersion': appVersion,
      if (token != null && token.isNotEmpty) 'pushToken': token,
    });
  } catch (_) {}
}
