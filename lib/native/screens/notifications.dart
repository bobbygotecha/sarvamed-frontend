import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/providers.dart';
import '../kit/kit.dart';
import '../nav.dart';

class _N {
  _N(this.icon, this.bg, this.fg, this.title, this.time, this.body, this.target, {this.alert = false, this.unread = true, this.today = true});
  final String icon;
  final Color bg;
  final Color fg;
  final String title;
  final String time;
  final String body;
  final String? target;
  final bool alert;
  bool unread;
  final bool today;
  int? id;
}

class NotificationsScreen extends ConsumerStatefulWidget {
  const NotificationsScreen({super.key});

  @override
  ConsumerState<NotificationsScreen> createState() => _NotificationsScreenState();
}

class _NotificationsScreenState extends ConsumerState<NotificationsScreen> {
  final List<_N> _items = [
    _N('kc26bd9', const Color(0xFFFDF1E4), const Color(0xFF995800), 'Papa missed a dose', '8:45 PM', 'Metformin 500 mg was due at 8:00 PM. Call him or send another reminder.', 'MissedDose', alert: true),
    _N('k99e6c9', const Color(0xFFEEF3FA), kSapphire, 'Your order is on the way', '2 min', 'Ravi is 12 minutes away with Papa’s medicines.', 'RxOnTheWay'),
    _N('k5152ef', const Color(0xFFE3F1EA), const Color(0xFF1E6B45), 'Prescription verified', '4:16 PM', 'Priya N. approved 3 medicines. Your cart is ready.', 'RxCart'),
    _N('kaac9a5', const Color(0xFFFDF1E4), const Color(0xFF995800), 'Refill due for Papa', '9:05 AM', 'Telmisartan 40 mg runs out in 3 days.', 'Refill'),
    _N('k5e70c7', const Color(0xFFE3F1EA), const Color(0xFF1E6B45), 'Lab report saved', 'Fri', 'Papa’s HbA1c report is in Records. 2 values flagged.', 'Records', unread: false, today: false),
    _N('k92aada', const Color(0xFFEEF3FA), kSapphire, 'Save on generics', 'Wed', 'Switch Papa’s medicines to generics and save ₹314 a month.', null, unread: false, today: false),
  ];

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final data = await ref.read(apiClientProvider).getMap('/notifications');
      final list = data['items'] as List;
      if (!mounted) return;
      setState(() {
        for (var i = 0; i < _items.length && i < list.length; i++) {
          final m = list[i] as Map;
          _items[i].id = int.tryParse('${m['id']}');
          _items[i].unread = m['read'] != true;
        }
      });
    } catch (_) {}
  }

  void _open(_N n) {
    if (n.unread) {
      setState(() => n.unread = false);
      if (n.id != null) ref.read(apiClientProvider).send('POST', '/notifications/${n.id}/read').catchError((_) => null);
    }
    if (n.target != null) go(context, n.target!);
  }

  void _readAll() {
    HapticFeedback.mediumImpact();
    setState(() {
      for (final n in _items) {
        n.unread = false;
      }
    });
    ref.read(apiClientProvider).send('POST', '/notifications/read-all').catchError((_) => null);
  }

  @override
  Widget build(BuildContext context) {
    final unread = _items.where((n) => n.unread).length;
    final today = _items.where((n) => n.today).toList();
    final earlier = _items.where((n) => !n.today).toList();
    Widget label(String t) => Padding(padding: const EdgeInsets.only(left: 2), child: T(t, size: 12, w: 800, ls: 0.12, color: kSub));
    return NScreen(
      headerHeight: 84,
      onRefresh: _load,
      header: TopBar(
        title: 'Notifications',
        titleSize: 19,
        sub: unread == 0 ? 'All caught up' : '$unread unread',
        actions: [
          AnimatedOpacity(
            opacity: unread == 0 ? 0.35 : 1,
            duration: const Duration(milliseconds: 200),
            child: LinkButton('Mark all read', size: 14, onTap: unread == 0 ? null : _readAll),
          ),
          IconSquare('ke49345', onTap: () => go(context, 'NotifSettings')),
        ],
      ),
      slivers: [
        box(
          VStack(gap: 12, [
            if (today.isNotEmpty) label('TODAY'),
            for (final n in today) _row(n),
            if (earlier.isNotEmpty) ...[const SizedBox(height: 8), label('EARLIER')],
            for (final n in earlier) _row(n),
            if (_items.isEmpty)
              const Padding(padding: EdgeInsets.only(top: 80), child: T('You’re all caught up', size: 15, w: 700, color: kSub, align: TextAlign.center)),
          ]),
          t: 6,
          b: 20,
        ),
      ],
    );
  }

  Widget _row(_N n) => Dismissible(
        key: ObjectKey(n),
        direction: DismissDirection.endToStart,
        onDismissed: (_) {
          HapticFeedback.mediumImpact();
          setState(() => _items.remove(n));
        },
        background: Container(
          alignment: Alignment.centerRight,
          padding: const EdgeInsets.only(right: 24),
          decoration: BoxDecoration(color: const Color(0xFFD64545), borderRadius: BorderRadius.circular(20)),
          child: const T('Clear', size: 15, w: 700, color: Colors.white),
        ),
        child: Tap(
          scale: 0.98,
          onTap: () => _open(n),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 250),
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: n.alert ? const Color(0xFFFFF8EF) : Colors.white,
              borderRadius: BorderRadius.circular(20),
              border: n.alert ? Border.all(color: const Color(0xFFF3DFC6)) : null,
              boxShadow: [sh(0, 6, 18, const Color(0x0F10243E))],
            ),
            child: Stack(clipBehavior: Clip.none, children: [
              Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Container(
                  width: 42,
                  height: 42,
                  decoration: BoxDecoration(color: n.bg, borderRadius: BorderRadius.circular(12)),
                  child: Center(child: Sv(n.icon, size: 20, color: n.fg)),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Expanded(child: T(n.title, size: 15, w: 800)),
                      const SizedBox(width: 8),
                      T(n.time, size: 12, color: kMuted),
                    ]),
                    SizedBox(height: n.alert ? 3 : 2),
                    T(n.body, size: n.alert ? 14 : 13, lh: 1.45, color: n.alert ? const Color(0xFF33445C) : kBody),
                  ]),
                ),
              ]),
              if (!n.alert)
                Positioned(
                  top: 0,
                  left: -4,
                  child: AnimatedOpacity(
                    opacity: n.unread ? 1 : 0,
                    duration: const Duration(milliseconds: 250),
                    child: Container(width: 8, height: 8, decoration: const BoxDecoration(shape: BoxShape.circle, color: Color(0xFF2C5A97))),
                  ),
                ),
            ]),
          ),
        ),
      );
}

