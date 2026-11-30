import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('metrics', (tester) async {
    final l = FontLoader('PlusJakartaSans');
    for (final w in [400, 800]) {
      l.addFont(Future.value(ByteData.sublistView(File('assets/fonts/PlusJakartaSans-$w.ttf').readAsBytesSync())));
    }
    await l.load();
    for (final s in [14.0, 28.0, 100.0]) {
      final tp = TextPainter(
        text: TextSpan(text: 'Orders', style: TextStyle(fontFamily: 'PlusJakartaSans', fontSize: s, fontWeight: FontWeight.w800)),
        textDirection: TextDirection.ltr,
      )..layout();
      final m = tp.computeLineMetrics().first;
      // ignore: avoid_print
      print('METRIC size=$s h=${tp.height} w=${tp.width} asc=${m.ascent} desc=${m.descent}');
    }
  });
}
