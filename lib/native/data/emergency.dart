import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/providers.dart';
import '../../core/i18n.dart';
import 'doses.dart';

/// What first responders need for one person.
class Emergency {
  const Emergency({
    required this.memberId,
    required this.name,
    this.age,
    this.gender,
    this.blood,
    this.allergies = const [],
    this.conditions = const [],
    this.medicines = const [],
    this.contacts = const [],
    this.abha,
  });

  final int memberId;
  final String name;
  final int? age;
  final String? gender;
  final String? blood;
  final List<String> allergies;
  final List<String> conditions;

  /// "Telmisartan 40 mg · morning"
  final List<String> medicines;

  /// (name, relation, mobile)
  final List<(String, String, String)> contacts;
  final String? abha;

  String get about => [if (age != null) '$age years', if (gender != null && gender!.isNotEmpty) gender].join(' · ');

  /// [about] in the app's language.
  String get aboutTr => [if (age != null) tr('$age years'), if (gender != null && gender!.isNotEmpty) tr(gender!)].join(' · ');

  /// The card as plain text, for messages.
  String get text {
    final b = StringBuffer('${tr('EMERGENCY MEDICAL INFO')}\n$name${about.isEmpty ? '' : ', $aboutTr'}${blood == null ? '' : ', ${tr('Blood $blood')}'}\n');
    b.writeln(tr('Allergies: ${allergies.isEmpty ? tr('None known') : allergies.join(', ')}'));
    if (conditions.isNotEmpty) b.writeln(tr('Conditions: ${conditions.map(tr).join(', ')}'));
    if (medicines.isNotEmpty) b.writeln(tr('Medicines: ${medicines.join('; ')}'));
    if (contacts.isNotEmpty) b.writeln(tr('Contacts: ${[for (final c in contacts) '${c.$1} (${tr(c.$2)}) ${c.$3}'].join(', ')}'));
    if (abha != null) b.writeln(tr('ABHA: $abha'));
    return b.toString().trim();
  }

  /// What the lock-screen widget shows.
  Map<String, Object?> get widget => {
        'name': name,
        'blood': blood,
        'allergies': allergies.isEmpty ? 'No known allergies' : allergies.join(', '),
        'contact': contacts.isEmpty ? null : '${contacts.first.$1} ${contacts.first.$3}',
      };
}

String _cap(String s) => s.isEmpty ? s : s[0].toUpperCase() + s.substring(1);

/// One person's card: the server's record plus the medicines on today's list.
final emergencyProvider = FutureProvider.autoDispose.family<Emergency, int>((ref, id) async {
  final api = ref.watch(apiClientProvider);
  final j = await api.getMap('/family-members/$id/emergency-card');
  final m = await api.getMap('/family-members/$id');
  final doses = ref.watch(dosesProvider).valueOrNull ?? const <Dose>[];
  final meds = <String, List<String>>{};
  for (final d in doses.where((d) => d.memberId == id)) {
    meds.putIfAbsent(d.name, () => []).add(slotTitle(d.slot).toLowerCase());
  }
  final fromServer = [
    for (final e in (j['currentMedications'] as List? ?? const []))
      '${(e as Map)['name']}${e['dose'] == null ? '' : ' · ${e['dose']}'}'
  ];
  final blood = '${j['bloodGroup'] ?? ''}';
  return Emergency(
    memberId: id,
    name: '${j['memberName']}',
    age: (j['age'] as num?)?.toInt(),
    gender: _cap('${m['gender'] ?? ''}'),
    blood: blood.isEmpty || blood == 'unknown' ? null : blood,
    allergies: [for (final a in (j['allergies'] as List? ?? const [])) '$a'],
    conditions: [for (final c in (j['conditions'] as List? ?? const [])) '$c'],
    medicines: fromServer.isNotEmpty ? fromServer : [for (final e in meds.entries) '${e.key} · ${e.value.toSet().join(' and ')}'],
    contacts: [
      for (final c in (j['emergencyContacts'] as List? ?? const []))
        ('${(c as Map)['name']}', _cap('${c['relation'] ?? ''}'), '${c['mobile']}'),
    ],
    abha: j['abhaNumber'] as String?,
  );
});

/// The card shown on the lock-screen widget, if one is chosen. Kept on the
/// phone.
class LockScreenEmergency extends Notifier<Map<String, Object?>?> {
  static const _key = 'emergency_widget';

  @override
  Map<String, Object?>? build() {
    final raw = ref.read(keyValueStoreProvider).getString(_key);
    return raw == null ? null : Map<String, Object?>.from(jsonDecode(raw) as Map);
  }

  Future<void> set(Emergency? e) async {
    state = e == null ? null : {...e.widget, 'memberId': e.memberId};
    final store = ref.read(keyValueStoreProvider);
    if (e == null) {
      await store.remove(_key);
    } else {
      await store.setString(_key, jsonEncode(state));
    }
  }
}

final lockScreenEmergencyProvider = NotifierProvider<LockScreenEmergency, Map<String, Object?>?>(LockScreenEmergency.new);
