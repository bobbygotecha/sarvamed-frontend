import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/providers.dart';
import '../data/order.dart';
import '../data/tracking.dart';
import '../kit/actions.dart';
import '../kit/kit.dart';

/// The rider's live position for an order that is out for delivery. Asks
/// `GET /orders/{id}/tracking` every [every] while this screen is the one
/// on top and the app is open, and shows how far away the rider is, when
/// that was last heard, and a Google Maps link. With no position from the
/// server it says the location will show up; a failed request keeps the last
/// position it had.
class RiderLiveCard extends ConsumerStatefulWidget {
  const RiderLiveCard({super.key, required this.orderId, this.destination, this.every = const Duration(seconds: 15)});
  final String orderId;

  /// The delivery address (`{lat, lng}`), for the distance when the server
  /// doesn't send one.
  final Map<String, dynamic>? destination;
  final Duration every;

  @override
  ConsumerState<RiderLiveCard> createState() => _RiderLiveCardState();
}

class _RiderLiveCardState extends ConsumerState<RiderLiveCard> with WidgetsBindingObserver {
  Timer? _timer;
  RiderFix? _fix;
  bool _loading = false;
  bool _foreground = true;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _poll();
    _timer = Timer.periodic(widget.every, (_) => _poll());
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _timer?.cancel();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    final was = _foreground;
    _foreground = state == AppLifecycleState.resumed;
    if (_foreground && !was) _poll();
  }

  bool get _visible => mounted && _foreground && (ModalRoute.of(context)?.isCurrent ?? true);

  Future<void> _poll() async {
    if (_loading || !_visible) return;
    _loading = true;
    try {
      final j = await ref.read(apiClientProvider).getMap('/orders/${widget.orderId}/tracking');
      if (!mounted) return;
      final fix = RiderFix.fromJson(Map<String, dynamic>.from(j), destination: widget.destination);
      setState(() => _fix = fix);
      // Delivered (or anything else): the order screen shows what happened.
      if (fix.status.isNotEmpty && fix.status != 'out_for_delivery') ref.invalidate(orderProvider(widget.orderId));
    } catch (_) {
      // Keep the last position; the next tick tries again.
    } finally {
      _loading = false;
    }
  }

  @override
  Widget build(BuildContext context) {
    final f = _fix;
    final km = f?.kmAway;
    final at = f?.updatedAt;
    final maps = f?.mapsUrl;
    final title = km != null
        ? 'Rider is ${distanceText(km)} away'
        : (f?.etaMinutes != null ? 'Rider is about ${f!.etaMinutes} min away' : 'Your rider is on the way');
    String? when;
    if (at != null) {
      final s = DateTime.now().difference(at).inSeconds;
      final m = (s / 60).round();
      when = s < 45
          ? 'Updated just now'
          : m < 60
              ? 'Updated $m min ago'
              : 'Updated ${(m / 60).round()} hr ago';
    }
    return Card2(
      key: const ValueKey('rider-live'),
      padding: const EdgeInsets.all(16),
      shadow: cardShadow,
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(children: [
          const IconTile('k81ef9d', size: 44, tone: Tone.blue, radius: 14),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              T(title, size: 16, w: 800),
              if (f != null && f.name.isNotEmpty) T(f.name, size: 13, color: kSub, maxLines: 1, ellipsis: true),
              T(
                  f == null
                      ? 'Finding your rider…'
                      : !f.hasLocation
                          ? 'The rider’s location shows here once they share it'
                          : when ?? 'Live location',
                  size: 12,
                  color: kSub),
            ]),
          ),
          if (f != null && f.mobile.isNotEmpty)
            Tap(
              scale: 0.9,
              label: 'Call the rider',
              onTap: () => call(f.mobile),
              child: const MinTap(child: IconTile('k011c5f', size: 40, tone: Tone.blue, radius: 999)),
            ),
        ]),
        if (maps != null) ...[
          const SizedBox(height: 12),
          SecondaryButton('Open in Google Maps',
              height: 44, icon: const Sv('kaa5704', size: 16, color: kSapphire), onTap: () => openUrl(maps)),
        ],
      ]),
    );
  }
}