class NotifSettingsScreen extends StatefulWidget {
  const NotifSettingsScreen({super.key});

  @override
  State<NotifSettingsScreen> createState() => _NotifSettingsScreenState();
}

class _NotifSettingsScreenState extends State<NotifSettingsScreen> {
  final Map<String, bool> _on = {'Refill reminders': true, 'Dose reminders': true, 'Lab reports': true, 'Offers and savings': false};
  final Map<String, TimeOfDay> _times = {
    'Morning': const TimeOfDay(hour: 9, minute: 0),
    'Afternoon': const TimeOfDay(hour: 14, minute: 0),
    'Night': const TimeOfDay(hour: 21, minute: 30),
  };
  final Set<String> _via = {'Push', 'WhatsApp'};
  bool _quiet = true;

  String _fmt(TimeOfDay t) {
    final h = t.hourOfPeriod == 0 ? 12 : t.hourOfPeriod;
    return '$h:${t.minute.toString().padLeft(2, '0')} ${t.period == DayPeriod.am ? 'AM' : 'PM'}';
  }

  void _shift(String k, int mins) {
    HapticFeedback.selectionClick();
    final t = _times[k]!;
    final total = (t.hour * 60 + t.minute + mins) % (24 * 60);
    setState(() => _times[k] = TimeOfDay(hour: total ~/ 60, minute: total % 60));
  }

