import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sarvamed/dc/dc_node.dart';
import 'package:sarvamed/dc/dc_screen.dart';
import 'package:sarvamed/dc/dc_widgets.dart';
import 'package:sarvamed/core/icons/sm_icon.dart';
import 'package:sarvamed/core/widgets/floating_nav_bar.dart';

/// Writes a PNG of every converted screen to build/shots, with the real
/// fonts, so they can be compared with the design. Runs only when SHOTS=1.
Future<void> _font(String family, List<String> files) async {
  final loader = FontLoader(family);
  for (final f in files) {
    loader.addFont(Future.value(ByteData.sublistView(File(f).readAsBytesSync())));
  }
  await loader.load();
}

void main() {
  final enabled = Platform.environment['SHOTS'] == '1';
  testWidgets('screen shots', skip: !enabled, (tester) async {
    await _font('PlusJakartaSans', [
      for (final w in [400, 500, 600, 700, 800]) 'assets/fonts/PlusJakartaSans-$w.ttf',
    ]);
    await _font('NotoSansDevanagari', [
      for (final w in [400, 500, 600, 700, 800]) 'assets/fonts/NotoSansDevanagari-$w.ttf',
    ]);
    dcDisableBackdrop = true;
    await _font('Caveat', ['assets/fonts/Caveat-Regular.ttf', 'assets/fonts/Caveat-Bold.ttf']);
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final out = Directory('build/shots')..createSync(recursive: true);
    final files = Directory('assets/screens')
        .listSync()
        .whereType<File>()
        .where((f) => f.path.endsWith('.json'))
        .toList()
      ..sort((a, b) => a.path.compareTo(b.path));
    final key = GlobalKey();
    for (final f in files) {
      final name = f.uri.pathSegments.last.replaceAll('.json', '');
      final root = (jsonDecode(f.readAsStringSync()) as Map<String, dynamic>)['root'];
      await tester.pumpWidget(RepaintBoundary(
        key: key,
        child: MediaQuery(
          data: const MediaQueryData(size: Size(390, 844)),
          child: MaterialApp(
            debugShowCheckedModeBanner: false,
            home: Scaffold(body: DcScreen(name: name, node: DcNode.fromJson(root))),
          ),
        ),
      ));
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 150)));
      await tester.pump(const Duration(milliseconds: 100));
      tester.takeException();
      await tester.runAsync(() async {
        final b = key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
        final img = await b.toImage(pixelRatio: 1);
        final data = await img.toByteData(format: ui.ImageByteFormat.png);
        File('${out.path}/$name.png').writeAsBytesSync(data!.buffer.asUint8List());
      });
      await tester.pumpWidget(const SizedBox.shrink());
    }
  });

  // The same screens as a phone shows them: 393 x 852 with the status bar and
  // home indicator insets, tab screens inside the shell with the nav bar.
  testWidgets('device shots', skip: !enabled, (tester) async {
    await _font('PlusJakartaSans', [
      for (final w in [400, 500, 600, 700, 800]) 'assets/fonts/PlusJakartaSans-$w.ttf',
    ]);
    await _font('NotoSansDevanagari', [
      for (final w in [400, 500, 600, 700, 800]) 'assets/fonts/NotoSansDevanagari-$w.ttf',
    ]);
    await _font('Caveat', ['assets/fonts/Caveat-Regular.ttf', 'assets/fonts/Caveat-Bold.ttf']);
    dcDisableBackdrop = true;
    const size = Size(393, 852);
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    tester.view.padding = const FakeViewPadding(top: 59, bottom: 34);
    tester.view.viewPadding = const FakeViewPadding(top: 59, bottom: 34);
    addTearDown(tester.view.reset);
    final out = Directory('build/shots/device')..createSync(recursive: true);
    const tabs = {'Home': 0, 'Orders': 1, 'FamilyHub': 2, 'Records': 3, 'Account': 4};
    const items = <SmNavItem>[
      SmNavItem(label: 'Home', icon: SmIcons.homeFilled, outlineWhenIdle: true),
      SmNavItem(label: 'Orders', icon: SmIcons.orders),
      SmNavItem(label: 'Family', icon: SmIcons.family),
      SmNavItem(label: 'Records', icon: SmIcons.records),
      SmNavItem(label: 'Account', icon: SmIcons.account),
    ];
    final files = Directory('assets/screens')
        .listSync()
        .whereType<File>()
        .where((f) => f.path.endsWith('.json'))
        .toList()
      ..sort((a, b) => a.path.compareTo(b.path));
    final key = GlobalKey();
    for (final f in files) {
      final name = f.uri.pathSegments.last.replaceAll('.json', '');
      final root = (jsonDecode(f.readAsStringSync()) as Map<String, dynamic>)['root'];
      final tab = tabs[name];
      final screen = DcScreen(name: name, tab: tab != null, node: DcNode.fromJson(root));
      await tester.pumpWidget(RepaintBoundary(
        key: key,
        child: MaterialApp(
          debugShowCheckedModeBanner: false,
          home: tab == null
              ? Scaffold(body: screen)
              : Scaffold(
                  extendBody: true,
                  body: screen,
                  bottomNavigationBar: SmFloatingNavBar(items: items, currentIndex: tab, onTap: (_) {}),
                ),
        ),
      ));
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 150)));
      await tester.pump(const Duration(milliseconds: 100));
      tester.takeException();
      await tester.runAsync(() async {
        final b = key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
        final img = await b.toImage(pixelRatio: 1);
        final data = await img.toByteData(format: ui.ImageByteFormat.png);
        File('${out.path}/$name.png').writeAsBytesSync(data!.buffer.asUint8List());
      });
      if (const {'Home', 'Orders', 'AddMember'}.contains(name)) {
        // the same screen scrolled, to see the native bar come in
        final scrollables = find.byWidgetPredicate((w) => w is Scrollable && w.axisDirection == AxisDirection.down);
        if (scrollables.evaluate().isNotEmpty) {
          await tester.drag(scrollables.first, const Offset(0, -320));
          await tester.pump(const Duration(milliseconds: 600));
          await tester.runAsync(() async {
            final b = key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
            final img = await b.toImage(pixelRatio: 1);
            final data = await img.toByteData(format: ui.ImageByteFormat.png);
            File('${out.path}/${name}_scrolled.png').writeAsBytesSync(data!.buffer.asUint8List());
          });
        }
      }
      await tester.pumpWidget(const SizedBox.shrink());
    }
  });
}
