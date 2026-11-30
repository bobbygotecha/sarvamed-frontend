import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sarvamed/dc/dc_node.dart';
import 'package:sarvamed/dc/dc_screen.dart';

void main() {
  testWidgets('dump', (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    for (final name in ['Family']) {
      final root = (jsonDecode(File('assets/screens/$name.json').readAsStringSync()) as Map<String, dynamic>)['root'];
      await tester.pumpWidget(MaterialApp(home: Scaffold(body: DcScreen(name: name, node: DcNode.fromJson(root)))));
      await tester.pump(const Duration(milliseconds: 200));
      final s = tester.renderObject(find.byType(DcScreen)).toStringDeep(minLevel: DiagnosticLevel.fine);
      for (final l in s.split('\n').take(260)) {
        if (l.contains('size') || l.contains('Render')) {
          // ignore: avoid_print
          print('DUMP ${l.length > 190 ? l.substring(0, 190) : l}');
        }
      }
    }
  });
}
