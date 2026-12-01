import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'dc_node.dart';

/// Native iOS controls standing in for the design's pickers.

const _months = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];

/// Puts [value] in place of the placeholder text inside a picker button.
void dcSetPicked(DcNode button, String value) {
  for (final k in button.children) {
    if (!k.isText && k.tag == 'span') {
      final t = k.children.where((c) => c.isText).toList();
      if (t.isEmpty) continue;
      t.first.text = value;
      k.css['color'] = '#10243E';
      return;
    }
  }
}

Widget _sheetBar(BuildContext context, String title, VoidCallback onDone) => Container(
      height: 52,
      padding: const EdgeInsets.symmetric(horizontal: 8),
      decoration: const BoxDecoration(
        border: Border(bottom: BorderSide(color: Color(0x1A10243E), width: 0.5)),
      ),
      child: Row(
        children: [
          CupertinoButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('Cancel', style: TextStyle(fontFamily: 'PlusJakartaSans', color: Color(0xFF5B6B82), fontSize: 16)),
          ),
          Expanded(
            child: Text(title,
                textAlign: TextAlign.center,
                style: const TextStyle(fontFamily: 'PlusJakartaSans', fontWeight: FontWeight.w700, fontSize: 16, color: Color(0xFF10243E))),
          ),
          CupertinoButton(
            onPressed: onDone,
            child: const Text('Done',
                style: TextStyle(fontFamily: 'PlusJakartaSans', fontWeight: FontWeight.w700, color: Color(0xFF193A65), fontSize: 16)),
          ),
        ],
      ),
    );

Future<String?> dcPickDate(BuildContext context, {String title = 'Date of birth', DateTime? initial}) async {
  var picked = initial ?? DateTime(1965, 6, 15);
  HapticFeedback.selectionClick();
  final ok = await showCupertinoModalPopup<bool>(
    context: context,
    builder: (ctx) => Container(
      height: 320,
      padding: EdgeInsets.only(bottom: MediaQuery.paddingOf(ctx).bottom),
      decoration: const BoxDecoration(
        color: Color(0xFFFFFFFF),
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      child: Column(
        children: [
          _sheetBar(ctx, title, () => Navigator.of(ctx).pop(true)),
          Expanded(
            child: CupertinoTheme(
              data: const CupertinoThemeData(
                textTheme: CupertinoTextThemeData(
                  dateTimePickerTextStyle: TextStyle(fontFamily: 'PlusJakartaSans', fontSize: 21, color: Color(0xFF10243E)),
                ),
              ),
              child: CupertinoDatePicker(
                mode: CupertinoDatePickerMode.date,
                initialDateTime: picked,
                minimumYear: 1920,
                maximumDate: DateTime.now(),
                onDateTimeChanged: (d) {
                  HapticFeedback.selectionClick();
                  picked = d;
                },
              ),
            ),
          ),
        ],
      ),
    ),
  );
  if (ok != true) return null;
  return '${picked.day} ${_months[picked.month - 1]} ${picked.year}';
}

Future<String?> dcPickOne(BuildContext context, String title, List<String> options) {
  HapticFeedback.selectionClick();
  return showCupertinoModalPopup<String>(
    context: context,
    builder: (ctx) => CupertinoActionSheet(
      title: Text(title, style: const TextStyle(fontFamily: 'PlusJakartaSans')),
      actions: [
        for (final o in options)
          CupertinoActionSheetAction(
            onPressed: () => Navigator.of(ctx).pop(o),
            child: Text(o, style: const TextStyle(fontFamily: 'PlusJakartaSans', color: Color(0xFF193A65))),
          ),
      ],
      cancelButton: CupertinoActionSheetAction(
        isDefaultAction: true,
        onPressed: () => Navigator.of(ctx).pop(),
        child: const Text('Cancel', style: TextStyle(fontFamily: 'PlusJakartaSans', color: Color(0xFF193A65))),
      ),
    ),
  );
}

/// A sheet to type a short list (allergies), with common picks as chips.
Future<String?> dcPickText(BuildContext context, String title, String hint, List<String> common) {
  final c = TextEditingController();
  HapticFeedback.selectionClick();
  return showModalBottomSheet<String>(
    context: context,
    isScrollControlled: true,
    backgroundColor: const Color(0xFFFFFFFF),
    shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
    builder: (ctx) => Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(ctx).bottom + MediaQuery.paddingOf(ctx).bottom),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const SizedBox(height: 8),
          Center(
            child: Container(width: 36, height: 5, decoration: BoxDecoration(color: const Color(0xFFDCE3EE), borderRadius: BorderRadius.circular(3))),
          ),
          _sheetBar(ctx, title, () => Navigator.of(ctx).pop(c.text.trim())),
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 16, 20, 8),
            child: CupertinoTextField(
              controller: c,
              autofocus: true,
              placeholder: hint,
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
              style: const TextStyle(fontFamily: 'PlusJakartaSans', fontSize: 16, color: Color(0xFF10243E)),
              decoration: BoxDecoration(color: const Color(0xFFF4F6FA), borderRadius: BorderRadius.circular(14)),
              onSubmitted: (v) => Navigator.of(ctx).pop(v.trim()),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 4, 20, 20),
            child: Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final o in common)
                  GestureDetector(
                    onTap: () {
                      HapticFeedback.selectionClick();
                      final cur = c.text.trim();
                      c.text = cur.isEmpty ? o : '$cur, $o';
                    },
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
                      decoration: BoxDecoration(
                        color: const Color(0xFFFFFFFF),
                        border: Border.all(color: const Color(0xFFDCE3EE)),
                        borderRadius: BorderRadius.circular(999),
                      ),
                      child: Text(o,
                          style: const TextStyle(fontFamily: 'PlusJakartaSans', fontSize: 14, fontWeight: FontWeight.w600, color: Color(0xFF193A65))),
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    ),
  );
}
