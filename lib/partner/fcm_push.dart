import 'dart:async';
import 'dart:typed_data';

import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/painting.dart' show Color;
import 'package:flutter_local_notifications/flutter_local_notifications.dart';

import 'push.dart';

/// Firebase Cloud Messaging for the Partner app (Android; iOS once the
/// Partner app has its own target).
///
/// [FcmPush.start] returns [NoPush] when Firebase cannot start: the build has
/// no google-services.json / GoogleService-Info.plist, or it is the web
/// build. So every build compiles and runs, with or without the files.
///
/// While the app is open a push only refreshes the screens (they play the
/// order sound themselves); in the background Android shows the server's
/// notification on [partnerChannelId] with its loud sound. Tapping one opens
/// the order ([PartnerPush.opened]).
class FcmPush implements PartnerPush {
  FcmPush._(this._fcm);

  final FirebaseMessaging _fcm;
  final _local = FlutterLocalNotificationsPlugin();
  final _messages = StreamController<Map<String, dynamic>>.broadcast();
  final _opened = StreamController<String>.broadcast();
  String? _pendingOpen;
  bool _channelsMade = false;

  /// Starts Firebase, or gives [NoPush] when it can't.
  static Future<PartnerPush> start() async {
    if (kIsWeb) return const NoPush();
    try {
      await Firebase.initializeApp();
    } catch (e) {
      debugPrint('Partner push off: $e');
      return const NoPush();
    }
    final push = FcmPush._(FirebaseMessaging.instance);
    await push._listen();
    return push;
  }

  Future<void> _listen() async {
    FirebaseMessaging.onBackgroundMessage(partnerBackgroundMessage);
    try {
      await _local.initialize(
        const InitializationSettings(
          android: AndroidInitializationSettings('@mipmap/ic_launcher'),
          iOS: DarwinInitializationSettings(requestAlertPermission: false, requestBadgePermission: false, requestSoundPermission: false),
        ),
        onDidReceiveNotificationResponse: (r) => _open(r.payload),
      );
      final launch = await _local.getNotificationAppLaunchDetails();
      if (launch?.didNotificationLaunchApp == true) _open(launch?.notificationResponse?.payload);
    } catch (_) {}
    // Foreground pushes only reach the screens (partnerPushMessagesProvider):
    // never post a local notification here, the pharmacy queue and the rider
    // home ring themselves, and a notification would show twice.
    FirebaseMessaging.onMessage.listen((m) => _messages.add(Map<String, dynamic>.from(m.data)));
    FirebaseMessaging.onMessageOpenedApp.listen((m) => _open(_orderOf(m.data)));
    try {
      final first = await _fcm.getInitialMessage();
      if (first != null) _open(_orderOf(first.data));
    } catch (_) {}
  }

  static String? _orderOf(Map<String, dynamic> data) {
    final v = data['orderId'] ?? data['order_id'] ?? data['deliveryId'];
    if (v != null && '$v'.isNotEmpty) return '$v';
    // Admin alerts (ops.order_waiting, ops.no_rider) link sarvamed://admin/orders/<id>.
    final link = '${data['deeplink'] ?? data['link'] ?? data['url'] ?? ''}';
    final m = RegExp(r'/orders/([^/?#]+)').firstMatch(link);
    return m?.group(1);
  }

  void _open(String? orderId) {
    if (orderId == null || orderId.isEmpty) return;
    // A tap before anyone listens (the app was closed) waits for the home.
    if (_opened.hasListener) {
      _opened.add(orderId);
    } else {
      _pendingOpen = orderId;
    }
  }

  @override
  Stream<String> get opened {
    final pending = _pendingOpen;
    _pendingOpen = null;
    if (pending == null) return _opened.stream;
    return Stream<String>.multi((c) {
      c.add(pending);
      final sub = _opened.stream.listen(c.add, onError: c.addError, onDone: c.close);
      c.onCancel = sub.cancel;
    });
  }

  @override
  Stream<Map<String, dynamic>> get messages => _messages.stream;

  @override
  Stream<String> get tokenRefreshed => _fcm.onTokenRefresh;

  @override
  Future<void> createChannels() async {
    if (_channelsMade) return;
    _channelsMade = true;
    try {
      await _fcm.requestPermission(alert: true, badge: true, sound: true);
      final android = _local.resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>();
      await android?.createNotificationChannel(partnerOrdersChannel);
    } catch (_) {}
  }

  @override
  Future<String?> token() async {
    try {
      return await _fcm.getToken();
    } catch (_) {
      return null;
    }
  }

  @override
  Future<void> deleteToken() async {
    try {
      await _fcm.deleteToken();
    } catch (_) {}
  }
}

/// New orders and offers: high importance, the loud order sound, vibration.
/// Android fixes a channel's sound when it is first made, so a new sound
/// needs a new channel id.
final partnerOrdersChannel = AndroidNotificationChannel(
  partnerChannelId,
  'New orders',
  description: 'New prescriptions, rider offers and order changes',
  importance: Importance.max,
  playSound: true,
  sound: const RawResourceAndroidNotificationSound(partnerSoundName),
  enableVibration: true,
  vibrationPattern: Int64List.fromList(const [0, 600, 300, 600, 300, 600]),
  enableLights: true,
  ledColor: const Color(0xFF1F5BD8),
);

/// Pushes that arrive while the app is in the background or closed. A push
/// with a `notification` part is shown by Android itself; a data-only push
/// with `title` and `body` is shown here on the same channel.
@pragma('vm:entry-point')
Future<void> partnerBackgroundMessage(RemoteMessage m) async {
  if (m.notification != null) return;
  final title = m.data['title'];
  final body = m.data['body'];
  if (title == null && body == null) return;
  try {
    await Firebase.initializeApp();
    final local = FlutterLocalNotificationsPlugin();
    await local.initialize(const InitializationSettings(android: AndroidInitializationSettings('@mipmap/ic_launcher')));
    await local.resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>()?.createNotificationChannel(partnerOrdersChannel);
    await local.show(
      m.hashCode & 0x7fffffff,
      title == null ? null : '$title',
      body == null ? null : '$body',
      NotificationDetails(
        android: AndroidNotificationDetails(
          partnerOrdersChannel.id,
          partnerOrdersChannel.name,
          channelDescription: partnerOrdersChannel.description,
          importance: Importance.max,
          priority: Priority.max,
          sound: const RawResourceAndroidNotificationSound(partnerSoundName),
        ),
      ),
      payload: '${m.data['orderId'] ?? ''}',
    );
  } catch (_) {}
}
