import 'dart:js_interop';

import 'package:web/web.dart' as web;

String browserNotificationPermission() {
  try {
    return web.Notification.permission;
  } catch (_) {
    return 'unsupported';
  }
}

Future<bool> requestBrowserNotifications() async {
  try {
    final r = await web.Notification.requestPermission().toDart;
    return r.toDart == 'granted';
  } catch (_) {
    return false;
  }
}

void showBrowserNotification(String title, String body, {void Function()? onClick}) {
  try {
    if (web.Notification.permission != 'granted') return;
    final n = web.Notification(title, web.NotificationOptions(body: body, requireInteraction: true));
    n.onclick = ((web.Event _) {
      web.window.focus();
      n.close();
      onClick?.call();
    }).toJS;
  } catch (_) {}
}
