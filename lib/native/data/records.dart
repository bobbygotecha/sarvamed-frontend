import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../core/providers.dart';

enum RecordKind { prescription, report, insight, other }

/// A health record (prescription, lab report…) as the Records tab shows it.
class HealthRecord {
  const HealthRecord({
    required this.id,
    required this.memberId,
    required this.kind,
    required this.title,
    required this.summary,
    required this.date,
    required this.source,
    this.flagged = 0,
    this.hasResults = false,
    this.validUntil,
    this.orderId,
    this.orderStatus,
    this.analysisStatus,
    this.labName,
  });

  /// The server's id: a uuid on the live server, a number in the sample.
  final String id;
  final int memberId;
  final RecordKind kind;
  final String title;
  final String summary;
  final DateTime date;
  final String source;
  final int flagged;
  final bool hasResults;
  final DateTime? validUntil;

  /// Set when the record is an order's prescription: its pages are the
  /// order's (`GET /orders/{orderId}/prescription-files`).
  final String? orderId;

  /// That order's status, when the server sends it (`rejected`, ...).
  final String? orderStatus;

  /// How reading a lab report went: pending | done | unclear |
  /// not_lab_report | failed, or null when it hasn't been read.
  final String? analysisStatus;

  /// The lab that made the report, when it was read off it.
  final String? labName;

  /// A lab report the server couldn't read well enough: it can try again.
  bool get canReadAgain => kind == RecordKind.report && (analysisStatus == 'failed' || analysisStatus == 'unclear');

  factory HealthRecord.fromJson(Map<String, dynamic> j) {
    final type = '${j['type']}';
    final kind = switch (type) { 'prescription' => RecordKind.prescription, 'lab_report' => RecordKind.report, _ => RecordKind.other };
    final source = '${j['source'] ?? 'upload'}';
    final orderStatus = _str(j['orderStatus']);
    return HealthRecord(
      id: '${j['id']}',
      memberId: (j['familyMemberId'] as int?) ?? 0,
      kind: kind,
      title: '${j['title']}',
      summary: orderStatus == 'rejected' ? 'Not accepted by pharmacy' : '${j['summary'] ?? j['labName'] ?? _typeLabel(type) ?? _sourceLabel(source)}',
      date: DateTime.tryParse('${j['recordDate']}') ?? DateTime.now(),
      source: source,
      flagged: (j['flaggedCount'] as int?) ?? 0,
      hasResults: j['hasResults'] == true,
      validUntil: DateTime.tryParse('${j['validUntil']}'),
      orderId: _str(j['orderId']),
      orderStatus: orderStatus,
      analysisStatus: _str(j['analysisStatus']),
      labName: _str(j['labName']),
    );
  }

  static String? _str(Object? v) => v is String && v.isNotEmpty ? v : null;

  static String? _typeLabel(String t) => switch (t) {
        'scan' => 'Scan or X-ray',
        'discharge' => 'Discharge summary',
        _ => null,
      };

  static String _sourceLabel(String s) => switch (s) {
        'lab' => 'Lab report',
        'consultation' => 'From a consult',
        'abha' => 'From ABHA',
        'order' => 'From an order',
        _ => 'Uploaded',
      };

  /// The insights view of a lab report that has structured results.
  HealthRecord asInsight() => HealthRecord(
        id: id,
        memberId: memberId,
        kind: RecordKind.insight,
        title: title,
        summary: flagged == 0 ? 'Insights · all normal' : 'Insights · $flagged to look at',
        date: date,
        source: source,
        flagged: flagged,
        hasResults: true,
        orderId: orderId,
        orderStatus: orderStatus,
        analysisStatus: analysisStatus,
        labName: labName,
      );

  /// The pharmacy turned the prescription down. It stays in Records all
  /// the same: it is still the family's document.
  bool get notAccepted => orderStatus == 'rejected';

  bool get expired => validUntil != null && validUntil!.isBefore(DateTime.now());

  /// The small status pill: text and tone (0 good, 1 attention, 2 neutral).
  (String, int) get badge => switch (kind) {
        RecordKind.prescription => notAccepted ? ('Not accepted', 1) : (expired ? ('Expired', 2) : ('Valid', 0)),
        RecordKind.report || RecordKind.insight => !hasResults ? ('Report', 2) : (flagged > 0 ? ('$flagged flagged', 1) : ('Normal', 0)),
        RecordKind.other => ('Saved', 2),
      };

  String get shortDate => DateFormat('dd MMM').format(date);
  String get month => DateFormat('MMMM yyyy').format(date).toUpperCase();

  /// Where tapping it goes.
  String get screen => switch (kind) {
        RecordKind.prescription => source == 'consultation' && !expired ? 'DocSummary' : 'RecordViewer',
        // A lab report with readings opens its analysis; one without (a photo or PDF) opens the file.
        RecordKind.report || RecordKind.insight => hasResults || kind == RecordKind.insight ? 'Analysis' : 'RecordViewer',
        RecordKind.other => 'RecordViewer',
      };
}

/// The record the viewer shows (set before opening it).
HealthRecord? viewedRecord;

/// All records, newest first.
final recordsProvider = FutureProvider.autoDispose<List<HealthRecord>>((ref) async {
  // The server pages at 50: read them all (a family's records can run long).
  final api = ref.watch(apiClientProvider);
  final rows = <Map<String, dynamic>>[];
  for (var page = 1; page <= 20; page++) {
    final got = await api.getItems('/records', query: {'page': page, 'pageSize': 50});
    rows.addAll(got);
    if (got.length < 50) break;
  }
  return [for (final r in rows) HealthRecord.fromJson(r)]..sort((a, b) => b.date.compareTo(a.date));
});
