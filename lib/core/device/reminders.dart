import 'dart:async';
import 'dart:convert';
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

  /// Buttons pressed on a dose reminder: (dose id, 'taken' or 'snooze').
  /// Events wait here until the app listens, so a press that launched the
  /// app is not lost.
  static final _actions = StreamController<(int, String)>();
  static Stream<(int, String)>? _stream;
  static Stream<(int, String)> get actions => _stream ??= _actions.stream;

  /// Snoozed doses ring again from ids 300000+, outside the ranges [sync]
  /// and [syncExpiry] replace.
  static const _snoozeBase = 300000;

  static void _response(NotificationResponse r) {
    final id = r.actionId;
    if (id != 'taken' && id != 'snooze') return;
    try {
      final p = jsonDecode(r.payload ?? '{}') as Map;
      final dose = p['dose'] as int;
      if (id == 'snooze') snooze(dose, '${p['t'] ?? ''}', '${p['b'] ?? ''}');
      _actions.add((dose, id!));
    } catch (_) {}
  }

  static Future<void> init() async {
    if (!enabled || _ready) return;
    // Reminders are one-off instants, so UTC is exact whatever the phone's zone.
    tzdata.initializeTimeZones();
    tz.setLocalLocation(tz.UTC);
    await _plugin.initialize(InitializationSettings(
      android: const AndroidInitializationSettings('@mipmap/ic_launcher'),
      iOS: DarwinInitializationSettings(
        requestAlertPermission: false,
        requestBadgePermission: false,
        requestSoundPermission: false,
        // "Taken" and "Snooze 10 min" on every dose reminder, from the lock
        // screen and Apple Watch.
        notificationCategories: [
          DarwinNotificationCategory('dose', actions: [
            DarwinNotificationAction.plain('taken', tr('Taken'), options: {DarwinNotificationActionOption.foreground}),
            DarwinNotificationAction.plain('snooze', tr('Snooze 10 min'), options: {DarwinNotificationActionOption.foreground}),
          ]),
        ],
      ),
    ), onDidReceiveNotificationResponse: _response);
    _ready = true;
    try {
      final launch = await _plugin.getNotificationAppLaunchDetails();
      final r = launch?.notificationResponse;
      if (launch?.didNotificationLaunchApp == true && r != null) _response(r);
    } catch (_) {}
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
          _doseDetails,
          payload: jsonEncode({'dose': d.id, 't': d.title, 'b': d.body}),
          androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
          uiLocalNotificationDateInterpretation: UILocalNotificationDateInterpretation.absoluteTime,
        );
      }
    } catch (e, s) {
      reportError(e, s, 'reminders');
    }
  }

  static NotificationDetails get _doseDetails => NotificationDetails(
        iOS: const DarwinNotificationDetails(
            interruptionLevel: InterruptionLevel.timeSensitive, threadIdentifier: 'doses', categoryIdentifier: 'dose'),
        android: AndroidNotificationDetails('doses', 'Dose reminders',
            channelDescription: 'A nudge at each dose time',
            importance: Importance.high,
            priority: Priority.high,
            actions: [
              AndroidNotificationAction('taken', tr('Taken'), showsUserInterface: true),
              AndroidNotificationAction('snooze', tr('Snooze 10 min'), showsUserInterface: true),
            ]),
      );

  /// Rings the same dose again in 10 minutes.
  static Future<void> snooze(int doseId, String title, String body) async {
    if (!enabled) return;
    try {
      await init();
      await _plugin.zonedSchedule(
        _snoozeBase + doseId,
        title,
        body,
        tz.TZDateTime.from(DateTime.now().add(const Duration(minutes: 10)), tz.local),
        _doseDetails,
        payload: jsonEncode({'dose': doseId, 't': title, 'b': body}),
        androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
        uiLocalNotificationDateInterpretation: UILocalNotificationDateInterpretation.absoluteTime,
      );
    } catch (e, s) {
      reportError(e, s, 'snooze reminder'); // i18n: keep
    }
  }

  /// A dose was taken or skipped: no more snoozed rings for it.
  static Future<void> cancelSnooze(int doseId) async {
    if (!enabled || !_ready) return;
    try {
      await _plugin.cancel(_snoozeBase + doseId);
    } catch (_) {}
  }
}
