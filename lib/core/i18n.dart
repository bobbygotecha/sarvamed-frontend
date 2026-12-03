import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import 'data/key_value_store.dart';

/// The app's language: 'en' or 'hi'. Changing it rebuilds the app.
final ValueNotifier<String> appLang = ValueNotifier('en');

Map<String, String> _hi = const {};

/// Entries with {0}, {1}… are templates for text built at runtime
/// ("{0} records for your family"); they are matched as patterns.
List<(RegExp, String)> _templates = const [];
final Map<String, String> _cache = {};

/// Languages people can pick, and which ones the app is translated into.
const languages = [
  ('English', 'en'),
  ('Hindi', 'hi'),
  ('Kannada', null),
  ('Tamil', null),
  ('Telugu', null),
  ('Marathi', null),
  ('Bengali', null),
];

/// Loads the saved choice and the Hindi strings. Called once from `main`.
Future<void> loadLanguage(KeyValueStore store) async {
  try {
    // Decoded here rather than with loadString, which moves files over 50 KB
    // to a background isolate (and never finishes inside widget tests).
    final bytes = await rootBundle.load('assets/i18n/hi.json');
    _hi = Map<String, String>.from(jsonDecode(utf8.decode(bytes.buffer.asUint8List(bytes.offsetInBytes, bytes.lengthInBytes))) as Map);
  } catch (_) {
    _hi = const {};
  }
  _cache.clear();
  // Most specific first (the most fixed text), so "Consult in {0} min" is
  // tried before "{0} min".
  final keys = _hi.keys.where((k) => k.contains('{0}')).toList()
    ..sort((a, b) => _fixed(b).compareTo(_fixed(a)));
  _templates = [
    for (final k in keys)
      (
        RegExp('^${RegExp.escape(k).replaceAllMapped(RegExp(r'\\\{(\d)\\\}'), (m) => '(?<g${m[1]}>.+?)')}\$', dotAll: true),
        _hi[k]!,
      ),
  ];
  appLang.value = store.getString('language') ?? 'en';
}

Future<void> setLanguage(KeyValueStore store, String code) async {
  await store.setString('language', code);
  appLang.value = code;
}

/// The text in the app's language. Keys are the English text itself, so
/// screens stay readable and untranslated text simply shows in English.
/// Medicine names are never translated.
/// [tr] for text that may be missing (labels, hints).
String? trn(String? en) => en == null ? null : tr(en);

String tr(String en) {
  if (appLang.value != 'hi') return en;
  final exact = _hi[en];
  if (exact != null) return exact;
  final cached = _cache[en];
  if (cached != null) return cached;
  // " · " separates independent parts ("Ordered · 18 Nov"): only rules
  // written across a dot apply; without one, each part on its own.
  if (en.contains(' · ')) {
    final r = _apply(en, _templates.where((t) => t.$1.pattern.contains(' · ')));
    return _cache[en] = r?.$1 ?? en.split(' · ').map(tr).join(' · ');
  }
  final r = _apply(en, _templates);
  return _cache[en] = r?.$1 ?? en;
}

/// The first rule whose filled-in parts all translate ("Papa" → "पापा"),
/// with true; failing that, the most specific rule that fits, with false.
(String, bool)? _apply(String en, Iterable<(RegExp, String)> rules) {
  String? first;
  for (final (re, hi) in rules) {
    final m = re.firstMatch(en);
    if (m == null) continue;
    var out = hi;
    var whole = true;
    for (final g in m.groupNames) {
      final part = m.namedGroup(g)!;
      final t = tr(part);
      if (t == part && _latin.hasMatch(part)) whole = false;
      out = out.replaceAll('{${g.substring(1)}}', t);
    }
    if (whole) return (out, true);
    first ??= out;
  }
  return first == null ? null : (first, false);
}

final _latin = RegExp('[A-Za-z]{2}');

/// How much of a rule is fixed text.
int _fixed(String key) => key.replaceAll(RegExp(r'\{\d\}'), '').length;
