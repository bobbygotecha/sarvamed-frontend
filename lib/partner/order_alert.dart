import 'dart:async';

import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart' show WidgetsBinding;
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/data/key_value_store.dart';
import '../core/providers.dart';
import 'web/browser_alerts.dart';

/// The new-order tones bundled with the app: (id, asset, name).
const alertTones = [
  ('order', 'sounds/partner_order.wav', 'Order bell'),
  ('chime', 'sounds/partner_chime.wav', 'Chime'),
  ('beep', 'sounds/partner_beep.wav', 'Quick beeps'),
];

/// How the new-order alert sounds on this device: the tone, vibration, and
/// whether it keeps ringing until the order is opened.
class AlertSettings {
  const AlertSettings({this.tone = 'order', this.vibrate = true, this.repeat = false});
  final String tone;
  final bool vibrate;
  final bool repeat;

  String get asset => alertTones.firstWhere((t) => t.$1 == tone, orElse: () => alertTones.first).$2;

  AlertSettings copyWith({String? tone, bool? vibrate, bool? repeat}) =>
      AlertSettings(tone: tone ?? this.tone, vibrate: vibrate ?? this.vibrate, repeat: repeat ?? this.repeat);

  static const _tone = 'partner_alert_tone';
  static const _vibrate = 'partner_alert_vibrate';
  static const _repeat = 'partner_alert_repeat';

  static AlertSettings read(KeyValueStore s) => AlertSettings(
        tone: s.getString(_tone) ?? 'order',
        vibrate: s.getString(_vibrate) != 'false',
        repeat: s.getString(_repeat) == 'true',
      );

  Future<void> save(KeyValueStore s) async {
    await s.setString(_tone, tone);
    await s.setString(_vibrate, '$vibrate');
    await s.setString(_repeat, '$repeat');
  }
}

/// The alert settings of this device; [AlertSettingsNotifier.set] saves them.
class AlertSettingsNotifier extends Notifier<AlertSettings> {
  @override
  AlertSettings build() => AlertSettings.read(ref.watch(keyValueStoreProvider));

  Future<void> set(AlertSettings s) async {
    state = s;
    await s.save(ref.read(keyValueStoreProvider));
  }
}

final alertSettingsProvider = NotifierProvider<AlertSettingsNotifier, AlertSettings>(AlertSettingsNotifier.new);

/// Rings while the app is open: the order sound for a new order or a rider
/// who declined, and on the web a browser notification too (the pharmacy
/// counter PC keeps the tab open). Phones in the background get the push
/// on the `partner_orders` channel instead.
///
/// Follows [settings] (the tone, vibration, and "repeat until opened",
/// which rings again every few seconds until [stop], for up to 5 minutes).
class OrderAlert {
  OrderAlert();

  /// Set by [orderAlertProvider] from the device's settings.
  AlertSettings settings = const AlertSettings();

  AudioPlayer? _player;
  DateTime _last = DateTime.fromMillisecondsSinceEpoch(0);
  Timer? _repeat;

  /// Repeats between rings, and the longest a repeat goes on.
  static const repeatEvery = Duration(seconds: 6);
  static const repeatFor = Duration(minutes: 5);

  /// Off in tests (no sound plugin there). Checked through the binding,
  /// which also works in the web build (no dart:io).
  static bool get _off {
    try {
      return WidgetsBinding.instance.runtimeType.toString().contains('Test');
    } catch (_) {
      return false;
    }
  }

  /// Whether a repeating alert is ringing now.
  bool get repeating => _repeat != null;

  /// Rings once (not more than every few seconds) and, on the web, shows
  /// [title] and [body] (already translated) as a browser notification. [onOpen] runs when the
  /// notification is clicked. With "repeat until opened" it keeps ringing
  /// until [stop].
  Future<void> ring({required String title, required String body, void Function()? onOpen}) async {
    if (_off) return;
    final now = DateTime.now();
    if (now.difference(_last) < const Duration(seconds: 3)) return;
    _last = now;
    await _sound();
    if (kIsWeb) showBrowserNotification(title, body, onClick: onOpen);
    if (settings.repeat && _repeat == null) {
      final until = now.add(repeatFor);
      _repeat = Timer.periodic(repeatEvery, (t) {
        if (DateTime.now().isAfter(until)) {
          stop();
          return;
        }
        unawaited(_sound());
      });
    }
  }

  /// Plays [tone] (a [alertTones] id) once, as a preview.
  Future<void> preview(String tone) async {
    if (_off) return;
    await _play(alertTones.firstWhere((t) => t.$1 == tone, orElse: () => alertTones.first).$2);
  }

  Future<void> _sound() async {
    if (settings.vibrate) unawaited(HapticFeedback.heavyImpact().catchError((_) {}));
    await _play(settings.asset);
  }

  Future<void> _play(String asset) async {
    try {
      final p = _player ??= AudioPlayer();
      await p.stop();
      await p.play(AssetSource(asset), volume: 1);
    } catch (_) {}
  }

  /// An order was opened (or the alert was seen): a repeating alert stops.
  void stop() {
    _repeat?.cancel();
    _repeat = null;
  }
}

final orderAlertProvider = Provider<OrderAlert>((ref) {
  final alert = OrderAlert()..settings = ref.read(alertSettingsProvider);
  ref.listen(alertSettingsProvider, (_, s) => alert.settings = s);
  ref.onDispose(alert.stop);
  return alert;
});
