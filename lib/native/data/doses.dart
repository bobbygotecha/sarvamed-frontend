import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/device/reminders.dart';
import '../../core/i18n.dart';
import '../../core/providers.dart';

/// One scheduled dose today.
class Dose {
  Dose({
    required this.id,
    required this.memberId,
    required this.name,
    required this.amount,
    required this.food,
    required this.at,
    required this.status,
    this.actedAt,
    this.note,
  });

  final int id;
  final int memberId;
  final String name;
  final String amount; // "1 tablet"
  final String food; // before | after | empty | bedtime | any
  final DateTime at;
  final String? note;

  /// taken | skipped | snoozed | due | upcoming (due = the next one to take)
  String status;
  DateTime? actedAt;

  factory Dose.fromJson(Map<String, dynamic> j) => Dose(
        id: j['id'] as int,
        memberId: j['familyMemberId'] as int,
        name: '${j['name']}',
        amount: '${j['dose'] ?? '1 tablet'}',
        food: '${j['withFood'] ?? 'any'}',
        at: DateTime.parse('${j['scheduledAt']}').toLocal(),
        status: '${j['status']}' == 'pending' ? 'upcoming' : '${j['status']}',
        actedAt: DateTime.tryParse('${j['actedAt']}')?.toLocal(),
        note: j['note'] as String?,
      );

  String get time => fmtClock(at);
  String? get takenAt => actedAt == null ? null : fmtClock(actedAt!);

  String get _meal => at.hour < 11 ? 'breakfast' : (at.hour < 16 ? 'lunch' : 'dinner');

  /// "1 tablet after breakfast", "empty stomach", "1 capsule, once a week".
  String get how => switch (food) {
        'after' => '$amount after $_meal',
        'before' => '$amount before $_meal',
        'empty' => 'empty stomach',
        'bedtime' => '$amount at bedtime',
        _ => note == null ? amount : '$amount, $note',
      };

  /// "9:00 AM · 1 tablet after breakfast"
  String get when => '$time · $how';

  String get slot => at.hour < 12 ? 'MORNING' : (at.hour < 17 ? 'AFTERNOON' : (at.hour < 20 ? 'EVENING' : 'NIGHT'));
  bool get done => status == 'taken' || status == 'skipped';
}

String fmtClock(DateTime d) {
  final h = d.hour % 12 == 0 ? 12 : d.hour % 12;
  return '$h:${d.minute.toString().padLeft(2, '0')} ${d.hour < 12 ? 'AM' : 'PM'}';
}

/// Today's doses for the whole family. Marking one updates the screen at
/// once and then tells the server; if that fails the change is undone.
class DosesNotifier extends AutoDisposeAsyncNotifier<List<Dose>> {
  @override
  Future<List<Dose>> build() async {
    ref.watch(signedInProvider);
    final r = await ref.watch(apiClientProvider).getMap('/doses');
    final list = [for (final e in (r['doses'] as List? ?? const [])) Dose.fromJson(Map<String, dynamic>.from(e as Map))]
      ..sort((a, b) => a.at.compareTo(b.at));
    final names = {for (final m in (r['members'] as List? ?? const [])) (m as Map)['id']: '${m['name']}'.split(' ').first};
    _remind(list, names);
    return _withDue(list);
  }

  Map<Object?, String> _names = const {};

  /// Keeps the phone's local reminders in step with what is still to take.
  void _remind(List<Dose> list, [Map<Object?, String>? names]) {
    if (names != null) _names = names;
    Reminders.sync([
      for (final d in list)
        if (!d.done)
          ReminderDose(
            id: d.id,
            at: d.at,
            title: tr('Time for ${d.name}'),
            body: tr('${_names[d.memberId] == null ? '' : 'For ${_names[d.memberId]} · '}${d.how}'),
          ),
    ]);
  }

  /// The first dose not yet taken, per person, is the one that's due.
  static List<Dose> _withDue(List<Dose> list) {
    final seen = <int>{};
    for (final d in list) {
      if (d.status == 'due') d.status = 'upcoming';
    }
    for (final d in list) {
      if (!d.done && d.status != 'snoozed' && seen.add(d.memberId)) d.status = 'due';
    }
    return list;
  }

  /// [what] is taken, skipped or snooze.
  Future<void> act(Dose d, String what) async {
    final before = (d.status, d.actedAt);
    d.status = switch (what) { 'taken' => 'taken', 'skipped' => 'skipped', _ => 'snoozed' };
    d.actedAt = what == 'snooze' ? null : DateTime.now();
    state = AsyncData(_withDue([...state.requireValue]));
    _remind(state.requireValue);
    if (what == 'snooze') {
      Reminders.snooze(d.id, tr('Time for ${d.name}'), tr('${_names[d.memberId] == null ? '' : 'For ${_names[d.memberId]} · '}${d.how}'));
    } else {
      Reminders.cancelSnooze(d.id);
    }
    try {
      await ref.read(apiClientProvider).send('POST', '/doses/${d.id}/$what', body: what == 'snooze' ? {'minutes': 10} : const {});
    } catch (_) {
      d.status = before.$1;
      d.actedAt = before.$2;
      state = AsyncData(_withDue([...state.requireValue]));
      rethrow;
    }
  }
}

final dosesProvider = AsyncNotifierProvider.autoDispose<DosesNotifier, List<Dose>>(DosesNotifier.new);

/// Morning, Afternoon… as the dose screens title their groups.
String slotTitle(String slot) => slot[0] + slot.substring(1).toLowerCase();


/// One day of the current week for a person: 0 nothing scheduled,
/// 1 everything taken or skipped, 2 something missed.
class WeekDay {
  const WeekDay(this.day, this.state, this.missed);
  final DateTime day;
  final int state;
  final List<Dose> missed;
}

String _ymd(DateTime d) => '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

/// Monday to today for one person, from the server (`GET /doses?date=`).
/// Days still to come aren't asked for.
final weekDosesProvider = FutureProvider.autoDispose.family<List<WeekDay>, int>((ref, memberId) async {
  final api = ref.watch(apiClientProvider);
  final now = DateTime.now();
  final today = DateTime(now.year, now.month, now.day);
  final monday = today.subtract(Duration(days: today.weekday - 1));
  Future<WeekDay> one(int i) async {
    final day = monday.add(Duration(days: i));
    if (day.isAfter(today)) return WeekDay(day, 0, const []);
    try {
      final r = await api.getMap('/doses', query: {'date': _ymd(day), 'familyMemberId': '$memberId'});
      final doses = [for (final e in (r['doses'] as List? ?? const [])) Dose.fromJson(Map<String, dynamic>.from(e as Map))];
      if (doses.isEmpty) return WeekDay(day, 0, const []);
      // Earlier today still counts as to-come until the server calls it missed.
      final missed = [for (final d in doses) if (d.status == 'missed' || (!d.done && d.at.isBefore(now.subtract(const Duration(hours: 2))))) d];
      return WeekDay(day, missed.isEmpty ? 1 : 2, missed);
    } catch (_) {
      return WeekDay(day, 0, const []);
    }
  }

  return Future.wait([for (var i = 0; i < 7; i++) one(i)]);
});

/// The dose the missed-dose screen is about (set before opening it).
Dose? missedDoseFocus;
