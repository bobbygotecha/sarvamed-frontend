import 'package:flutter/painting.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../core/api/api_client.dart';
import '../../core/providers.dart';
import '../../data/models/api_models.dart';
import '../../dc/dc_bindings.dart' show dcDataVersion;

enum MemberTone { good, warn, neutral }

/// One person in the "Your family" strip.
class MemberChip {
  const MemberChip({required this.member, required this.label, required this.status, required this.tone});

  final FamilyMember member;

  /// "You", "Papa", "Maa" or a first name.
  final String label;
  final String status;
  final MemberTone tone;

  String get initials {
    final parts = (member.name ?? label).trim().split(RegExp(r'\s+'));
    final first = parts.first.isEmpty ? '?' : parts.first[0];
    final last = parts.length > 1 ? parts.last[0] : '';
    return (first + last).toUpperCase();
  }
}

class RefillDue {
  const RefillDue({required this.medicineName, required this.forLabel, required this.daysLeft});
  final String medicineName;
  final String forLabel;
  final int daysLeft;
}

/// Everything Home shows, composed from `/me`, `/addresses`,
/// `/family-members`, `/medications`, `/doses` and
/// `/notifications/unread-count` in the API contract.
class HomeData {
  const HomeData({
    required this.profile,
    required this.addressLine,
    required this.unread,
    required this.members,
    required this.refill,
    required this.swaraLine,
    required this.setupDone,
    required this.setupTotal,
  });

  final Profile profile;
  final String addressLine;
  final int unread;
  final List<MemberChip> members;
  final RefillDue? refill;

  /// "Papa has 2 doses left today. I'll remind him at 8 PM."
  final String swaraLine;
  final int setupDone;
  final int setupTotal;

  String get firstName => (profile.personalDetails?.name ?? 'there').split(' ').first;
  String get initial => firstName.isEmpty ? '?' : firstName[0].toUpperCase();
}

abstract interface class HomeRepository {
  Future<HomeData> load();
}

final homeRepositoryProvider = Provider<HomeRepository>((ref) => ApiHomeRepository(ref.watch(apiClientProvider)));

final homeDataProvider = FutureProvider.autoDispose<HomeData>((ref) {
  // Anything that changes server data (an order, a read notification) bumps
  // this, so the bell, refill card and family strip stay current.
  void again() => ref.invalidateSelf();
  dcDataVersion.addListener(again);
  ref.onDispose(() => dcDataVersion.removeListener(again));
  return ref.watch(homeRepositoryProvider).load();
});

/// Home built from the API: `/me`, `/addresses`, `/family-members`,
/// `/family-members/{id}/medications`, `/doses`, `/consultations` and
/// `/notifications/unread-count`.
class ApiHomeRepository implements HomeRepository {
  ApiHomeRepository(this.api);

  final ApiClient api;

  static Map<String, Object?> _m(Object? o) => Map<String, Object?>.from(o as Map);

  @override
  Future<HomeData> load() async {
    final me = _m(await api.getMap('/me'));
    final addresses = [for (final a in await api.getList('/addresses')) _m(a)];
    final familyJson = [for (final f in await api.getList('/family-members')) _m(f)];
    final unread = UnreadCount.fromJson(_m(await api.getMap('/notifications/unread-count')));
    final doses = [for (final d in (await api.getMap('/doses'))['doses'] as List) _m(d)];
    final consults = [for (final c in (await api.getMap('/consultations'))['items'] as List) _m(c)];

    final members = familyJson.map(FamilyMember.fromJson).toList();
    final meds = <Medication>[
      for (final m in members) ...[
        for (final j in await api.getList('/family-members/${m.id}/medications')) Medication.fromJson(_m(j)),
      ],
    ];

    String label(FamilyMember m) => switch (m.relation) {
          'self' => 'You',
          'father' => 'Papa',
          'mother' => 'Maa',
          _ => (m.name ?? '').split(' ').first,
        };

    bool low(Medication m) => m.active && m.stockRemaining != null && m.stockRemaining! <= (m.refillAlertAt ?? 5);
    final dueMeds = meds.where(low).toList()..sort((a, b) => a.stockRemaining!.compareTo(b.stockRemaining!));

    final now = DateTime.now();
    List<Map<String, Object?>> pendingFor(int id) => [
          for (final d in doses)
            if (d['familyMemberId'] == id && (d['status'] == 'pending' || d['status'] == 'snoozed')) d,
        ];

    final chips = <MemberChip>[];
    for (final m in members) {
      final refill = dueMeds.any((e) => e.familyMemberId == m.id);
      Map<String, Object?>? next;
      for (final c in consults) {
        final start = DateTime.tryParse('${c['startAt']}');
        final who = (c['patient'] as Map?)?['name'];
        if (c['status'] == 'booked' && who == m.name && start != null && start.isAfter(now)) {
          if (next == null || start.isBefore(DateTime.parse('${next['startAt']}'))) next = c;
        }
      }
      if (refill) {
        chips.add(MemberChip(member: m, label: label(m), status: 'Refill due', tone: MemberTone.warn));
      } else if (next != null) {
        final spec = '${((next['doctor'] as Map?)?['specialty'] as Map?)?['name'] ?? 'Visit'}';
        final short = spec.toLowerCase().startsWith('physio') ? 'Physio' : spec.split(' ').first;
        chips.add(MemberChip(
          member: m,
          label: label(m),
          status: '$short ${DateFormat('E').format(DateTime.parse('${next['startAt']}').toLocal())}',
          tone: MemberTone.neutral,
        ));
      } else {
        chips.add(MemberChip(member: m, label: label(m), status: 'All good', tone: MemberTone.good));
      }
    }

    RefillDue? refill;
    if (dueMeds.isNotEmpty) {
      final med = dueMeds.first;
      final who = members.firstWhere((e) => e.id == med.familyMemberId);
      refill = RefillDue(medicineName: med.name ?? 'Medicine', forLabel: label(who), daysLeft: med.stockRemaining ?? 0);
    }

    // Swara's line: the family member with the most doses still to take.
    String swara = 'All doses are done for today.';
    FamilyMember? busiest;
    var most = 0;
    for (final m in members) {
      if (m.relation == 'self') continue;
      final n = pendingFor(m.id).length;
      if (n > most) {
        most = n;
        busiest = m;
      }
    }
    if (busiest != null) {
      final at = pendingFor(busiest.id).map((d) => DateTime.tryParse('${d['scheduledAt']}')).whereType<DateTime>().toList()..sort();
      final when = at.isEmpty
          ? ''
          : ' I’ll remind ${busiest.gender == 'female' ? 'her' : 'him'} at ${DateFormat('h:mm a').format(at.first.toLocal()).replaceAll(':00', '')}.';
      swara = '${label(busiest)} has $most ${most == 1 ? 'dose' : 'doses'} left today.$when';
    }

    final def = addresses.firstWhere((a) => a['id'] == me['defaultAddressId'],
        orElse: () => addresses.isEmpty ? <String, Object?>{} : addresses.first);
    return HomeData(
      profile: Profile.fromJson(me),
      addressLine: def.isEmpty ? 'Add an address' : '${def['addressLine']}, ${def['city']}',
      unread: unread.unread,
      members: chips,
      refill: refill,
      swaraLine: swara,
      setupDone: 2,
      setupTotal: 4,
    );
  }
}

