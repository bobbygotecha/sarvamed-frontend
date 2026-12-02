import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/device/reminders.dart';
import '../../core/providers.dart';
import '../kit/pickers.dart' show clock;

/// A medicine kept at home, with its expiry date.
class CabinetItem {
  const CabinetItem({required this.id, required this.name, required this.who, required this.expiry, this.from});

  final int id;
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

  Map<String, Object?> toJson() => {'id': id, 'name': name, 'who': who, 'expiry': expiry.toIso8601String(), 'from': from};

  factory CabinetItem.fromJson(Map<String, dynamic> j) => CabinetItem(
        id: j['id'] as int,
        name: '${j['name']}',
        who: '${j['who']}',
        expiry: DateTime.parse('${j['expiry']}'),
        from: j['from'] as String?,
      );

  CabinetItem copyWith({DateTime? expiry}) => CabinetItem(id: id, name: name, who: who, expiry: expiry ?? this.expiry, from: from);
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

/// The home medicine cabinet, kept on the phone.
class CabinetNotifier extends Notifier<List<CabinetItem>> {
  static const _key = 'cabinet';

  @override
  List<CabinetItem> build() {
    final raw = ref.read(keyValueStoreProvider).getString(_key);
    final items = raw == null
        ? sampleCabinet()
        : [for (final e in jsonDecode(raw) as List) CabinetItem.fromJson(Map<String, dynamic>.from(e as Map))];
    _remind(items);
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

  Future<void> add(String name, String who, DateTime expiry) async {
    final id = state.fold<int>(0, (m, i) => i.id > m ? i.id : m) + 1;
    await _save([...state, CabinetItem(id: id, name: name, who: who, expiry: expiry)]);
  }

  Future<void> setExpiry(CabinetItem item, DateTime expiry) =>
      _save([for (final i in state) i.id == item.id ? i.copyWith(expiry: expiry) : i]);

  Future<void> remove(CabinetItem item) => _save([for (final i in state) if (i.id != item.id) i]);
}

final cabinetProvider = NotifierProvider<CabinetNotifier, List<CabinetItem>>(CabinetNotifier.new);
