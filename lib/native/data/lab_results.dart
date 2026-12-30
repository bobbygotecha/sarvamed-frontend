import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/api/api_client.dart';
import '../../core/i18n.dart';
import '../../core/providers.dart';
import 'family.dart';
import 'session.dart';

/// How the server's reading of a lab report went: `pending`, `done`,
/// `unclear`, `not_lab_report`, `failed`, or null (never read).
typedef AnalysisStatus = String?;

/// The lab report(s) the Reading screen waits for (set before opening it).
/// A report saved as several pages is several records.
List<String> analysingRecordIds = const [];

/// Whose report it is, and what it's called, for the Reading screen.
String analysingTitle = '';
String analysingWho = '';

/// True when the Reading screen should ask the server to read the report
/// again ("Try reading again", "Analyse with Swara") rather than wait for
/// the reading that starts by itself after an upload.
bool analysingForce = false;

/// What Save to Records starts with when opened to add a lab report
/// (the empty Health insights screen); read once and cleared.
String? addRecordStartKind;
int? addRecordStartMember;

/// Time between looks at a report being read; tests make it short.
Duration analysisPollDelay = const Duration(milliseconds: 2500);

/// How long the Reading screen waits before saying "We'll let you know
/// when it's ready"; tests make it short.
Duration analysisWaitLimit = const Duration(seconds: 15);

/// How many times the Reading screen looks before asking the server itself.
const analysisPolls = 6;

/// One record's reading status (`GET /records/{id}`).
Future<AnalysisStatus> recordAnalysisStatus(ApiClient api, String id) async {
  final r = await api.getMap('/records/$id');
  if (r['hasResults'] == true && r['analysisStatus'] == null) return 'done';
  final s = r['analysisStatus'];
  return s is String && s.isNotEmpty ? s : null;
}

/// Asks the server to read the report now (`POST /records/{id}/analyse`).
Future<AnalysisStatus> analyseRecord(ApiClient api, String id) async {
  final r = await api.send('POST', '/records/$id/analyse');
  final s = r is Map ? r['status'] : null;
  return s is String && s.isNotEmpty ? s : 'failed';
}

/// Of several pages' outcomes, the one to show: any page read is a report read.
AnalysisStatus bestStatus(Iterable<AnalysisStatus> all) {
  for (final s in const ['done', 'pending', 'unclear', 'not_lab_report', 'failed']) {
    if (all.contains(s)) return s;
  }
  return null;
}

/// Waits for the server's reading of [ids], looking a few times; when it
/// never started (or [force]), asks for it. Returns the outcome; `pending`
/// when it is still being read after a while.
Future<AnalysisStatus> readReport(ApiClient api, List<String> ids, {bool force = false, bool Function()? cancelled}) async {
  if (ids.isEmpty) return 'failed';
  if (force) {
    final got = bestStatus([for (final id in ids) await analyseRecord(api, id)]);
    // A failed re-read keeps the earlier reading: say so and show it.
    if (got == 'failed' || got == 'unclear') {
      try {
        if (bestStatus([for (final id in ids) await recordAnalysisStatus(api, id)]) == 'done') return 'kept_earlier';
      } catch (_) {}
    }
    return got;
  }
  AnalysisStatus last;
  for (var i = 0; i < analysisPolls; i++) {
    if (cancelled?.call() ?? false) return null;
    last = bestStatus([for (final id in ids) await recordAnalysisStatus(api, id)]);
    if (last != null && last != 'pending') return last;
    // Never started: no use waiting, ask for it.
    if (last == null && i > 0) break;
    await Future<void>.delayed(analysisPollDelay);
  }
  if (cancelled?.call() ?? false) return null;
  // Still being read: say so rather than start a second reading.
  if (last == 'pending') return 'pending';
  return bestStatus([for (final id in ids) await analyseRecord(api, id)]);
}

/// One row of `GET /records/compare`.
class CompareRow {
  const CompareRow({
    required this.name,
    required this.unit,
    this.aValue,
    this.bValue,
    this.change,
    this.flagA,
    this.flagB,
    this.better,
  });

