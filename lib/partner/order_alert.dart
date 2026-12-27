import 'dart:async';

import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart' show WidgetsBinding;
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'web/browser_alerts.dart';

/// Rings while the app is open: the order sound for a new order or a rider
/// who declined, and on the web a browser notification too (the pharmacy
/// counter PC keeps the tab open). Phones in the background get the push
/// on the `partner_orders` channel instead.
class OrderAlert {
  OrderAlert();

  AudioPlayer? _player;
  DateTime _last = DateTime.fromMillisecondsSinceEpoch(0);

  /// Off in tests (no sound plugin there). Checked through the binding,
  /// which also works in the web build (no dart:io).
  static bool get _off {
    try {
      return WidgetsBinding.instance.runtimeType.toString().contains('Test');
    } catch (_) {
      return false;
    }
  }

  /// Rings once (not more than every few seconds) and, on the web, shows
  /// [title] and [body] (already translated) as a browser notification. [onOpen] runs when the
  /// notification is clicked.
  Future<void> ring({required String title, required String body, void Function()? onOpen}) async {
    if (_off) return;
    final now = DateTime.now();
    if (now.difference(_last) < const Duration(seconds: 3)) return;
    _last = now;
    unawaited(HapticFeedback.heavyImpact().catchError((_) {}));
    try {
      final p = _player ??= AudioPlayer();
      await p.stop();
      await p.play(AssetSource('sounds/partner_order.wav'), volume: 1);
    } catch (_) {}
    if (kIsWeb) showBrowserNotification(title, body, onClick: onOpen);
  }
}

final orderAlertProvider = Provider<OrderAlert>((ref) => OrderAlert());
