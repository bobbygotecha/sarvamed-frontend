import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/providers.dart';
import 'format.dart';
import 'session.dart';

/// The header facts of the order just placed (falls back to the design's sample).
class LastOrder {
  const LastOrder(
      {this.id = 'SM-482913',
      this.summary = '3 medicines · ₹590 paid',
      this.forLine = 'For Papa · Telmisartan, Metformin, Atorvastatin',
      this.who = 'Papa'});
  /// Nothing known yet (live mode before the order has loaded).
  const LastOrder.blank()
      : id = '',
        summary = '',
        forLine = '',
        who = '';
  final String id;
  final String summary;
  final String forLine;
  final String who;
}

final lastOrderProvider = FutureProvider.autoDispose<LastOrder>((ref) async {
  final id = lastOrderId;
  final blank = ref.read(sampleModeProvider) ? const LastOrder() : const LastOrder.blank();
  if (id == null) return blank;
  try {
    final o = await ref.read(apiClientProvider).getMap('/orders/$id');
    final items = (o['items'] as List).map((e) => Map<String, dynamic>.from(e as Map)).toList();
    final names = items.map((e) => '${e['medicineName']}'.replaceFirst(RegExp(r'\s+\d.*$'), '')).join(', ');
    final p = Map<String, dynamic>.from(o['patient'] as Map);
    final who = memberName(p);
    return LastOrder(
      id: id,
      summary: '${items.length} ${items.length == 1 ? 'medicine' : 'medicines'} · ${rupees((o['amounts'] as Map)['total'])} paid',
      forLine: 'For $who · $names',
      who: who,
    );
  } catch (_) {
    return blank;
  }
});