/// Dummy data shaped exactly like the API responses.
class FakeHomeRepository implements HomeRepository {
  FakeHomeRepository({this.delay = const Duration(milliseconds: 700)});

  final Duration delay;

  static const _members = <Map<String, Object?>>[
    {
      'id': 1,
      'name': 'Ananya Sharma',
      'relation': 'self',
      'gender': 'female',
      'dateOfBirth': '1994-08-12',
      'age': 32,
      'isMinor': false,
      'avatarColor': '#193A65',
    },
    {
      'id': 2,
      'name': 'Ramesh Sharma',
      'relation': 'father',
      'gender': 'male',
      'dateOfBirth': '1958-03-02',
      'age': 68,
      'isMinor': false,
      'avatarColor': '#DCE6F5',
    },
    {
      'id': 3,
      'name': 'Sunita Sharma',
      'relation': 'mother',
      'gender': 'female',
      'dateOfBirth': '1961-11-21',
      'age': 65,
      'isMinor': false,
      'avatarColor': '#E3ECEB',
    },
  ];

  @override
  Future<HomeData> load() async {
    await Future<void>.delayed(delay);
    final profile = Profile.fromJson(const {
      'id': 42,
      'mobile': '9876543210',
      'personalDetails': {'name': 'Ananya Sharma', 'dateOfBirth': '1994-08-12', 'gender': 'female'},
      'defaultAddressId': 7,
      'status': 'active',
    });
    final members = _members.map(FamilyMember.fromJson).toList();
    String label(FamilyMember m) => switch (m.relation) {
          'self' => 'You',
          'father' => 'Papa',
          'mother' => 'Maa',
          _ => (m.name ?? '').split(' ').first,
        };
    const statuses = [
      ('All good', MemberTone.good),
      ('Refill due', MemberTone.warn),
      ('Physio Thu', MemberTone.neutral),
    ];
    final chips = <MemberChip>[
      for (var i = 0; i < members.length; i++)
        MemberChip(
          member: members[i],
          label: label(members[i]),
          status: statuses[i].$1,
          tone: statuses[i].$2,
        ),
    ];
    final telmisartan = Medication.fromJson(const {
      'id': 11,
      'familyMemberId': 2,
      'name': 'Telmisartan 40 mg',
      'form': 'tablet',
      'dose': '1 tablet',
      'withFood': 'after',
      'times': ['08:00'],
      'stockRemaining': 3,
      'refillAlertAt': 5,
      'active': true,
      'createdAt': '2026-10-01T08:00:00Z',
    });
    return HomeData(
      profile: profile,
      addressLine: 'Flat 302, 5th Block, Koramangala, Bengaluru',
      unread: UnreadCount.fromJson(const {'unread': 2}).unread,
      members: chips,
      refill: RefillDue(
        medicineName: telmisartan.name ?? 'Medicine',
        forLabel: 'Papa',
        daysLeft: telmisartan.stockRemaining ?? 0,
      ),
      swaraLine: 'Papa has 2 doses left today. I’ll remind him at 8 PM.',
      setupDone: 2,
      setupTotal: 4,
    );
  }
}

/// Avatar colours for the chips after the first one.
const memberAvatarPalette = <(Color, Color)>[
  (Color(0xFFDCE6F5), Color(0xFF193A65)),
  (Color(0xFFE3ECEB), Color(0xFF10243E)),
  (Color(0xFFE3E6F8), Color(0xFF193A65)),
  (Color(0xFFE6EEF6), Color(0xFF10243E)),
];
