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
  _templates = [
    for (final e in _hi.entries)
      if (e.key.contains('{0}'))
        (
          RegExp('^${RegExp.escape(e.key).replaceAllMapped(RegExp(r'\\\{(\d)\\\}'), (m) => '(?<g${m[1]}>.+?)')}\$'),
          e.value,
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
String tr(String en) {
  if (appLang.value != 'hi') return en;
  final exact = _hi[en];
  if (exact != null) return exact;
  final cached = _cache[en];
  if (cached != null) return cached;
  var result = en;
  for (final (re, hi) in _templates) {
    final m = re.firstMatch(en);
    if (m == null) continue;
    result = hi;
    for (final g in m.groupNames) {
      // The filled-in parts are translated too ("Papa" → "पापा").
      result = result.replaceAll('{${g.substring(1)}}', tr(m.namedGroup(g)!));
    }
    break;
  }
  return _cache[en] = result;
}
