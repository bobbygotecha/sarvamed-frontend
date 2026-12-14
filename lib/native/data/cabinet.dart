import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/data/api_exception.dart';
import '../../core/device/reminders.dart';
import '../../core/providers.dart';
import '../kit/pickers.dart' show clock;
import 'family.dart';

/// A medicine kept at home, with its expiry date.
class CabinetItem {
  const CabinetItem({required this.id, required this.name, required this.who, required this.expiry, this.from, this.memberId});

  final int id;

  /// Whose medicine (server id), when known.
  final int? memberId;
  final String name;

  /// "Maa", "You".
  final String who;

  /// The last day it's good (end of the month printed on the strip).
  final DateTime expiry;

  /// "Order #SM-471120".
  final String? from;

  int get daysLeft => DateTime(expiry.year, expiry.month, expiry.day).difference(_today()).inDays;
  bool get expired => daysLeft < 0;

  /// Within two months of expiring.
  bool get soon => !expired && daysLeft <= 60;

  Map<String, Object?> toJson() =>
      {'id': id, 'name': name, 'who': who, 'expiry': expiry.toIso8601String(), 'from': from, 'memberId': memberId};

  factory CabinetItem.fromJson(Map<String, dynamic> j) => CabinetItem(
        id: j['id'] as int,
        name: '${j['name']}',
        who: '${j['who']}',
        expiry: DateTime.parse('${j['expiry']}'),
        from: j['from'] as String?,
        memberId: (j['memberId'] as num?)?.toInt(),
      );

  /// From the server (`/cabinet`); [who] names the family member.
  factory CabinetItem.fromServer(Map<String, dynamic> j, String Function(int?) who) {
    final src = '${j['sourceOrderId'] ?? ''}';
    final mid = (j['familyMemberId'] as num?)?.toInt();
    return CabinetItem(
      id: (j['id'] as num).toInt(),
      name: '${j['name']}',
      who: who(mid),
      memberId: mid,
      expiry: DateTime.parse('${j['expiryDate']}'),
      from: src.isEmpty ? null : 'Order #${src.length > 12 ? src.substring(0, 8).toUpperCase() : src}',
    );
  }

  CabinetItem copyWith({DateTime? expiry}) =>
      CabinetItem(id: id, name: name, who: who, expiry: expiry ?? this.expiry, from: from, memberId: memberId);
}

DateTime _today() {
  final n = clock();
  return DateTime(n.year, n.month, n.day);
}

/// The last day of the month [months] from now: how strips print expiry.
DateTime _endOfMonth(int months) {
  final n = clock();
  return DateTime(n.year, n.month + months + 1, 0);
}

/// What came in delivered orders, until the person edits the list.
List<CabinetItem> sampleCabinet() => [
      CabinetItem(id: 1, name: 'Shelcal 500', who: 'Maa', expiry: _endOfMonth(1), from: 'Order #SM-471120'),
      CabinetItem(id: 2, name: 'Azithromycin 500 mg', who: 'You', expiry: _endOfMonth(-1), from: 'Order #SM-465002'),
      CabinetItem(id: 3, name: 'Telmisartan 40 mg', who: 'Papa', expiry: _endOfMonth(9), from: 'Order #SM-458731'),
      CabinetItem(id: 4, name: 'Metformin 500 mg', who: 'Papa', expiry: _endOfMonth(14), from: 'Order #SM-458731'),
      CabinetItem(id: 5, name: 'Pan 40', who: 'You', expiry: _endOfMonth(5), from: 'Order #SM-465002'),
    ];

/// The home medicine cabinet. On the live server it lives in `/cabinet`
/// (shared across the family's phones) with a copy on the phone for offline
/// use and reminders; with sample data, or while the server doesn't offer
/// the cabinet yet, it's kept on the phone only.
class CabinetNotifier extends Notifier<List<CabinetItem>> {
  /// The phone's copy: one for sample data, one for the live server.
  String get _key => _live ? 'cabinet_live' : 'cabinet';

  /// Null until asked; false when the server has no cabinet (yet).
  bool? _server;

  bool get _live => !ref.read(sampleModeProvider);

  @override
  List<CabinetItem> build() {
    final raw = ref.read(keyValueStoreProvider).getString(_key);
    final items = raw == null
        ? (_live ? <CabinetItem>[] : sampleCabinet())
        : [for (final e in jsonDecode(raw) as List) CabinetItem.fromJson(Map<String, dynamic>.from(e as Map))];
    _remind(items);
    if (_live) Future.microtask(refresh);
    return _sorted(items);
  }

