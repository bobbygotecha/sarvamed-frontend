import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'kit.dart';
import 'native_dialogs.dart';

/// Native iOS pickers in the app's style: a wheel for dates and times, a
/// checklist sheet for a single choice, and a short text entry with chips.

const _mon = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];

/// "14 Feb 1995".
String fmtDate(DateTime d) => '${d.day} ${tr(_mon[d.month - 1])} ${d.year}';

/// "Oct 2026".
String fmtMonthYear(DateTime d) => '${tr(_mon[d.month - 1])} ${d.year}';

const _days = ['Monday', 'Tuesday', 'Wednesday', 'Thursday', 'Friday', 'Saturday', 'Sunday'];
const _months = ['January', 'February', 'March', 'April', 'May', 'June', 'July', 'August', 'September', 'October', 'November', 'December'];

/// The time screens show ("today", greetings). Tests fix it so screenshots
/// don't change from day to day.
DateTime Function() clock = DateTime.now;

/// "Tuesday, 1 December": the long form used in page headers.
String fmtLong(DateTime d) => '${tr(_days[d.weekday - 1])}, ${d.day} ${tr(_months[d.month - 1])}';

/// Reads "14 Feb 1995" back (null when it isn't in that form).
DateTime? parseDate(String s) {
  final p = s.split(' ');
  if (p.length != 3) return null;
  final m = _mon.indexOf(p[1]);
  return m < 0 ? null : DateTime(int.tryParse(p[2]) ?? 1990, m + 1, int.tryParse(p[0]) ?? 1);
}

/// "9:30 PM".
String fmtTime(TimeOfDay t) =>
    '${t.hourOfPeriod == 0 ? 12 : t.hourOfPeriod}:${t.minute.toString().padLeft(2, '0')} ${t.period == DayPeriod.am ? 'AM' : 'PM'}';

/// The white card that holds a wheel inside a sheet.
Widget _wheelBody(BuildContext c, ScrollController sc, Widget wheel) => SheetList(
      controller: sc,
      padding: sheetPad(c, top: 8),
      children: [
        Container(
          height: 232,
          clipBehavior: Clip.antiAlias,
          decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(22), boxShadow: softShadow),
          child: CupertinoTheme(
            data: const CupertinoThemeData(
              textTheme: CupertinoTextThemeData(dateTimePickerTextStyle: TextStyle(fontFamily: kFont, fontFamilyFallback: kFontFallback, fontSize: 21, color: kInk)),
            ),
            child: wheel,
          ),
        ),
      ],
    );

/// The date wheel. Returns the picked day, or null when cancelled.
Future<DateTime?> pickDate(BuildContext context, {String title = 'Date of birth', DateTime? initial, DateTime? max}) async {
  var picked = initial ?? DateTime(1965, 6, 15);
  final ok = await showAppSheet<bool>(
    context,
    title: title,
    done: 'Done',
    onDone: (c) => Navigator.of(c).pop(true),
    builder: (c, sc) => _wheelBody(
      c,
      sc,
      CupertinoDatePicker(
        mode: CupertinoDatePickerMode.date,
        initialDateTime: picked,
        minimumYear: 1920,
        maximumDate: max ?? DateTime.now(),
        onDateTimeChanged: (d) {
          HapticFeedback.selectionClick();
          picked = d;
        },
      ),
    ),
  );
  return ok == true ? picked : null;
}

/// The time wheel, in 5-minute steps.
Future<TimeOfDay?> pickTime(BuildContext context, {required String title, required TimeOfDay initial}) async {
  var picked = initial;
  final ok = await showAppSheet<bool>(
    context,
    title: title,
    done: 'Done',
    onDone: (c) => Navigator.of(c).pop(true),
    builder: (c, sc) => _wheelBody(
      c,
      sc,
      CupertinoDatePicker(
        mode: CupertinoDatePickerMode.time,
        minuteInterval: 5,
        initialDateTime: DateTime(2026, 1, 1, initial.hour, initial.minute - initial.minute % 5),
        onDateTimeChanged: (d) {
          HapticFeedback.selectionClick();
          picked = TimeOfDay(hour: d.hour, minute: d.minute);
        },
      ),
    ),
  );
  return ok == true ? picked : null;
}

