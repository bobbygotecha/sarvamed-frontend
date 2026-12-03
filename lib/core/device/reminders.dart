import 'dart:io' show Platform;

import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:timezone/data/latest.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

import '../reporting.dart';
import '../i18n.dart';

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
    // Reminders are one-off instants, so UTC is exact whatever the phone's zone.
    tzdata.initializeTimeZones();
    tz.setLocalLocation(tz.UTC);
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
    return await _plugin
            .resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>()
            ?.requestNotificationsPermission() ??
        false;
  }

  /// Expiry reminders use ids 200000+ (two per medicine).
  static const _expiryBase = 200000;

  /// Reminds a month before each medicine expires, and on the day, at 10 AM.
  static Future<void> syncExpiry(List<({int id, String name, String who, DateTime expiry})> items) async {
    if (!enabled) return;
    try {
      await init();
      final pending = await _plugin.pendingNotificationRequests();
      for (final p in pending) {
        if (p.id >= _expiryBase && p.id < _expiryBase + 100000) await _plugin.cancel(p.id);
      }
      final now = DateTime.now();
      for (final i in items) {
        final early = DateTime(i.expiry.year, i.expiry.month, i.expiry.day - 30, 10);
        final day = DateTime(i.expiry.year, i.expiry.month, i.expiry.day, 10);
        for (final (n, at, title, body) in [
          (
            0,
            early,
            tr(i.who == 'You' ? 'Your ${i.name} expires next month' : '${i.who}’s ${i.name} expires next month'),
            tr('Use it up first, or reorder in time if it’s a regular medicine.'),
          ),
          (
            1,
            day,
            tr(i.who == 'You' ? 'Your ${i.name} expires today' : '${i.who}’s ${i.name} expires today'),
            tr('Don’t take it after today. A pharmacy can dispose of it safely.'),
          ),
        ]) {
          if (!at.isAfter(now)) continue;
          await _plugin.zonedSchedule(
            _expiryBase + i.id * 2 + n,
            title,
            body,
            tz.TZDateTime.from(at, tz.local),
            const NotificationDetails(
              iOS: DarwinNotificationDetails(threadIdentifier: 'expiry'),
              android: AndroidNotificationDetails('expiry', 'Medicine expiry', channelDescription: 'Before a medicine at home expires'),
            ),
            androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
            uiLocalNotificationDateInterpretation: UILocalNotificationDateInterpretation.absoluteTime,
          );
        }
      }
    } catch (e, s) {
      reportError(e, s, 'expiry reminders');
    }
  }

  /// Replaces today's dose reminders with [doses] (past ones are skipped).
  static Future<void> sync(List<ReminderDose> doses) async {
    if (!enabled) return;
    try {
      await init();
      final pending = await _plugin.pendingNotificationRequests();
      for (final p in pending) {
        if (p.id >= _base && p.id < _expiryBase) await _plugin.cancel(p.id);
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
