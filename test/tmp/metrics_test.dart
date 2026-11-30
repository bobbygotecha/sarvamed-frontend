import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('metrics', (tester) async {
    final l = FontLoader('PlusJakartaSans');
    for (final w in [400, 500, 600, 700, 800]) {
      l.addFont(Future.value(ByteData.sublistView(File('assets/fonts/PlusJakartaSans-$w.ttf').readAsBytesSync())));
    }
    await l.load();
    for (final w in [FontWeight.w400, FontWeight.w500, FontWeight.w600, FontWeight.w700, FontWeight.w800]) {
      final tp = TextPainter(
        text: TextSpan(text: 'Medicines for your whole family', style: TextStyle(fontFamily: 'PlusJakartaSans', fontSize: 14, fontWeight: w)),
        textDirection: TextDirection.ltr,
      )..layout();
      // ignore: avoid_print
      print('METRIC $w width=${tp.width}');
    }
  });
}
