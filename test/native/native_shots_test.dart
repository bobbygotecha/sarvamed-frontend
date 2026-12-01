import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sarvamed/core/icons/sm_icon.dart';
import 'package:sarvamed/core/widgets/floating_nav_bar.dart';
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

const _items = <SmNavItem>[
  SmNavItem(label: 'Home', icon: SmIcons.homeFilled, outlineWhenIdle: true),
  SmNavItem(label: 'Orders', icon: SmIcons.orders),
  SmNavItem(label: 'Family', icon: SmIcons.family),
  SmNavItem(label: 'Records', icon: SmIcons.records),
  SmNavItem(label: 'Account', icon: SmIcons.account),
];

void main() {
  final enabled = Platform.environment['SHOTS'] == '1';
  testWidgets('native screen shots', skip: !enabled, (tester) async {
    // real soft shadows, as on a phone (tests draw them hard by default)
    debugDisableShadows = false;
    addTearDown(() => debugDisableShadows = true);
    await _font('PlusJakartaSans', [
      for (final w in [400, 500, 600, 700, 800]) 'assets/fonts/PlusJakartaSans-$w.ttf'
    ]);
    await _font('NotoSansDevanagari', [
      for (final w in [400, 500, 600, 700, 800]) 'assets/fonts/NotoSansDevanagari-$w.ttf'
    ]);
    await _font('Caveat', ['assets/fonts/Caveat-Regular.ttf', 'assets/fonts/Caveat-Bold.ttf']);
    await _font('MaterialIcons', ['${Platform.environment['FLUTTER_ROOT']}/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf']);
    const tabs = ['Home', 'Orders', 'FamilyHub', 'Records', 'Account'];
    final key = GlobalKey();
    for (final device in [false, true]) {
      final out = Directory(device ? 'build/shots/native_device' : 'build/shots/native')..createSync(recursive: true);
      tester.view.physicalSize = device ? const Size(393, 852) : const Size(390, 844);
      tester.view.devicePixelRatio = 1;
      tester.view.padding = device ? const FakeViewPadding(top: 59, bottom: 34) : FakeViewPadding.zero;
      tester.view.viewPadding = device ? const FakeViewPadding(top: 59, bottom: 34) : FakeViewPadding.zero;
      for (final e in nativeScreens.entries) {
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
                        bottomNavigationBar: device ? SmFloatingNavBar(items: _items, currentIndex: tab, onTap: (_) {}) : null,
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
  });
}