  Future<void> _pick(String k) async {
    HapticFeedback.selectionClick();
    var t = _times[k]!;
    await showCupertinoModalPopup<void>(
      context: context,
      builder: (c) => Container(
        height: 300,
        decoration: const BoxDecoration(color: Colors.white, borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
        child: SafeArea(
          top: false,
          child: Column(children: [
            Row(children: [
              const SizedBox(width: 20),
              T('$k dose', size: 16, w: 800),
              const Spacer(),
              CupertinoButton(
                child: const T('Done', size: 16, w: 700, color: kSapphire),
                onPressed: () {
                  setState(() => _times[k] = t);
                  Navigator.pop(c);
                },
              ),
            ]),
            Expanded(
              child: CupertinoDatePicker(
                mode: CupertinoDatePickerMode.time,
                minuteInterval: 5,
                initialDateTime: DateTime(2026, 1, 1, t.hour, t.minute - t.minute % 5),
                onDateTimeChanged: (d) {
                  HapticFeedback.selectionClick();
                  t = TimeOfDay(hour: d.hour, minute: d.minute);
                },
              ),
            ),
          ]),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    Widget label(String t) => Padding(padding: const EdgeInsets.fromLTRB(4, 0, 0, 8), child: T(t, size: 12, w: 800, ls: 0.12, color: kSub));
    Widget toggle(String title, String sub, {String? tag}) => NRow(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
          leading: null,
          title: title,
          sub: sub,
          trailing: tag != null
              ? Row(mainAxisSize: MainAxisSize.min, children: [Pill(tag, h: 24, padX: 9, w: 800), const SizedBox(width: 10), NSwitch(value: true, onChanged: (_) => toast(context, 'Order updates are always on'))])
              : NSwitch(value: _on[title]!, onChanged: (v) => setState(() => _on[title] = v)),
          onTap: tag != null ? () => toast(context, 'Order updates are always on') : () => setState(() => _on[title] = !_on[title]!),
        );
    Widget time(String k, String icon) => Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          child: Row(children: [
            Container(
              width: 40,
              height: 40,
              decoration: BoxDecoration(color: const Color(0xFFEEF3FA), borderRadius: BorderRadius.circular(12)),
              child: Center(child: Sv(icon, size: 19, color: kSapphire)),
            ),
            const SizedBox(width: 12),
            Expanded(child: T(k, size: 15, w: 700)),
            Container(
              height: 36,
              decoration: BoxDecoration(color: const Color(0xFFEEF3FA), borderRadius: BorderRadius.circular(999)),
              child: Row(children: [
                Tap(haptic: false, scale: 0.85, onTap: () => _shift(k, -15), child: const SizedBox(width: 34, height: 36, child: Center(child: Sv('k1e581f', size: 14, color: kSapphire)))),
                Tap(
                  haptic: false,
                  scale: 0.95,
                  onTap: () => _pick(k),
                  child: SizedBox(width: 74, child: T(_fmt(_times[k]!), size: 14, w: 700, color: kSapphire, align: TextAlign.center)),
                ),
                Tap(haptic: false, scale: 0.85, onTap: () => _shift(k, 15), child: const SizedBox(width: 34, height: 36, child: Center(child: Sv('kafd43e', size: 14, color: kSapphire)))),
              ]),
            ),
          ]),
        );
    return NScreen(
      headerHeight: 80,
      header: const TopBar(title: 'Notification settings', titleSize: 19),
      slivers: [
        box(
          VStack(gap: 18, [
            Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              label('WHAT TO SEND'),
              NGroup(inset: 16, [
                toggle('Order updates', 'Verification, packing and delivery', tag: 'Always on'),
                toggle('Refill reminders', '3 days before a medicine runs out'),
                toggle('Dose reminders', 'A nudge at each dose time'),
                toggle('Lab reports', 'When a new report is ready'),
                toggle('Offers and savings', 'Occasional, never more than once a week'),
              ]),
            ]),
            AnimatedSize(
              duration: const Duration(milliseconds: 300),
              curve: Curves.easeOutCubic,
              child: _on['Dose reminders']!
                  ? Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                      label('DOSE TIMES'),
                      NGroup(inset: 68, [time('Morning', 'kafb59a'), time('Afternoon', 'kafb59a'), time('Night', 'k7fb6c0')]),
                    ])
                  : const SizedBox(width: double.infinity),
            ),
            Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              label('HOW TO REACH YOU'),
              Row(children: [
                for (final v in const ['Push', 'SMS', 'WhatsApp']) ...[
                  if (v != 'Push') const SizedBox(width: 8),
                  Expanded(
                    child: Choice(
                      v,
                      h: 44,
                      radius: 14,
                      selected: _via.contains(v),
                      onTap: () => setState(() {
                        if (_via.contains(v)) {
                          if (_via.length > 1) _via.remove(v);
                        } else {
                          _via.add(v);
                        }
                      }),
                    ),
                  ),
                ],
              ]),
            ]),
            NGroup(inset: 68, [
              NRow(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                leading: Container(
                  width: 40,
                  height: 40,
                  decoration: BoxDecoration(color: const Color(0xFFEEF3FA), borderRadius: BorderRadius.circular(12)),
                  child: const Center(child: Sv('k7fb6c0', size: 19, color: kSapphire)),
                ),
                title: 'Quiet hours',
                sub: '10 PM to 7 AM, except delivery updates',
                trailing: NSwitch(value: _quiet, onChanged: (v) => setState(() => _quiet = v)),
                onTap: () => setState(() => _quiet = !_quiet),
              ),
            ]),
          ]),
          t: 4,
          b: 20,
        ),
      ],
    );
  }
}
