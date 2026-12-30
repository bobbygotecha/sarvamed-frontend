import 'dart:async';

import 'package:flutter/foundation.dart';

import '../../core/api/http_api.dart' show newIdempotencyKey;
import '../../core/data/api_exception.dart';
import '../../core/device/media.dart';
import 'rider_api.dart';

/// What a rider marks on a delivery.
enum RiderActionKind { pickup, deliver, failed, proof }

/// One action, with everything the rider typed or took (the code, the
/// cash, the photos), and the `Idempotency-Key` it keeps across retries.
class RiderAction {
  RiderAction({
    required this.kind,
    required this.orderId,
    String? key,
    this.code = '',
    this.cashCollected = false,
    this.cashAmount,
    this.cashPaise,
    this.reason = '',
    this.note,
    this.photos = const [],
  }) : key = key ?? newIdempotencyKey();

  final RiderActionKind kind;
  final String orderId;
  final String key;

  /// The seal code (pickup) or the customer's code (deliver).
  final String code;
  final bool cashCollected;

  /// Cash taken in rupees ("150.50") when it differs, for deliver.
  final String? cashAmount;

  /// Cash taken in paise, for proof.
  final int? cashPaise;

  /// Why it couldn't be delivered (failed) or why there is no code (proof).
  final String reason;
  final String? note;

  /// Photos still on the phone; uploaded once, then [fileKeys] keeps them.
  final List<PickedPage> photos;
  List<String>? fileKeys;

  /// What the server said no to (a wrong code, the order changed). Not sent
  /// again; the rider sees it on the delivery.
  String? problem;
  Object? problemError;

  /// The status the delivery goes to once this is done.
  String get nextStatus => switch (kind) {
        RiderActionKind.pickup => 'out_for_delivery',
        RiderActionKind.deliver => 'delivered',
        RiderActionKind.failed => 'delivery_failed',
        RiderActionKind.proof => 'delivered',
      };
}

/// What an action sheet ends with.
class RiderSent {
  const RiderSent({this.job, this.queued = false, this.noCode = false});

  /// The delivery as the server has it now (pickup, deliver).
  final RiderJob? job;

  /// No internet: kept, and sent when the phone is back online.
  final bool queued;

  /// The rider tapped "Customer doesn't have the code?" (open the proof sheet).
  final bool noCode;
}

/// Sends the rider's actions, and keeps those that couldn't go for want of
/// internet: tried again every [retryEvery] and as soon as any call gets
/// through ([connection]), each with its own key, so the server does it
/// once however many tries it takes. Kept for this app run.
class RiderOutbox extends ChangeNotifier {
  RiderOutbox(this._api, {this.retryEvery = const Duration(seconds: 15), RiderConnection? connection}) : _connection = connection {
    _connection?.addListener(_onConnection);
  }

  final RiderApi _api;
  final Duration retryEvery;
  final RiderConnection? _connection;
  final List<RiderAction> _items = [];
  Timer? _timer;
  bool _flushing = false;
  bool _disposed = false;

  /// Called after an action from the outbox got through (reload the lists).
  VoidCallback? onSent;

  /// Everything waiting or refused, oldest first.
  List<RiderAction> get items => List.unmodifiable(_items);

  /// Still waiting to be sent (not refused).
  List<RiderAction> get waiting => [for (final a in _items) if (a.problem == null) a];

  List<RiderAction> forOrder(String id) => [for (final a in _items) if (a.orderId == id) a];

  /// [job] as it will be once its waiting actions are sent.
  RiderJob overlay(RiderJob job) {
    var j = job;
    for (final a in forOrder(job.id)) {
      if (a.problem == null) j = j.withStatus(a.nextStatus);
    }
    return j;
  }

  /// Sends [a] now. No internet: keeps it, retries later, and answers
  /// queued. Any other error is thrown and nothing is kept.
  Future<RiderSent> send(RiderAction a) async {
    // An earlier action of this delivery still waits: this one goes after it.
    if (_items.any((p) => p.orderId == a.orderId && p.problem == null)) {
      _keep(a);
      return const RiderSent(queued: true);
    }
    try {
      return RiderSent(job: await _run(a));
    } on ApiException catch (e) {
      if (e.code != 'network') rethrow;
      _keep(a);
      return const RiderSent(queued: true);
    }
  }

  /// Takes a refused action off the delivery (the rider has seen it).
  void dismiss(RiderAction a) {
    _items.remove(a);
    _notify();
  }

  void _keep(RiderAction a) {
    _items.add(a);
    _connection?.value = false;
    _schedule();
    _notify();
  }

  void _schedule() {
    if (_disposed) return;
    if (waiting.isEmpty) {
      _timer?.cancel();
      _timer = null;
      return;
    }
    _timer ??= Timer.periodic(retryEvery, (_) => unawaited(flush()));
  }

  void _onConnection() {
    if (_connection?.value == true && waiting.isNotEmpty) unawaited(flush());
  }

  /// Tries everything waiting, in order. Stops at the first network error.
  Future<void> flush() async {
    if (_flushing || _disposed) return;
    _flushing = true;
    var sent = false;
    try {
      final blocked = <String>{};
      for (final a in List.of(_items)) {
        if (a.problem != null) {
          blocked.add(a.orderId);
          continue;
        }
        if (blocked.contains(a.orderId)) continue;
        try {
          await _run(a);
          _items.remove(a);
          sent = true;
        } on ApiException catch (e) {
          if (e.code == 'network') break;
          a
            ..problem = e.code
            ..problemError = e;
          blocked.add(a.orderId);
        }
      }
    } finally {
      _flushing = false;
      _schedule();
      _notify();
      if (sent) onSent?.call();
    }
  }

  Future<RiderJob?> _run(RiderAction a) async {
    if (a.photos.isNotEmpty && a.fileKeys == null) a.fileKeys = await _api.uploadPhotos(a.photos);
    final keys = a.fileKeys ?? const <String>[];
    switch (a.kind) {
      case RiderActionKind.pickup:
        return _api.pickUp(a.orderId, a.code, key: a.key);
      case RiderActionKind.deliver:
        return _api.deliver(a.orderId, a.code, cashCollected: a.cashCollected, cashAmount: a.cashAmount, key: a.key);
      case RiderActionKind.failed:
        await _api.failed(a.orderId, a.reason, note: a.note, fileKeys: keys, key: a.key);
        return null;
      case RiderActionKind.proof:
        await _api.proof(a.orderId, a.reason, note: a.note, fileKeys: keys, cashAmount: a.cashPaise, key: a.key);
        return null;
    }
  }

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    _timer?.cancel();
    _connection?.removeListener(_onConnection);
    super.dispose();
  }
}
