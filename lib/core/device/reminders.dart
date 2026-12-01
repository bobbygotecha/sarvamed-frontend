import 'dart:io' show Platform;

import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_timezone/flutter_timezone.dart';
import 'package:timezone/data/latest.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

import '../reporting.dart';

/// A dose to remind about.
class ReminderDose {
  const ReminderDose({required this.id, required this.at, required this.title, required this.body});
  final int id;
  final DateTime at;
  final String title;
  final String body;
}

/// Dose reminders as local notifications, so they fire on time even with
/// no connection. Server push (orders, refills) is separate.
abstract final class Reminders {
  /// Only `main` turns this on; tests and previews never touch the plugin.
  static bool enabled = false;

  static final _plugin = FlutterLocalNotificationsPlugin();
  static bool _ready = false;

  /// Dose reminders use ids 100000+ so they can be replaced as a set.
  static const _base = 100000;

  static Future<void> init() async {
    if (!enabled || _ready) return;
    try {
      tzdata.initializeTimeZones();
      final name = await FlutterTimezone.getLocalTimezone();
      tz.setLocalLocation(tz.getLocation(name));
    } catch (e, s) {
      reportError(e, s, 'timezone');
      tz.setLocalLocation(tz.getLocation('Asia/Kolkata'));
    }
    await _plugin.initialize(const InitializationSettings(
      android: AndroidInitializationSettings('@mipmap/ic_launcher'),
      iOS: DarwinInitializationSettings(
        requestAlertPermission: false,
        requestBadgePermission: false,
        requestSoundPermission: false,
      ),
    ));
    _ready = true;
  }

  /// Asks to show notifications. Returns whether they are allowed.
  static Future<bool> requestPermission() async {
    if (!enabled) return false;
    await init();
    if (Platform.isIOS) {
      return await _plugin
              .resolvePlatformSpecificImplementation<IOSFlutterLocalNotificationsPlugin>()
              ?.requestPermissions(alert: true, badge: true, sound: true) ??
          false;
    }
    return await _plugin.resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>()?.requestNotificationsPermission() ??
        false;
  }

  /// Replaces today's dose reminders with [doses] (past ones are skipped).
  static Future<void> sync(List<ReminderDose> doses) async {
    if (!enabled) return;
    try {
      await init();
      final pending = await _plugin.pendingNotificationRequests();
      for (final p in pending) {
        if (p.id >= _base) await _plugin.cancel(p.id);
      }
      final now = DateTime.now();
      for (final d in doses) {
        if (!d.at.isAfter(now)) continue;
        await _plugin.zonedSchedule(
          _base + d.id,
          d.title,
          d.body,
          tz.TZDateTime.from(d.at, tz.local),
          const NotificationDetails(
            iOS: DarwinNotificationDetails(interruptionLevel: InterruptionLevel.timeSensitive, threadIdentifier: 'doses'),
            android: AndroidNotificationDetails('doses', 'Dose reminders',
                channelDescription: 'A nudge at each dose time', importance: Importance.high, priority: Priority.high),
          ),
          androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
          uiLocalNotificationDateInterpretation: UILocalNotificationDateInterpretation.absoluteTime,
        );
      }
    } catch (e, s) {
      reportError(e, s, 'reminders');
    }
  }
}
