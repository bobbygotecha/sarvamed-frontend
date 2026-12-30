import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/data/api_exception.dart';
import '../../core/providers.dart';
import '../kit/kit.dart' show confirm, tr;

/// Someone in the family, as the API sends them.
class Member {
  const Member({
    required this.id,
    required this.name,
    required this.relation,
    this.gender = 'other',
    this.dateOfBirth,
    this.bloodGroup = 'unknown',
    this.allergies = const [],
    this.conditions = const [],
    this.heightCm,
    this.weightKg,
    this.abhaLinked = false,
    this.mobile = '',
    this.email = '',
  });

  final int id;
  final String name;
  final String relation; // self | mother | father | spouse | child | grandparent | other
  final String gender;
  final DateTime? dateOfBirth;
  final String bloodGroup;
  final List<String> allergies;
  final List<String> conditions;
  final int? heightCm;
  final double? weightKg;
  final bool abhaLinked;
  final String mobile;
  final String email;

  factory Member.fromJson(Map<String, dynamic> j) => Member(
        id: j['id'] as int,
        name: '${j['name']}',
        relation: '${j['relation'] ?? 'other'}',
        gender: '${j['gender'] ?? 'other'}',
        dateOfBirth: DateTime.tryParse('${j['dateOfBirth']}'),
        bloodGroup: '${j['bloodGroup'] ?? 'unknown'}'.replaceAll('-', '−'),
        allergies: [for (final a in (j['allergies'] as List? ?? const [])) '$a'],
        conditions: [for (final c in (j['conditions'] as List? ?? const [])) '$c'],
        heightCm: (j['heightCm'] is num && (j['heightCm'] as num) > 0) ? (j['heightCm'] as num).round() : null,
        weightKg: (j['weightKg'] is num && (j['weightKg'] as num) > 0) ? (j['weightKg'] as num).toDouble() : null,
        abhaLinked: j['abha'] is Map && (j['abha'] as Map)['linked'] == true,
        mobile: '${j['mobile'] ?? ''}',
        email: '${j['email'] ?? ''}',
      );

  bool get isSelf => relation == 'self';
  String get firstName => name.split(' ').first;

  /// How the app speaks of them: "You", "Papa", "Maa" or a first name.
  String get short => switch (relation) { 'self' => 'You', 'father' => 'Papa', 'mother' => 'Maa', _ => firstName };

  int? get age {
    final d = dateOfBirth;
    if (d == null) return null;
    final now = DateTime.now();
    return now.year - d.year - ((now.month < d.month || (now.month == d.month && now.day < d.day)) ? 1 : 0);
  }
}

/// The signed-in person's profile.
class Me {
  const Me({required this.name, required this.mobile, this.email, this.dateOfBirth, this.gender, this.createdAt, this.pincode});
  final String name;
  final String mobile;
  final String? email;
  final DateTime? dateOfBirth;
  final String? gender;
  final DateTime? createdAt;
  final String? pincode;

  factory Me.fromJson(Map<String, dynamic> raw) {
    // The live server wraps the profile as {role, profile}; the contract sends it flat.
    final j = raw['profile'] is Map ? Map<String, dynamic>.from(raw['profile'] as Map) : raw;
    final p = j['personalDetails'] is Map ? Map<String, dynamic>.from(j['personalDetails'] as Map) : const <String, dynamic>{};
    return Me(
      name: '${p['name'] ?? ''}',
      mobile: '${j['mobile'] ?? ''}'.replaceAll(RegExp(r'^\+91'), ''),
      email: j['email'] as String?,
      dateOfBirth: DateTime.tryParse('${p['dateOfBirth']}'),
      gender: p['gender'] as String?,
      createdAt: DateTime.tryParse('${j['createdAt'] ?? raw['createdAt']}'),
      pincode: j['locationDetails'] is Map ? (j['locationDetails'] as Map)['pincode'] as String? : null,
    );
  }

