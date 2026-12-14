import 'dart:io' show Platform;

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import 'media.dart';

const _ch = MethodChannel('uikit_tab_bar/dialogs');

/// Apple's document scanner (iOS): finds the page's edges, flattens and
/// cleans it, and takes several pages in a row.
///
/// Returns the pages, an empty list when the person cancelled, or null when
/// the scanner isn't available (Android, tests, an old phone); callers then
/// open the app's own camera.
Future<List<PickedPage>?> scanDocuments({int max = 10}) async {
  if (kIsWeb || !Platform.isIOS || Platform.environment.containsKey('FLUTTER_TEST')) return null;
  if (const bool.fromEnvironment('SARVAMED_NO_SCANNER')) return null;
  try {
    final r = await _ch.invokeMethod<List<Object?>>('scan', {'max': max});
    if (r == null) return null;
    return [
      for (final p in r.cast<Map<Object?, Object?>>())
        PickedPage(path: '${p['path']}', mime: 'image/jpeg', size: (p['size'] as num?)?.toInt() ?? 0),
    ];
  } catch (_) {
    return null;
  }
}
