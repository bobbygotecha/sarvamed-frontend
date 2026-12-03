import 'package:flutter/services.dart';

/// Shows an order's progress as an iOS Live Activity on the lock screen and
/// in the Dynamic Island. Does nothing where Live Activities aren't
/// available (Android, iOS before 16.1, or turned off in Settings).
abstract final class OrderActivity {
  static const _channel = MethodChannel('sarvamed/order_activity');

  /// Starts the activity for [orderId], or updates it if it's running.
  /// [progress] is 0–1 along the delivery; [eta] like "7:30 PM".
  static Future<void> show({
    required String orderId,
    required String who,
    required String status,
    String? eta,
    double progress = 0,
  }) async {
    try {
      await _channel.invokeMethod('show', {'orderId': orderId, 'who': who, 'status': status, 'eta': eta, 'progress': progress});
    } catch (_) {}
  }

  /// Ends the activity, leaving a final "Delivered" state for a while when
  /// [delivered].
  static Future<void> end({bool delivered = false}) async {
    try {
      await _channel.invokeMethod('end', {'delivered': delivered});
    } catch (_) {}
  }
}
