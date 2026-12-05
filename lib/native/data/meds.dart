import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/providers.dart';
import 'family.dart';

/// A medicine on someone's schedule, for refills.
class ScheduledMed {
  const ScheduledMed({required this.id, required this.name, required this.who, this.memberId, this.left, this.alertAt});
  final int id;
  final int? memberId;
  final String name;
  final String who;
  final int? left;
  final int? alertAt;
  bool get low => left != null && left! <= (alertAt ?? 5);
}

/// Everyone's active scheduled medicines, lowest stock first.
final scheduledMedsProvider = FutureProvider.autoDispose<List<ScheduledMed>>((ref) async {
  final api = ref.watch(apiClientProvider);
  final family = await ref.watch(familyProvider.future);
  final out = <ScheduledMed>[];
  for (final m in family) {
    for (final r in await api.getItems('/family-members/${m.id}/medications')) {
      if (r['active'] == false) continue;
      out.add(ScheduledMed(
        id: (r['id'] as num).toInt(),
        name: '${r['name']}',
        who: m.short,
        memberId: m.id,
        left: (r['stockRemaining'] as num?)?.toInt(),
        alertAt: (r['refillAlertAt'] as num?)?.toInt(),
      ));
    }
  }
  out.sort((a, b) => (a.left ?? 999).compareTo(b.left ?? 999));
  return out;
});