  List<CabinetItem> _sorted(List<CabinetItem> l) => [...l]..sort((a, b) => a.expiry.compareTo(b.expiry));

  Future<void> _save(List<CabinetItem> l) async {
    state = _sorted(l);
    await ref.read(keyValueStoreProvider).setString(_key, jsonEncode([for (final i in l) i.toJson()]));
    _remind(l);
  }

  void _remind(List<CabinetItem> l) => Reminders.syncExpiry([
        for (final i in l) (id: i.id, name: i.name, who: i.who, expiry: i.expiry),
      ]);

  /// "Maa", "You" for a member id; "Family" for none.
  Future<String Function(int?)> _namer() async {
    List<Member> fam;
    try {
      fam = await ref.read(familyProvider.future);
    } catch (_) {
      fam = const [];
    }
    return (id) => fam.where((m) => m.id == id).firstOrNull?.short ?? 'Family';
  }

  Future<int?> _memberId(String who) async {
    try {
      final fam = await ref.read(familyProvider.future);
      return fam.where((m) => m.short == who).firstOrNull?.id;
    } catch (_) {
      return null;
    }
  }

  static String _day(DateTime d) =>
      '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

  /// Whether the server said it has no cabinet: then the phone keeps it.
  static bool _missing(Object e) => e is ApiException && (e.status == 404 || e.status == 405 || e.code == 'not_found');

  /// Loads the cabinet from the server. Items kept on the phone before the
  /// server had a cabinet are moved up once.
  Future<void> refresh() async {
    if (!_live || _server == false) return;
    final api = ref.read(apiClientProvider);
    try {
      var rows = await api.getItems('/cabinet');
      _server = true;
      final namer = await _namer();
      final local = state.where((i) => i.id < 0).toList();
      for (final i in local) {
        await api.send('POST', '/cabinet', body: {
          'name': i.name,
          if (i.memberId != null) 'familyMemberId': i.memberId,
          'expiryDate': _day(i.expiry),
        });
      }
      if (local.isNotEmpty) rows = await api.getItems('/cabinet');
      await _save([for (final r in rows) CabinetItem.fromServer(r, namer)]);
    } catch (e) {
      if (_missing(e)) _server = false;
      // Offline: the copy on the phone stands in.
    }
  }

  /// Items only on the phone get negative ids, so they're easy to move up later.
  int _localId() => state.fold<int>(0, (m, i) => i.id < m ? i.id : m) - 1;

  Future<void> add(String name, String who, DateTime expiry) async {
    if (_live && _server != false) {
      final mid = await _memberId(who);
      try {
        final r = await ref.read(apiClientProvider).send('POST', '/cabinet', body: {
          'name': name,
          if (mid != null) 'familyMemberId': mid,
          'expiryDate': _day(expiry),
        });
        _server = true;
        final namer = await _namer();
        await _save([...state, CabinetItem.fromServer(Map<String, dynamic>.from(r as Map), namer)]);
        return;
      } catch (e) {
        if (!_missing(e)) rethrow;
        _server = false;
      }
      await _save([...state, CabinetItem(id: _localId(), name: name, who: who, expiry: expiry, memberId: mid)]);
      return;
    }
    final id = state.fold<int>(0, (m, i) => i.id > m ? i.id : m) + 1;
    await _save([...state, CabinetItem(id: id, name: name, who: who, expiry: expiry)]);
  }

  Future<void> setExpiry(CabinetItem item, DateTime expiry) async {
    if (_live && _server == true && item.id > 0) {
      await ref.read(apiClientProvider).send('PATCH', '/cabinet/${item.id}', body: {'expiryDate': _day(expiry)});
    }
    await _save([for (final i in state) i.id == item.id ? i.copyWith(expiry: expiry) : i]);
  }

  /// Gone from the list at once (a swiped row must leave right away); put
  /// back if the server refuses.
  Future<void> remove(CabinetItem item) async {
    final before = state;
    state = [for (final i in state) if (i.id != item.id) i];
    if (_live && _server == true && item.id > 0) {
      try {
        await ref.read(apiClientProvider).send('DELETE', '/cabinet/${item.id}');
      } catch (e) {
        if (!(e is ApiException && e.status == 404)) {
          state = before;
          rethrow;
        }
      }
    }
    await _save([for (final i in before) if (i.id != item.id) i]);
  }
}

final cabinetProvider = NotifierProvider<CabinetNotifier, List<CabinetItem>>(CabinetNotifier.new);
