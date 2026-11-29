import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sarvamed/dc/dc_node.dart';
import 'package:sarvamed/dc/dc_screen.dart';

void main() {
  testWidgets('every converted screen renders without framework errors', (tester) async {
    tester.view.physicalSize = const Size(1170, 2532);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);

    final files = Directory('assets/screens')
        .listSync()
        .whereType<File>()
        .where((f) => f.path.endsWith('.json'))
        .toList()
      ..sort((a, b) => a.path.compareTo(b.path));
    expect(files.length, greaterThan(50));

    final failures = <String>[];
    const detailFor = {'Records', 'Permissions', 'Language', 'DocHome', 'NotifSettings'};
    final detailed = <String>{};
    final previous = FlutterError.onError;
    for (final f in files) {
      final name = f.uri.pathSegments.last.replaceAll('.json', '');
      final errors = <String>{};
      FlutterError.onError = (d) {
        final msg = d.exceptionAsString().split('\n').first;
        errors.add(msg.length > 220 ? msg.substring(0, 220) : msg);
        if (detailFor.contains(name) && msg.contains('overflowed') && !detailed.contains(name)) {
          detailed.add(name);
          final full = d.toString();
          failures.add('DETAIL $name: ${full.length > 1800 ? full.substring(0, 1800) : full}');
        }
      };
      final root = (jsonDecode(f.readAsStringSync()) as Map<String, dynamic>)['root'];
      await tester.pumpWidget(MaterialApp(
        debugShowCheckedModeBanner: false,
        home: Scaffold(body: DcScreen(name: name, node: DcNode.fromJson(root))),
      ));
      await tester.pump(const Duration(milliseconds: 300));
      tester.takeException();
      await tester.pumpWidget(const SizedBox.shrink());
      FlutterError.onError = previous;
      if (errors.isNotEmpty) {
        failures.add('$name: ${errors.take(3).join(' | ')}');
      }
    }
    expect(failures, isEmpty, reason: '\n${failures.join('\n')}');
  });
}
