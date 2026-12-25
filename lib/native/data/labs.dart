import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../core/providers.dart';

/// A lab test or a package of tests.
class LabItem {
  const LabItem({
    required this.id,
    required this.name,
    required this.package,
    required this.count,
    required this.price,
    required this.mrp,
    required this.preparation,
    required this.summary,
    this.tag,
    this.groups = const [],
    this.reportHours = 24,
    this.lab = '',
  });

  final int id;
  final String name;
  final bool package;
  final int count;
  final double price;
  final double mrp;
  final String preparation;
  final String summary;
  final String? tag;
  final List<LabGroup> groups;
  final int reportHours;

  /// The lab that runs it, when the server names one.
  final String lab;

  factory LabItem.fromJson(Map<String, dynamic> j) => LabItem(
        id: j['id'] as int,
        name: '${j['name']}',
        package: j['type'] == 'package',
        count: (j['parameterCount'] as num?)?.toInt() ?? 1,
        price: double.tryParse('${j['price']}') ?? 0,
        mrp: double.tryParse('${j['mrp']}') ?? 0,
        preparation: '${j['preparation'] ?? ''}',
        summary: '${j['summary'] ?? ''}',
        tag: j['tag'] as String?,
        groups: [for (final g in (j['groups'] as List? ?? const [])) LabGroup.fromJson(Map<String, dynamic>.from(g as Map))],
        reportHours: (j['reportInHours'] as num?)?.toInt() ?? 24,
        lab: '${j['labName'] ?? j['lab'] ?? j['partnerName'] ?? ''}',
      );

  int get off => mrp <= price ? 0 : ((1 - price / mrp) * 100).round();
  bool get fasting => preparation.toLowerCase().contains('fast') && !preparation.toLowerCase().contains('no fasting');

  /// How many tests a package holds as listed (its groups), or [count].
  int get testCount => groups.isEmpty ? count : groups.fold(0, (a, g) => a + g.tests.length);
}

class LabGroup {
  const LabGroup(this.name, this.tone, this.tests);
  final String name;
  final String tone; // amber | teal | blue | neutral
  final List<(String, String)> tests;

  factory LabGroup.fromJson(Map<String, dynamic> j) => LabGroup(
        '${j['name']}',
        '${j['tone'] ?? 'neutral'}',
        [for (final t in (j['tests'] as List? ?? const [])) ('${(t as Map)['name']}', '${t['about'] ?? ''}')],
      );
}

/// A home-collection slot.
class LabSlot {
  const LabSlot(this.id, this.start, this.end);
  final String id;
  final DateTime start;
  final DateTime end;

  String get label => '${DateFormat('EEE d MMM').format(start)}, ${DateFormat('h:mm a').format(start)}';
  String get range => '${DateFormat('EEE d MMM').format(start)}, ${DateFormat('h:mm').format(start)} – ${DateFormat('h:mm a').format(end)}';
}

/// What the person is booking: a package id or a set of test ids.
List<int> labSelection = const [10];

/// The booking just made, for the confirmation screen.
Map<String, dynamic>? lastLabBooking;

final labCatalogProvider = FutureProvider.autoDispose<List<LabItem>>((ref) async {
  final rows = await ref.watch(apiClientProvider).getItems('/lab-tests');
  return [for (final r in rows) LabItem.fromJson(r)];
});

final labSlotsProvider = FutureProvider.autoDispose<List<LabSlot>>((ref) async {
  final rows = await ref.watch(apiClientProvider).getItems('/lab-slots');
  DateTime at(Map r, String k) => DateTime.parse('${r['date']}T${r[k]}:00');
  return [
    for (final r in rows)
      if (r['available'] != false) LabSlot('${r['slotId']}', at(r, 'startTime'), at(r, 'endTime')),
  ];
});

Future<Map<String, dynamic>> bookLab(WidgetRef ref,
    {required List<int> testIds, required List<int> memberIds, required LabSlot? slot, required int? addressId}) async {
  final r = Map<String, dynamic>.from(await ref.read(apiClientProvider).send('POST', '/lab-bookings', body: {
    'testIds': testIds,
    'familyMemberIds': memberIds,
    if (slot != null) 'slotId': slot.id,
    if (slot != null) 'date': DateFormat('yyyy-MM-dd').format(slot.start),
    if (slot != null) 'startTime': DateFormat('HH:mm').format(slot.start),
    if (slot != null) 'endTime': DateFormat('HH:mm').format(slot.end),
    if (addressId != null) 'addressId': addressId,
    'paymentMethod': 'online', // same words as orders: online or cash
  }) as Map);
  lastLabBooking = r;
  return r;
}