  String get initials => name.trim().split(RegExp(r'\s+')).where((e) => e.isNotEmpty).take(2).map((e) => e[0].toUpperCase()).join();
  String get prettyMobile => mobile.length == 10 ? '+91 ${mobile.substring(0, 5)} ${mobile.substring(5)}' : mobile;
}

final meProvider = FutureProvider.autoDispose<Me>((ref) async {
  ref.watch(signedInProvider);
  return Me.fromJson(await ref.watch(apiClientProvider).getMap('/me'));
});

/// Family members, the account holder first.
final familyProvider = FutureProvider.autoDispose<List<Member>>((ref) async {
  ref.watch(signedInProvider);
  final rows = await ref.watch(apiClientProvider).getItems('/family-members');
  final list = [for (final r in rows) Member.fromJson(r)];
  list.sort((a, b) => (a.isSelf ? 0 : 1) - (b.isSelf ? 0 : 1));
  return list;
});

/// Updates the profile's personal details and refreshes it.
Future<void> updateMe(WidgetRef ref, Map<String, Object?> personalDetails) async {
  await ref.read(apiClientProvider).send('PATCH', '/me', body: {'personalDetails': personalDetails});
  ref.invalidate(meProvider);
}

/// Adds a family member and refreshes the family.
Future<Member> addMember(WidgetRef ref, Map<String, Object?> body) async {
  final r = await ref.read(apiClientProvider).send('POST', '/family-members', body: body);
  ref.invalidate(familyProvider);
  return Member.fromJson(Map<String, dynamic>.from(r as Map));
}

/// Whose profile the member page shows (set before opening it); null → you.
int? profileMemberId;

/// Health details kept for a member (`/family-members/{id}/health-profile`).
final healthProfileProvider = FutureProvider.autoDispose
    .family<Map<String, dynamic>, int>((ref, id) => ref.watch(apiClientProvider).getMap('/family-members/$id/health-profile'));

/// A member's consent switches (`/family-members/{id}/consent`).
final memberConsentProvider = FutureProvider.autoDispose
    .family<Map<String, dynamic>, int>((ref, id) => ref.watch(apiClientProvider).getMap('/family-members/$id/consent'));

/// Turns on a member's health-data permission (their records, health details, readings).
Future<void> allowHealthData(WidgetRef ref, int id) async {
  await ref.read(apiClientProvider).send('PUT', '/family-members/$id/consent', body: {'healthData': true});
  ref.invalidate(memberConsentProvider(id));
}

/// Runs [action]. When the server says this member's health data isn't allowed
/// yet, asks once whether you have their permission; on yes, turns it on and
/// runs [action] again. A no, or any other error, is thrown on.
Future<T> withHealthPermission<T>(BuildContext context, WidgetRef ref, int memberId, String name, Future<T> Function() action) async {
  try {
    return await action();
  } on ApiException catch (e) {
    if (e.code != 'member_consent_required' || !context.mounted) rethrow;
    final first = name.trim().split(' ').first;
    final yes = await confirm(
      context,
      tr('Keep {0}’s health details?').replaceAll('{0}', first),
      tr('Only with their permission. You can turn this off any time in their profile.'),
      ok: 'I have their permission',
    );
    if (!yes) rethrow;
    await allowHealthData(ref, memberId);
    return action();
  }
}

/// Linked ABHA health IDs, one per member at most (`GET /abha`).
final abhaLinksProvider = FutureProvider.autoDispose<List<Map<String, dynamic>>>(
    (ref) => ref.watch(apiClientProvider).getItems('/abha'));

/// The ABHA linked for a member, if any.
Map<String, dynamic>? abhaFor(List<Map<String, dynamic>>? links, int memberId) =>
    links?.where((l) => (l['familyMemberId'] as num?)?.toInt() == memberId && l['linked'] != false).firstOrNull;

/// The API's form of a blood group picked in the app: "B−" → "B-";
/// "Don’t know" or nothing → null.
String? apiBloodGroup(String? shown) {
  final b = shown?.replaceAll('−', '-').trim();
  return b != null && RegExp(r'^(A|B|AB|O)[+-]$').hasMatch(b) ? b : null;
}