  final String name;
  final String unit;
  final String? aValue;
  final String? bValue;
  final String? change;
  final String? flagA;
  final String? flagB;

  /// true better, false worse, null: no call either way (no arrow).
  final bool? better;

  static String? _v(Object? v) {
    if (v == null) return null;
    if (v is num) return v % 1 == 0 ? '${v.toInt()}' : '$v';
    final s = '$v';
    return s.isEmpty ? null : s;
  }

  factory CompareRow.fromJson(Map<String, dynamic> j) {
    final ch = j['change'];
    String? change;
    if (ch is num) {
      change = '${ch > 0 ? '+' : ''}${_v(ch)}';
    } else {
      change = _v(ch);
    }
    final b = j['better'];
    return CompareRow(
      name: '${j['name'] ?? j['kind'] ?? ''}',
      unit: '${j['unit'] ?? ''}',
      aValue: _v(j['aValue']) ?? _v(j['aText']),
      bValue: _v(j['bValue']) ?? _v(j['bText']),
      change: change,
      flagA: j['flagA'] as String?,
      flagB: j['flagB'] as String?,
      better: b is bool ? b : null,
    );
  }
}

/// One side of a comparison: which report it is.
class CompareSide {
  const CompareSide({required this.recordId, required this.title, this.labName, this.date});
  final String recordId;
  final String title;
  final String? labName;
  final DateTime? date;

  static CompareSide fromJson(Object? raw) {
    final j = raw is Map ? Map<String, dynamic>.from(raw) : const <String, dynamic>{};
    final lab = j['labName'];
    return CompareSide(
      recordId: '${j['recordId'] ?? ''}',
      title: '${j['title'] ?? ''}',
      labName: lab is String && lab.isNotEmpty ? lab : null,
      date: DateTime.tryParse('${j['date'] ?? ''}'),
    );
  }
}

class CompareResult {
  const CompareResult(this.a, this.b, this.rows);
  final CompareSide a;
  final CompareSide b;
  final List<CompareRow> rows;
}

/// Two lab reports side by side (`GET /records/compare?a=&b=`), older first.
final compareProvider = FutureProvider.autoDispose.family<CompareResult, (String, String)>((ref, p) async {
  final r = await ref.watch(apiClientProvider).getMap('/records/compare', query: {'a': p.$1, 'b': p.$2});
  return CompareResult(
    CompareSide.fromJson(r['a']),
    CompareSide.fromJson(r['b']),
    [for (final e in (r['rows'] as List? ?? const [])) if (e is Map) CompareRow.fromJson(Map<String, dynamic>.from(e))],
  );
});

/// A flag from a member's insights, for the Home card.
class HomeFlag {
  const HomeFlag({required this.memberId, required this.who, required this.title, required this.severity});
  final int memberId;
  final String who;
  final String title;
  final String severity;

  int get rank => switch (severity) { 'alert' || 'high' || 'critical' => 0, 'watch' || 'warning' || 'medium' => 1, _ => 2 };
}

/// The family's latest flags from their insights, most serious first.
/// Members whose health data isn't allowed, or whose insights fail, are
/// left out; nothing at all gives an empty list (the card hides).
final homeFlagsProvider = FutureProvider.autoDispose<List<HomeFlag>>((ref) async {
  final api = ref.watch(apiClientProvider);
  final family = await ref.watch(familyProvider.future);
  final out = <HomeFlag>[];
  for (final m in family) {
    try {
      final ins = await api.getMap('/family-members/${m.id}/insights', query: {'lang': appLang.value});
      for (final e in (ins['insights'] as List? ?? const [])) {
        if (e is! Map) continue;
        final sev = '${e['severity'] ?? ''}';
        final title = '${e['title'] ?? ''}';
        if (title.isEmpty || const {'info', 'normal', 'good', 'ok', 'low'}.contains(sev)) continue;
        out.add(HomeFlag(memberId: m.id, who: memberName({'relation': m.relation, 'name': m.name}), title: title, severity: sev));
      }
    } catch (_) {
      // Not allowed, or not there: this member has nothing to show.
    }
  }
  out.sort((a, b) => a.rank.compareTo(b.rank));
  return out;
});
