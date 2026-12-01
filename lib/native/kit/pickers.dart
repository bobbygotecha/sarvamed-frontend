import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'kit.dart';

/// Native iOS pickers in the app's style: a wheel for dates and times, a
/// checklist sheet for a single choice, and a short text entry with chips.

const _mon = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];

/// "14 Feb 1995".
String fmtDate(DateTime d) => '${d.day} ${_mon[d.month - 1]} ${d.year}';

const _days = ['Monday', 'Tuesday', 'Wednesday', 'Thursday', 'Friday', 'Saturday', 'Sunday'];
const _months = ['January', 'February', 'March', 'April', 'May', 'June', 'July', 'August', 'September', 'October', 'November', 'December'];

/// The time screens show ("today", greetings). Tests fix it so screenshots
/// don't change from day to day.
DateTime Function() clock = DateTime.now;

/// "Tuesday, 1 December": the long form used in page headers.
String fmtLong(DateTime d) => '${_days[d.weekday - 1]}, ${d.day} ${_months[d.month - 1]}';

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

class _SheetBar extends StatelessWidget {
  const _SheetBar(this.title, this.onDone);
  final String title;
  final VoidCallback onDone;

  @override
  Widget build(BuildContext context) => Container(
        height: 52,
        padding: const EdgeInsets.symmetric(horizontal: 4),
        decoration: const BoxDecoration(border: Border(bottom: BorderSide(color: kInk10, width: 0.5))),
        child: Row(children: [
          CupertinoButton(onPressed: () => Navigator.of(context).pop(), child: const T('Cancel', size: 16, color: kSub)),
          Expanded(child: T(title, size: 16, w: 700, align: TextAlign.center)),
          CupertinoButton(onPressed: onDone, child: const T('Done', size: 16, w: 700, color: kSapphire)),
        ]),
      );
}

Widget _wheelSheet(BuildContext ctx, String title, VoidCallback onDone, Widget wheel) => Container(
      height: 320 + MediaQuery.paddingOf(ctx).bottom,
      padding: EdgeInsets.only(bottom: MediaQuery.paddingOf(ctx).bottom),
      decoration: const BoxDecoration(color: Colors.white, borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
      child: Column(children: [
        _SheetBar(title, onDone),
        Expanded(
          child: CupertinoTheme(
            data: const CupertinoThemeData(
              textTheme: CupertinoTextThemeData(dateTimePickerTextStyle: TextStyle(fontFamily: kFont, fontSize: 21, color: kInk)),
            ),
            child: wheel,
          ),
        ),
      ]),
    );

/// The date wheel. Returns the picked day, or null when cancelled.
Future<DateTime?> pickDate(BuildContext context, {String title = 'Date of birth', DateTime? initial, DateTime? max}) async {
  var picked = initial ?? DateTime(1965, 6, 15);
  HapticFeedback.selectionClick();
  final ok = await showCupertinoModalPopup<bool>(
    context: context,
    builder: (ctx) => _wheelSheet(
      ctx,
      title,
      () => Navigator.of(ctx).pop(true),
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
  HapticFeedback.selectionClick();
  final ok = await showCupertinoModalPopup<bool>(
    context: context,
    builder: (ctx) => _wheelSheet(
      ctx,
      title,
      () => Navigator.of(ctx).pop(true),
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

/// One choice from a short list, with the [current] one ticked.
Future<String?> pickOne(BuildContext context, String title, List<String> options, {String? current}) {
  HapticFeedback.selectionClick();
  return showModalBottomSheet<String>(
    context: context,
    backgroundColor: Colors.white,
    showDragHandle: true,
    isScrollControlled: true,
    shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
    builder: (c) => SafeArea(
      top: false,
      child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Padding(padding: const EdgeInsets.fromLTRB(kPad, 0, kPad, 8), child: T(title, size: 18, w: 800)),
        for (final o in options)
          NRow(
            title: o,
            trailing: o == current ? const Sv('k4bdee8', size: 18, color: kSapphire) : null,
            onTap: () {
              HapticFeedback.selectionClick();
              Navigator.pop(c, o);
            },
          ),
        const SizedBox(height: 8),
      ]),
    ),
  );
}

/// A short list typed in (allergies), with common picks as chips to add.
Future<String?> pickText(BuildContext context, String title, String hint, List<String> common) {
  final c = TextEditingController();
  HapticFeedback.selectionClick();
  return showModalBottomSheet<String>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.white,
    showDragHandle: true,
    shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
    builder: (ctx) => Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(ctx).bottom + MediaQuery.paddingOf(ctx).bottom),
      child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        _SheetBar(title, () => Navigator.of(ctx).pop(c.text.trim())),
        Padding(
          padding: const EdgeInsets.fromLTRB(kPad, 16, kPad, 8),
          child: CupertinoTextField(
            controller: c,
            autofocus: true,
            placeholder: hint,
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
            style: ts(size: 16),
            decoration: BoxDecoration(color: kField, borderRadius: BorderRadius.circular(14)),
            onSubmitted: (v) => Navigator.of(ctx).pop(v.trim()),
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(kPad, 4, kPad, kPad),
          child: Wrap(spacing: 8, runSpacing: 8, children: [
            for (final o in common)
              Choice(o, selected: false, onTap: () {
                final cur = c.text.trim();
                c.text = cur.isEmpty ? o : '$cur, $o';
              }),
          ]),
        ),
      ]),
    ),
  );
}
