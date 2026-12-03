import 'dart:async';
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
import 'package:sarvamed/native/kit/kit.dart';
import 'package:sarvamed/native/kit/nav_bar.dart';
import 'package:sarvamed/native/registry.dart';
import 'package:sarvamed/native/data/history.dart';
import 'package:sarvamed/native/kit/trend_sheet.dart';
import 'package:sarvamed/native/screens/address_sheet.dart';
import 'package:sarvamed/native/screens/easy_mode.dart';

/// Pictures of the app's sheets open over Home, as a phone shows them.
/// Runs only when SHOTS=1.
Future<void> _font(String family, List<String> files) async {
  final loader = FontLoader(family);
  for (final f in files) {
    loader.addFont(Future.value(ByteData.sublistView(File(f).readAsBytesSync())));
  }
  await loader.load();
}

void main() {
  final enabled = Platform.environment['SHOTS'] == '1';
  testWidgets('sheet shots', skip: !enabled, (tester) async {
    await loadLanguage(InMemoryStore());
    debugDisableShadows = false;
    addTearDown(() => debugDisableShadows = true);
    await _font('PlusJakartaSans', [for (final w in [400, 500, 600, 700, 800]) 'assets/fonts/PlusJakartaSans-$w.ttf']);
    await _font('MaterialIcons', ['${Platform.environment['FLUTTER_ROOT']}/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf']);
    await (FontLoader('packages/cupertino_icons/CupertinoIcons')
          ..addFont(rootBundle.load('packages/cupertino_icons/assets/CupertinoIcons.ttf')))
        .load();
    tester.view.physicalSize = const Size(393, 852);
    tester.view.devicePixelRatio = 1;
    tester.view.padding = const FakeViewPadding(top: 59, bottom: 34);
    tester.view.viewPadding = const FakeViewPadding(top: 59, bottom: 34);
    final out = Directory('build/shots/sheets')..createSync(recursive: true);
    final key = GlobalKey();
    final shots = <String, (String, Future<void> Function(WidgetTester, BuildContext))>{
      'orders_filter': ('Orders', (t, c) => t.tap(find.bySemanticsLabel('Filter orders'))),
      'address': ('Home', (t, c) => showAddressSheet(c)),
      'gender': (
        'Home',
        (t, c) => pickOne(c, 'Gender', const ['Female', 'Male', 'Other', 'Prefer not to say'],
            current: 'Male', subtitle: 'Some healthy ranges differ for men and women, so this keeps their reports accurate.')
      ),
      'date': ('Home', (t, c) => pickDate(c, initial: DateTime(1965, 6, 15))),
      'dose_clash': ('DoseTracker', (t, c) => t.tap(find.text('Maa').first)),
      'trend': (
        'Home',
        (t, c) => showTrendSheet(
            c,
            ResultHistory(name: 'HbA1c', unit: '%', high: 5.7, points: [
              (DateTime(2025, 11, 12), 6.8),
              (DateTime(2026, 2, 11), 7.0),
              (DateTime(2026, 5, 13), 6.9),
              (DateTime(2026, 8, 14), 7.1),
              (DateTime(2026, 11, 14), 7.4),
            ]),
            who: 'Papa')
      ),
      'easy_mode': ('EasyMode', (t, c) async {}),
    };
    for (final e in shots.entries) {
      debugPrint('SHEET ${e.key}');
      late BuildContext ctx;
      await tester.pumpWidget(ProviderScope(
        child: RepaintBoundary(
          key: key,
          child: MaterialApp(
            debugShowCheckedModeBanner: false,
            home: Builder(builder: (context) {
              ctx = context;
              return Scaffold(
                extendBody: true,
                body: e.value.$1 == 'EasyMode' ? const _Easy() : nativeScreens[e.value.$1]!(context),
                bottomNavigationBar: e.value.$1 == 'DoseTracker' || e.value.$1 == 'EasyMode' ? null : FloatingNavBar(items: shellTabs, currentIndex: e.value.$1 == 'Orders' ? 1 : 0, onTap: (_) {}),
              );
            }),
          ),
        ),
      ));
      for (var i = 0; i < 3; i++) {
        await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 60)));
        await tester.pump(const Duration(milliseconds: 300));
      }
      // Sheets stay open until closed, so don't wait for them.
      unawaited(e.value.$2(tester, ctx));
      for (var i = 0; i < 6; i++) {
        await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 60)));
        await tester.pump(const Duration(milliseconds: 200));
      }
      tester.takeException();
      await tester.runAsync(() async {
        final b = key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
        final img = await b.toImage(pixelRatio: 1);
        final data = await img.toByteData(format: ui.ImageByteFormat.png);
        File('${out.path}/${e.key}.png').writeAsBytesSync(data!.buffer.asUint8List());
      });
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump(const Duration(seconds: 1));
    }
    tester.view.reset();
  });
}

/// Easy mode as Papa's phone shows it.
class _Easy extends ConsumerStatefulWidget {
  const _Easy();

  @override
  ConsumerState<_Easy> createState() => _EasyState();
}

class _EasyState extends ConsumerState<_Easy> {
  @override
  void initState() {
    super.initState();
    Future.microtask(() => ref.read(easyModeProvider.notifier).set(2));
  }

  @override
  Widget build(BuildContext context) => const EasyModeScreen();
}