/// One choice from a short list. Every option has a round marker and the
/// [current] one is filled, so the sheet looks the same whether or not
/// something was picked before. Used for every one-of choice in the app.
Future<String?> pickOne(BuildContext context, String title, List<String> options,
    {String? current, String? subtitle, bool actionSheet = false, Set<String> destructive = const {}}) async {
  // iOS: an action (Log out, Profile photo) opens Apple's action sheet; a
  // short list opens Apple's pull-down menu where the finger was. Long lists,
  // and choices that need their explanation, keep the sheet.
  if (nativeDialogsOn) {
    if (actionSheet) {
      final i = await nativeSheet(
        [for (final o in options) NativeAction(tr(o), destructive: destructive.contains(o))],
        title: tr(title),
        message: subtitle == null ? null : tr(subtitle),
        cancel: tr('Cancel'),
      );
      if (i != null) return i < 0 ? null : options[i];
    } else if (options.length <= 6 && (subtitle == null || subtitle.length <= 60)) {
      final i = await nativeMenu(
        [for (final o in options) tr(o)],
        title: tr(title),
        current: current == null ? null : options.indexOf(current),
        destructive: {for (final (i, o) in options.indexed) if (destructive.contains(o)) i},
      );
      if (i != null) {
        if (i >= 0) HapticFeedback.selectionClick();
        return i < 0 ? null : options[i];
      }
    }
  }
  if (!context.mounted) return null;
  return showAppSheet<String>(
    context,
    title: title,
    subtitle: subtitle,
    builder: (c, sc) => SheetList(
      controller: sc,
      padding: sheetPad(c),
      children: [
        Container(
          clipBehavior: Clip.antiAlias,
          decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(22), boxShadow: softShadow),
          child: Column(children: [
            for (final (i, o) in options.indexed) ...[
              if (i > 0) const Divider(height: 1, thickness: 1, indent: 56, color: kLine),
              _Option(o, selected: o == current, onTap: () {
                HapticFeedback.selectionClick();
                Navigator.pop(c, o);
              }),
            ],
          ]),
        ),
      ],
    ),
  );
}

class _Option extends StatelessWidget {
  const _Option(this.label, {required this.selected, required this.onTap});
  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Tap(
        scale: 0.99,
        haptic: false,
        onTap: onTap,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 56),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            child: Row(children: [
              AnimatedContainer(
                duration: const Duration(milliseconds: 180),
                width: 24,
                height: 24,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: selected ? kSapphire : Colors.white,
                  border: Border.all(color: selected ? kSapphire : kBorderStrong, width: 1.5),
                ),
                child: selected ? const Icon(Icons.check_rounded, size: 15, color: Colors.white) : null,
              ),
              const SizedBox(width: 16),
              Expanded(child: T(label, size: 16, w: selected ? 700 : 600, color: kInk)),
            ]),
          ),
        ),
      );
}

/// A short list typed in (allergies), with common picks as chips to add.
Future<String?> pickText(BuildContext context, String title, String hint, List<String> common) {
  final c = TextEditingController();
  return showAppSheet<String>(
    context,
    title: title,
    done: 'Done',
    onDone: (ctx) => Navigator.of(ctx).pop(c.text.trim()),
    builder: (ctx, sc) => SheetList(
      controller: sc,
      padding: sheetPad(ctx, top: 8),
      children: [
        CupertinoTextField(
          scrollPadding: kFieldScrollPadding,
          controller: c,
          autofocus: true,
          placeholder: tr(hint),
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 15),
          style: ts(size: 16),
          decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(16), boxShadow: softShadow),
          onSubmitted: (v) => Navigator.of(ctx).pop(v.trim()),
        ),
        const SizedBox(height: 18),
        const Padding(padding: EdgeInsets.only(left: 4, bottom: 10), child: Label('COMMON', size: 11, ls: 0.12, color: kSub)),
        Wrap(spacing: 8, runSpacing: 8, children: [
          for (final o in common)
            Choice(o, selected: false, onTap: () {
              final cur = c.text.trim();
              c.text = cur.isEmpty ? o : '$cur, $o';
            }),
        ]),
      ],
    ),
  );
}
