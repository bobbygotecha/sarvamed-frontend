import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/data/api_exception.dart';
import 'kit.dart';

/// The slivers for data that loads: shimmer cards while it comes, a calm
/// error card with "Try again" if it fails, and [data] once it is here.
/// Keeps showing old data during a refresh.
List<Widget> asyncSlivers<V>(
  AsyncValue<V> value, {
  required List<Widget> Function(V data) data,
  required VoidCallback onRetry,
  int skeletons = 3,
  double top = 12,
}) {
  if (value.hasValue) return data(value.requireValue);
  if (value.hasError) return [box(LoadError(value.error, onRetry: onRetry), t: top)];
  return [for (var i = 0; i < skeletons; i++) box(const SkeletonCard(), t: i == 0 ? top : 12)];
}

/// What a section shows when its data could not load.
class LoadError extends StatelessWidget {
  const LoadError(this.error, {super.key, required this.onRetry});
  final Object? error;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final offline = error is ApiException && (error as ApiException).code == 'network';
    return Card2(
      padding: const EdgeInsets.fromLTRB(16, 18, 16, 16),
      child: Column(children: [
        Container(
          width: 44,
          height: 44,
          decoration: BoxDecoration(color: offline ? kAmberTint : kRedTint, borderRadius: BorderRadius.circular(14)),
          child: Icon(offline ? Icons.wifi_off_rounded : Icons.error_outline_rounded, size: 22, color: offline ? kAmber : kRed),
        ),
        const SizedBox(height: 10),
        T(offline ? 'You’re offline' : 'Couldn’t load this', size: 16, w: 800, align: TextAlign.center),
        const SizedBox(height: 4),
        T(friendlyError(error), size: 13, lh: 1.45, color: kSub, align: TextAlign.center),
        const SizedBox(height: 12),
        LinkButton('Try again', size: 14, onTap: onRetry),
      ]),
    );
  }
}
