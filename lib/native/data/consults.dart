import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/providers.dart';
import 'format.dart';

/// A booked doctor consult (`/consultations`).
class Consult {
  const Consult({
    required this.id,
    required this.status,
    required this.doctorId,
    required this.doctorName,
    required this.specialty,
    required this.patientName,
    required this.mode,
    required this.startAt,
    required this.fee,
    this.reason = '',
    this.joinOpensAt,
    this.holdExpiresAt,
    this.summaryAvailable = false,
  });

  final String id;
  final String status; // pending_payment | booked | in_progress | completed | cancelled | no_show
  final int? doctorId;
  final String doctorName;
  final String specialty;
  final String patientName;
  final String mode; // video | audio
  final DateTime? startAt;
  final String fee;
  final String reason;
  final DateTime? joinOpensAt;
  final DateTime? holdExpiresAt;
  final bool summaryAvailable;

  factory Consult.fromJson(Map<String, dynamic> j) {
    final d = j['doctor'] is Map ? Map<String, dynamic>.from(j['doctor'] as Map) : const <String, dynamic>{};
    final sp = d['specialty'];
    final p = j['patient'] is Map ? Map<String, dynamic>.from(j['patient'] as Map) : const <String, dynamic>{};
    DateTime? at(Object? v) => DateTime.tryParse('${v ?? ''}')?.toLocal();
    return Consult(
      id: '${j['id']}',
      status: '${j['status'] ?? ''}',
      doctorId: (d['id'] as num?)?.toInt(),
      doctorName: '${d['name'] ?? ''}',
      specialty: sp is Map ? '${sp['name'] ?? ''}' : '${sp ?? ''}',
      patientName: '${p['name'] ?? j['patientName'] ?? ''}',
      mode: '${j['mode'] ?? 'video'}',
      startAt: at(j['startAt']),
      fee: rupees(j['fee'] ?? d['consultFee']),
      reason: '${j['symptoms'] ?? j['reason'] ?? ''}',
      joinOpensAt: at(j['joinOpensAt']),
      holdExpiresAt: at(j['holdExpiresAt']),
      summaryAvailable: j['summaryAvailable'] == true,
    );
  }

  bool get upcoming => const ['pending_payment', 'booked', 'in_progress'].contains(status);
  bool get canCancel => status == 'pending_payment' || status == 'booked';
  bool get canJoin =>
      status == 'in_progress' || (status == 'booked' && joinOpensAt != null && !DateTime.now().isBefore(joinOpensAt!));

  String get initials {
    final parts = doctorName.replaceFirst(RegExp(r'^Dr\.?\s*'), '').split(RegExp(r'\s+')).where((e) => e.isNotEmpty).toList();
    return parts.take(2).map((e) => e[0].toUpperCase()).join();
  }
}

final consultsProvider = FutureProvider.autoDispose<List<Consult>>((ref) async {
  final rows = await ref.watch(apiClientProvider).getItems('/consultations');
  final list = [for (final r in rows) Consult.fromJson(r)];
  list.sort((a, b) => (b.startAt ?? DateTime(0)).compareTo(a.startAt ?? DateTime(0)));
  return list;
});

/// What the doctor wrote after a consult (`/consultations/{id}/summary`).
final consultSummaryProvider = FutureProvider.autoDispose
    .family<Map<String, dynamic>, String>((ref, id) => ref.watch(apiClientProvider).getMap('/consultations/$id/summary'));
