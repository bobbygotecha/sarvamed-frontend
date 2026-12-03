import 'dart:io';

import 'package:flutter/services.dart';

/// Loads the app's real fonts so screens lay out as on a phone (tests use a
/// wide placeholder font by default, which overflows designed layouts).
Future<void> loadAppFonts() async {
  Future<void> font(String family, List<String> files) async {
    final loader = FontLoader(family);
    for (final f in files) {
      loader.addFont(Future.value(ByteData.sublistView(File(f).readAsBytesSync())));
    }
    await loader.load();
  }

  await font('PlusJakartaSans', [
    for (final w in [400, 500, 600, 700, 800]) 'assets/fonts/PlusJakartaSans-$w.ttf'
  ]);
  await font('NotoSansDevanagari', [
    for (final w in [400, 500, 600, 700, 800]) 'assets/fonts/NotoSansDevanagari-$w.ttf'
  ]);
  await font('NotoSansGujarati', [
    for (final w in [400, 500, 600, 700, 800]) 'assets/fonts/NotoSansGujarati-$w.ttf'
  ]);
  await font('Caveat', ['assets/fonts/Caveat-Regular.ttf', 'assets/fonts/Caveat-Bold.ttf']);
  final root = Platform.environment['FLUTTER_ROOT'];
  final icons = File('$root/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf');
  if (root != null && icons.existsSync()) await font('MaterialIcons', [icons.path]);
}
