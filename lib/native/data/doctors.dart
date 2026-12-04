import 'package:flutter/painting.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../core/providers.dart';
import '../kit/tokens.dart';
import 'format.dart' as f;

/// A doctor people can consult, as the API sends them.
class Doctor {
  const Doctor({
    required this.id,
    required this.name,
    required this.gender,
    required this.specialty,
    required this.qualification,
    required this.years,
    required this.rating,
    required this.ratingCount,
    required this.fee,
    this.mrp,
    required this.online,
    required this.nextSlot,
    required this.languages,
    required this.about,
    required this.registration,
    this.consults = 0,
  });

  final int id;
  final String name;
  final String gender;
  final String specialty;
  final String qualification;
  final int years;
  final double rating;
  final int ratingCount;
  final double fee;
  final double? mrp;
  final bool online;
  final DateTime nextSlot;
  final List<String> languages;
  final String about;
  final String registration;
  final int consults;

  factory Doctor.fromJson(Map<String, dynamic> j) {
    final spec = j['specialty'];
    return Doctor(
      id: j['id'] as int,
      name: '${j['name']}',
      gender: '${j['gender'] ?? ''}',
      specialty: spec is Map ? '${spec['name']}' : '${spec ?? ''}',
      qualification: (j['qualifications'] as List? ?? const []).join(', '),
      years: (j['experienceYears'] as num?)?.toInt() ?? 0,
      rating: (j['rating'] as num?)?.toDouble() ?? 0,
      ratingCount: (j['ratingCount'] as num?)?.toInt() ?? 0,
      fee: double.tryParse('${j['consultFee']}') ?? 0,
      mrp: double.tryParse('${j['mrp']}'),
      online: j['isOnline'] == true,
      nextSlot: DateTime.tryParse('${j['nextSlotAt']}')?.toLocal() ?? DateTime.now(),
      languages: [for (final l in (j['languages'] as List? ?? const [])) '$l'],
      about: '${j['about'] ?? ''}',
      registration: '${j['registrationNo'] ?? ''}',
      consults: (j['consultCount'] as num?)?.toInt() ?? 0,
    );
  }

  String get initials => f.initials(name.replaceFirst('Dr. ', ''));
  bool get female => gender == 'female';
  double get audioFee => fee - 50;

  /// "MD, General Medicine · 14 yrs"
  String get line => '$specialty · $years yrs';
  String get ratingText => rating.toStringAsFixed(1);
  String get ratingCountText => NumberFormat.decimalPattern('en_IN').format(ratingCount);
  String get consultsText => consults >= 1000 ? '${consults ~/ 1000}k+' : '$consults';

  /// "Available now", "Next in 20 min", "Next 6:30 PM"
  String get availability {
    if (online) return 'Available now';
    final mins = nextSlot.difference(DateTime.now()).inMinutes;
    if (mins > 0 && mins <= 45) return 'Next in $mins min';
    return 'Next ${DateFormat('h:mm a').format(nextSlot)}';
  }

  /// Each doctor gets a steady, gentle avatar colour.
  LinearGradient get avatar {
    const palettes = [
      [kSky, Color(0xFFB9CBE6)],
      [kTealTint, kTeal],
      [Color(0xFFF6EEF8), Color(0xFFDCC6E4)],
      [kAmberTint, Color(0xFFEFD3B0)],
      [kGreenTint, Color(0xFFBFDCCB)],
    ];
    return LinearGradient(begin: const Alignment(-0.5, -1), end: const Alignment(0.5, 1), colors: palettes[(id - 1) % palettes.length]);
  }
}

/// A time a doctor can take a consult.
class Slot {
  const Slot(this.id, this.at);
  final String id;
  final DateTime at;

  String label(bool first, bool online) {
    if (first && online) return 'Now · joins in ~${at.difference(DateTime.now()).inMinutes.clamp(1, 15)} min';
    final now = DateTime.now();
    bool same(DateTime a, DateTime b) => a.year == b.year && a.month == b.month && a.day == b.day;
    final day = same(at, now) ? 'Today' : (same(at, now.add(const Duration(days: 1))) ? 'Tomorrow' : DateFormat('EEE d MMM').format(at));
    return '$day, ${DateFormat('h:mm a').format(at)}';
  }
}

/// The doctor a screen is about (set when one is tapped).
int selectedDoctorId = 1;

/// The consult just booked, for the confirmation screen.
Map<String, dynamic>? lastConsult;

final doctorsProvider = FutureProvider.autoDispose<List<Doctor>>((ref) async {
  final rows = await ref.watch(apiClientProvider).getItems('/doctors');
  return [for (final r in rows) Doctor.fromJson(r)];
});

final doctorProvider = FutureProvider.autoDispose
    .family<Doctor, int>((ref, id) async => Doctor.fromJson(await ref.watch(apiClientProvider).getMap('/doctors/$id')));

final slotsProvider = FutureProvider.autoDispose.family<List<Slot>, int>((ref, id) async {
  final rows = await ref.watch(apiClientProvider).getItems('/doctors/$id/slots');
  return [for (final r in rows) Slot('${r['slotId']}', DateTime.parse('${r['startAt']}').toLocal())];
});

/// Books (and, with the sample server, pays for) a consult.
Future<Map<String, dynamic>> bookConsult(WidgetRef ref,
    {required Doctor doctor, required int memberId, required bool video, required Slot? slot, String? symptoms}) async {
  final r = Map<String, dynamic>.from(await ref.read(apiClientProvider).send('POST', '/consultations', body: {
    'doctorId': doctor.id,
    'familyMemberId': memberId,
    'mode': video ? 'video' : 'audio',
    if (slot != null) 'slotId': slot.id,
    if (slot != null) 'startAt': slot.at.toUtc().toIso8601String(),
    if (symptoms != null && symptoms.trim().isNotEmpty) 'symptoms': symptoms.trim(),
  }) as Map);
  lastConsult = r;
  return r;
}

/// Specialty names from the server (`GET /specialties`), most doctors first.
final specialtiesProvider = FutureProvider.autoDispose<List<String>>((ref) async {
  final rows = await ref.watch(apiClientProvider).getItems('/specialties');
  rows.sort((a, b) => ((b['doctorCount'] as num?) ?? 0).compareTo((a['doctorCount'] as num?) ?? 0));
  return [for (final r in rows) '${r['name']}'];
});
