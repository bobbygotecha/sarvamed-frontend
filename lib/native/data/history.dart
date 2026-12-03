import 'dart:math' as math;

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/providers.dart';

/// Every reading of one test for one person, oldest first.
class ResultHistory {
  ResultHistory({required this.name, required this.unit, this.low, this.high, required this.points});
  final String name;
  final String unit;
  final double? low;
  final double? high;
  final List<(DateTime, double)> points;

  double get latest => points.last.$2;

  bool inRange(double v) => (low == null || v >= low!) && (high == null || v <= high!);

  /// "Healthy below 100", "Healthy 0.7–1.3".
  String get range => switch ((low, high)) {
        (final l?, final h?) => 'Healthy ${fmtNum(l)}–${fmtNum(h)}',
        (final l?, null) => 'Healthy above ${fmtNum(l)}',
        (null, final h?) => 'Healthy below ${fmtNum(h)}',
        _ => '',
      };

  /// +1 when [now] is healthier than [before], -1 when worse, 0 when about
  /// the same (within 2%).
  int change(double before, double now) {
    if (before == 0 || ((now - before) / before).abs() < 0.02) return 0;
    // Moving around inside the healthy range isn't better or worse.
    if (inRange(before) && inRange(now)) return 0;
    double distance(double v) {
      if (low != null && high != null) {
        if (v < low!) return low! - v;
        if (v > high!) return v - high!;
        return 0;
      }
      if (high != null) return v - high!; // lower is better
      if (low != null) return low! - v; // higher is better
      return 0;
    }

    final a = math.max(0.0, distance(before)), b = math.max(0.0, distance(now));
    if (b < a) return 1;
    if (b > a) return -1;
    return 0;
  }
}

String fmtNum(num v) => v % 1 == 0 ? '${v.toInt()}' : v.toStringAsFixed(v.abs() < 10 ? 1 : 0);

/// All of one person's results with their past readings, by test name.
final historyProvider = FutureProvider.autoDispose.family<List<ResultHistory>, int>((ref, id) async {
  final ins = await ref.watch(apiClientProvider).getMap('/family-members/$id/insights');
  final trends = <String, List<(DateTime, double)>>{
    for (final t in (ins['trends'] as List? ?? const []))
      '${(t as Map)['testName']}': [
        for (final p in (t['points'] as List? ?? const []))
          (DateTime.parse('${(p as Map)['date']}'), (p['value'] as num).toDouble()),
      ]..sort((a, b) => a.$1.compareTo(b.$1)),
  };
  final out = <ResultHistory>[];
  for (final s in (ins['bodySystems'] as List? ?? const [])) {
    for (final f in ((s as Map)['findings'] as List? ?? const [])) {
      final m = Map<String, dynamic>.from(f as Map);
      final name = '${m['testName'] ?? m['name']}';
      final value = double.tryParse('${m['value']}');
      final pts = [...?trends[name]];
      if (pts.isEmpty && value != null) pts.add((DateTime.now(), value));
      if (pts.isEmpty) continue;
      out.add(ResultHistory(
        name: name,
        unit: '${m['unit'] ?? ''}',
        low: (m['refLow'] as num?)?.toDouble() ?? (m['low'] as num?)?.toDouble(),
        high: (m['refHigh'] as num?)?.toDouble() ?? (m['high'] as num?)?.toDouble(),
        points: pts,
      ));
    }
  }
  return out;
});
