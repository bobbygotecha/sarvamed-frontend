import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import 'data/key_value_store.dart';

/// The app's language: 'en', 'hi' or 'gu'. Changing it rebuilds the app.
final ValueNotifier<String> appLang = ValueNotifier('en');

/// The strings of the chosen language (empty for English).
Map<String, String> _table = const {};

/// Entries with {0}, {1}… are templates for text built at runtime
/// ("{0} records for your family"); they are matched as patterns.
List<(RegExp, String)> _templates = const [];
final Map<String, String> _cache = {};

/// The languages the app is translated into, as (English name, code).
/// Each one but English has its strings in assets/i18n/<code>.json.
const languages = [
  ('English', 'en'),
  ('Hindi', 'hi'),
  ('Gujarati', 'gu'),
];

/// Loads the saved choice and its strings. Called once from `main`.
Future<void> loadLanguage(KeyValueStore store) => _use(store.getString('language') ?? 'en');

Future<void> setLanguage(KeyValueStore store, String code) async {
  await store.setString('language', code);
  await _use(code);
}

Future<void> _use(String code) async {
  if (!languages.any((l) => l.$2 == code)) code = 'en';
  var table = const <String, String>{};
  if (code != 'en') {
    try {
      // Decoded here rather than with loadString, which moves files over
      // 50 KB to a background isolate (and never finishes in widget tests).
      final bytes = await rootBundle.load('assets/i18n/$code.json');
      table = Map<String, String>.from(jsonDecode(utf8.decode(bytes.buffer.asUint8List(bytes.offsetInBytes, bytes.lengthInBytes))) as Map);
    } catch (_) {
      code = 'en';
    }
  }
  _table = table;
  _cache.clear();
  // Most specific first (the most fixed text), so "Consult in {0} min" is
  // tried before "{0} min".
  final keys = table.keys.where((k) => k.contains('{0}')).toList()..sort((a, b) => _fixed(b).compareTo(_fixed(a)));
  _templates = [
    for (final k in keys)
      (
        RegExp('^${RegExp.escape(k).replaceAllMapped(RegExp(r'\\\{(\d)\\\}'), (m) => '(?<g${m[1]}>.+?)')}\$', dotAll: true),
        table[k]!,
      ),
  ];
  appLang.value = code;
}

/// The text in the app's language. Keys are the English text itself, so
/// screens stay readable and untranslated text simply shows in English.
/// Medicine names are never translated.
/// [tr] for text that may be missing (labels, hints).
String? trn(String? en) => en == null ? null : tr(en);

String tr(String en) {
  if (appLang.value == 'en') return en;
  final exact = _table[en];
  if (exact != null) return exact;
  final cached = _cache[en];
  if (cached != null) return cached;
  // " · " separates independent parts ("Ordered · 18 Nov"): rules written
  // across a dot, or each part on its own, whichever leaves less English.
  if (en.contains(' · ')) {
    final split = en.split(' · ').map(tr).join(' · ');
    final r = _best(en, _templates.where((t) => t.$1.pattern.contains(' · ')));
    return _cache[en] = r != null && r.$2 <= _english(split) ? r.$1 : split;
  }
  return _cache[en] = _best(en, _templates)?.$1 ?? en;
}

/// Of the rules that fit, the one that leaves the fewest English letters
/// once its parts are translated (medicine names stay English in all of
/// them); on a tie, the more specific rule. With how much English is left.
(String, int)? _best(String en, Iterable<(RegExp, String)> rules) {
  (String, int)? best;
  for (final (re, hi) in rules) {
    final m = re.firstMatch(en);
    if (m == null) continue;
    var out = hi;
    var left = 0;
    for (final g in m.groupNames) {
      final t = tr(m.namedGroup(g)!);
      left += _english(t);
      out = out.replaceAll('{${g.substring(1)}}', t);
    }
    if (best == null || left < best.$2) best = (out, left);
    if (left == 0) break;
  }
  return best;
}

int _english(String s) => _letters.allMatches(s).length;

final _letters = RegExp('[A-Za-z]');

/// How much of a rule is fixed text.
int _fixed(String key) => key.replaceAll(RegExp(r'\{\d\}'), '').length;
