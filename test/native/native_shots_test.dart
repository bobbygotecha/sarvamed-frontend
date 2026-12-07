import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sarvamed/core/data/key_value_store.dart';
import 'package:sarvamed/core/i18n.dart';
import 'package:sarvamed/features/shell/main_shell.dart';
import 'package:sarvamed/native/kit/nav_bar.dart';
import 'package:sarvamed/native/registry.dart';

/// PNGs of every native screen: at the canvas size (to compare with the
/// design) and as a phone shows it. Runs only when SHOTS=1.
Future<void> _font(String family, List<String> files) async {
  final loader = FontLoader(family);
  for (final f in files) {
    loader.addFont(Future.value(ByteData.sublistView(File(f).readAsBytesSync())));
  }
  await loader.load();
}

void main() {
  final enabled = Platform.environment['SHOTS'] == '1';
  testWidgets('native screen shots', skip: !enabled, (tester) async {
    await loadLanguage(InMemoryStore());
    // real soft shadows, as on a phone (tests draw them hard by default)
    debugDisableShadows = false;
    addTearDown(() => debugDisableShadows = true);
    await _font('PlusJakartaSans', [
      for (final w in [400, 500, 600, 700, 800]) 'assets/fonts/PlusJakartaSans-$w.ttf'
    ]);
    await _font('NotoSansDevanagari', [
      for (final w in [400, 500, 600, 700, 800]) 'assets/fonts/NotoSansDevanagari-$w.ttf'
    ]);
    await _font('NotoSansGujarati', [
      for (final w in [400, 500, 600, 700, 800]) 'assets/fonts/NotoSansGujarati-$w.ttf'
    ]);
    await (FontLoader('packages/cupertino_icons/CupertinoIcons')
          ..addFont(rootBundle.load('packages/cupertino_icons/assets/CupertinoIcons.ttf')))
        .load();
    await _font('Caveat', ['assets/fonts/Caveat-Regular.ttf', 'assets/fonts/Caveat-Bold.ttf']);
    await _font('MaterialIcons', ['${Platform.environment['FLUTTER_ROOT']}/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf']);
    // Collect layout errors per screen, with where they come from.
    // Turned into text straight away: describing an error later walks
    // widgets that may be gone by then.
    final errors = <(String, String)>[];
    final prev = FlutterError.onError;
    FlutterError.onError = (d) => errors.add((d.exceptionAsString().split('\n').first, d.toString()));
    addTearDown(() => FlutterError.onError = prev);
    const tabs = ['Home', 'Orders', 'FamilyHub', 'Records', 'Account'];
    final key = GlobalKey();
    // canvas size, phone size, and phone size in Hindi and in Gujarati at
    // 130% text (the largest the app allows) to catch anything that no
    // longer fits.
    for (final variant in ['canvas', 'device', 'hindi_large', 'gujarati_large']) {
      final device = variant != 'canvas';
      final big = variant.endsWith('_large');
      await setLanguage(InMemoryStore(), switch (variant) { 'hindi_large' => 'hi', 'gujarati_large' => 'gu', _ => 'en' });
      tester.platformDispatcher.textScaleFactorTestValue = big ? 1.3 : 1.0;
      final dir = switch (variant) { 'canvas' => 'native', 'device' => 'native_device', _ => 'native_$variant' };
      final out = Directory('build/shots/$dir')..createSync(recursive: true);
      tester.view.physicalSize = device ? const Size(393, 852) : const Size(390, 844);
      tester.view.devicePixelRatio = 1;
      tester.view.padding = device ? const FakeViewPadding(top: 59, bottom: 34) : FakeViewPadding.zero;
      tester.view.viewPadding = device ? const FakeViewPadding(top: 59, bottom: 34) : FakeViewPadding.zero;
      for (final e in nativeScreens.entries) {
        debugPrint('SHOT $variant ${e.key}');
        final tab = tabs.indexOf(e.key);
        await tester.pumpWidget(ProviderScope(
          child: RepaintBoundary(
            key: key,
            child: MaterialApp(
              debugShowCheckedModeBanner: false,
              home: Builder(
                builder: (context) => tab < 0
                    ? e.value(context)
                    : Scaffold(
                        extendBody: true,
                        body: e.value(context),
                        bottomNavigationBar: device
                            ? AppFooter(
                                items: shellTabs,
                                currentIndex: tab,
                                onTap: (_) {},
                                onSearch: () {},
                                onUpload: () {},
                                onScan: () {},
                              )
                            : null,
                      ),
              ),
            ),
          ),
        ));
        for (var i = 0; i < 4; i++) {
          await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 60)));
          await tester.pump(const Duration(milliseconds: 400));
        }
        tester.takeException();
        for (final (msg, full) in errors) {
          final lines = full.split('\n');
          final ours = lines.where((l) => l.contains('lib/native/')).take(2).map((l) => l.trim()).join(' | ');
          debugPrint('LAYOUT $variant ${e.key}: $msg @ $ours');
          if (ours.isEmpty) {
            for (final l in lines.where((l) => l.contains('creator') || l.contains('file:') || l.contains('#0 ') || l.contains('#1 ')).take(8)) {
              debugPrint('  · ${l.trim().length > 220 ? l.trim().substring(0, 220) : l.trim()}');
            }
          }
        }
        errors.clear();
        await tester.runAsync(() async {
          final b = key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
          final img = await b.toImage(pixelRatio: 1);
          final data = await img.toByteData(format: ui.ImageByteFormat.png);
          File('${out.path}/${e.key}.png').writeAsBytesSync(data!.buffer.asUint8List());
        });
        await tester.pumpWidget(const SizedBox.shrink());
      }
    }
    tester.view.reset();
    tester.platformDispatcher.clearTextScaleFactorTestValue();
    await setLanguage(InMemoryStore(), 'en');
  });
}
