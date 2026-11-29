import 'package:flutter/painting.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/models/api_models.dart';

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

final homeRepositoryProvider = Provider<HomeRepository>((ref) => FakeHomeRepository());

final homeDataProvider = FutureProvider.autoDispose<HomeData>(
  (ref) => ref.watch(homeRepositoryProvider).load(),
);

/// Dummy data shaped exactly like the API responses.
class FakeHomeRepository implements HomeRepository {
  FakeHomeRepository({this.delay = const Duration(milliseconds: 700)});

  final Duration delay;

  static const _members = <Map<String, Object?>>[
    {
      'id': 1, 'name': 'Ananya Sharma', 'relation': 'self', 'gender': 'female',
      'dateOfBirth': '1994-08-12', 'age': 32, 'isMinor': false, 'avatarColor': '#193A65',
    },
    {
      'id': 2, 'name': 'Ramesh Sharma', 'relation': 'father', 'gender': 'male',
      'dateOfBirth': '1958-03-02', 'age': 68, 'isMinor': false, 'avatarColor': '#DCE6F5',
    },
    {
      'id': 3, 'name': 'Sunita Sharma', 'relation': 'mother', 'gender': 'female',
      'dateOfBirth': '1961-11-21', 'age': 65, 'isMinor': false, 'avatarColor': '#E3ECEB',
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
      'id': 11, 'familyMemberId': 2, 'name': 'Telmisartan 40 mg', 'form': 'tablet',
      'dose': '1 tablet', 'withFood': 'after', 'times': ['08:00'], 'stockRemaining': 3,
      'refillAlertAt': 5, 'active': true, 'createdAt': '2026-10-01T08:00:00Z',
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
