import 'dart:async';

import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';

import 'push.dart';

/// Firebase Cloud Messaging for the customer app.
///
/// [FcmPush.start] gives [NoPush] when Firebase cannot start: the build has
/// no google-services.json / GoogleService-Info.plist, it is the web build,
/// or it is iOS without `SARVAMED_IOS_PUSH` (see [pushPlatformAllowed]).
/// So every build compiles and runs, with or without the files.
///
/// The server sends notification pushes; the phone shows them while the app
/// is in the background or closed. Tapping one opens its `link`
/// ([CustomerPush.opened]). While the app is open nothing is shown: the
/// screens refresh themselves from the live updates.
class FcmPush implements CustomerPush {
  FcmPush._(this._fcm);

  final FirebaseMessaging _fcm;
  final _opened = StreamController<PushTap>.broadcast();
  PushTap? _pending;

  static Future<CustomerPush> start() async {
    if (!pushPlatformAllowed) return const NoPush();
    try {
      await Firebase.initializeApp();
    } catch (e) {
      debugPrint('Push off: $e');
      return const NoPush();
    }
    final push = FcmPush._(FirebaseMessaging.instance);
    await push._listen();
    return push;
  }

  Future<void> _listen() async {
    FirebaseMessaging.onMessageOpenedApp.listen((m) => _open(PushTap.fromData(Map<String, dynamic>.from(m.data))));
    try {
      final first = await _fcm.getInitialMessage();
      if (first != null) _open(PushTap.fromData(Map<String, dynamic>.from(first.data)));
    } catch (_) {}
  }

  void _open(PushTap? tap) {
    if (tap == null) return;
    // A tap that opened the app waits for the app to listen.
    if (_opened.hasListener) {
      _opened.add(tap);
    } else {
      _pending = tap;
    }
  }

  @override
  bool get enabled => true;

  @override
  Future<bool> requestPermission() async {
    try {
      final s = await _fcm.requestPermission(alert: true, badge: true, sound: true);
      return s.authorizationStatus == AuthorizationStatus.authorized || s.authorizationStatus == AuthorizationStatus.provisional;
    } catch (_) {
      return false;
    }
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

  @override
  Stream<String> get tokenRefreshed => _fcm.onTokenRefresh;

  @override
  Stream<PushTap> get opened {
    final pending = _pending;
    _pending = null;
    if (pending == null) return _opened.stream;
    return Stream<PushTap>.multi((c) {
      c.add(pending);
      final sub = _opened.stream.listen(c.add, onError: c.addError, onDone: c.close);
      c.onCancel = sub.cancel;
    });
  }
}
