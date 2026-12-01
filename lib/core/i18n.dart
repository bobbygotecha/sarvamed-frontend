import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import 'data/key_value_store.dart';

/// The app's language: 'en' or 'hi'. Changing it rebuilds the app.
final ValueNotifier<String> appLang = ValueNotifier('en');

Map<String, String> _hi = const {};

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
    _hi = Map<String, String>.from(jsonDecode(await rootBundle.loadString('assets/i18n/hi.json')) as Map);
  } catch (_) {
    _hi = const {};
  }
  appLang.value = store.getString('language') ?? 'en';
}

Future<void> setLanguage(KeyValueStore store, String code) async {
  await store.setString('language', code);
  appLang.value = code;
}

/// The text in the app's language. Keys are the English text itself, so
/// screens stay readable and untranslated text simply shows in English.
/// Medicine names are never translated.
String tr(String en) => appLang.value == 'hi' ? (_hi[en] ?? en) : en;
