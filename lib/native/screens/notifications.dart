import 'dart:async';
import 'dart:convert';

import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/api/api_client.dart';
import '../../core/data/key_value_store.dart';
import '../../core/live_config.dart';
import '../../core/i18n.dart';
import '../../core/providers.dart';
import '../data/app_link.dart';
import '../data/format.dart';
import '../data/session.dart';
import '../kit/kit.dart';
import '../nav.dart';

/// One notification from the server, with how it looks and where it leads.
class _N {
  _N({
    required this.id,
    required this.icon,
    required this.bg,
    required this.fg,
    required this.title,
    required this.time,
    required this.body,
    required this.target,
    required this.today,
    this.orderId,
    this.recordLink,
    this.alert = false,
    this.unread = true,
  });
  final int id;
  final String icon;
  final Color bg;
  final Color fg;
  final String title;
  final String time;
  final String body;
  final String? target;
  final String? orderId;

  /// `sarvamed://records/{id}` or `.../analysis`: opens that record.
  final String? recordLink;
  final bool alert;
  final bool today;
  bool unread;

  /// Builds one from the server's row. Its kind picks the look; its
  /// deeplink (or, failing that, its kind) picks the screen.
  factory _N.from(Map m, DateTime now) {
    final kind = '${m['kind'] ?? m['type'] ?? ''}';
    final link = Uri.tryParse('${m['deeplink'] ?? ''}');
    final host = link?.host ?? '';
    final seg = (link?.pathSegments ?? const <String>[]).where((e) => e.isNotEmpty).firstOrNull;
    final at = DateTime.tryParse('${m['createdAt'] ?? ''}')?.toLocal();
    final missed = kind == 'missed_dose' || kind == 'adherence_low';
    final amber = missed || kind.startsWith('dose') || kind.contains('refill');
    final green = kind.startsWith('record') || kind.startsWith('report') || kind.startsWith('lab') || kind.startsWith('consultation') || kind == 'lab_report';
    final (icon, bg, fg) = amber
        ? (kind.contains('refill') ? 'kaac9a5' : 'kc26bd9', kAmberTint, kAmber)
        : green
            ? ((kind.contains('report') || kind.startsWith('record') ? 'k5e70c7' : 'k5152ef'), kGreenTint, kGreen)
            : (kind.startsWith('offer') ? 'k92aada' : 'k99e6c9', kBlueTint, kSapphire);
    String? target = switch (host) {
      'doses' || 'medications' => kind.contains('refill') ? 'Refill' : 'DoseTracker',
      'orders' => 'Orders',
      'consultations' => 'Consults',
      'lab-bookings' => 'LabHome', // i18n: keep
      'wallet' => 'Wallet',
      'records' => 'Records',
      'cart' => 'RxCart',
      'refill' => 'Refill',
      _ => null,
    };
    target ??= switch (kind) {
      _ when kind.startsWith('report') || kind.startsWith('record') || kind == 'lab_report' || kind == 'lab.report' => 'Records',
      _ when kind.startsWith('lab') => 'LabHome',
      _ when kind.startsWith('consultation') => 'Consults',
      _ when kind.startsWith('prescription') || kind.startsWith('payment') || kind == 'order_update' => 'Orders',
      _ when kind.startsWith('wallet') => 'Wallet',
      _ when kind.startsWith('referral') => 'Referral',
      _ when kind.startsWith('offer') => 'Search',
      _ when kind.startsWith('support') => 'Help',
      _ when kind.contains('refill') => 'Refill',
      _ when kind.startsWith('dose') || missed => 'DoseTracker',
      _ => null,
    };
    return _N(
      id: int.tryParse('${m['id']}') ?? 0,
      icon: icon,
      bg: bg,
      fg: fg,
      title: '${m['title'] ?? ''}',
      body: '${m['body'] ?? ''}',
      time: at == null ? '' : _when(at, now),
      today: at != null && at.year == now.year && at.month == now.month && at.day == now.day,
      target: target,
      orderId: host == 'orders' ? seg : null,
      recordLink: host == 'records' && seg != null ? '${m['deeplink']}' : null,
      alert: missed,
      unread: m['read'] != true,
    );
  }
}

String _when(DateTime at, DateTime now) {
  final d = now.difference(at);
  if (d.inMinutes < 1) return tr('Now');
  if (d.inMinutes < 60) return '${d.inMinutes} ${tr('min')}';
  final sameDay = at.year == now.year && at.month == now.month && at.day == now.day;
  if (sameDay) return '${at.hour % 12 == 0 ? 12 : at.hour % 12}:${at.minute.toString().padLeft(2, '0')} ${at.hour < 12 ? 'AM' : 'PM'}';
  if (d.inDays < 2) return tr('Yesterday');
  if (d.inDays < 7) return tr(const ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'][at.weekday - 1]);
  return shortDate(at.toIso8601String());
}

class NotificationsScreen extends ConsumerStatefulWidget {
  const NotificationsScreen({super.key});

  @override
  ConsumerState<NotificationsScreen> createState() => _NotificationsScreenState();
}

class _NotificationsScreenState extends ConsumerState<NotificationsScreen> {
  static const _clearedKey = 'notifications_cleared';
  List<_N> _items = const [];
  bool _loading = true;
  bool _failed = false;

  Set<int> get _cleared {
    try {
      final raw = ref.read(keyValueStoreProvider).getString(_clearedKey);
      return raw == null ? <int>{} : {for (final e in jsonDecode(raw) as List) e as int};
    } catch (_) {
      return <int>{};
    }
  }

  void _clear(_N n) {
    setState(() => _items = [for (final i in _items) if (i != n) i]);
    // The server has no delete, so a cleared one is remembered here.
    final ids = (_cleared..add(n.id)).toList();
    ref.read(keyValueStoreProvider).setString(_clearedKey, jsonEncode(ids.length > 300 ? ids.sublist(ids.length - 300) : ids));
    if (n.unread) ref.read(apiClientProvider).send('POST', '/notifications/${n.id}/read').catchError((_) => null);
  }

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    if (_items.isEmpty && !_loading) setState(() => _loading = true);
    try {
      final data = await ref.read(apiClientProvider).getMap('/notifications');
      final now = clock();
      final gone = _cleared;
      final list = [
        for (final m in (data['items'] as List? ?? const []))
          if (m is Map) _N.from(m, now)
      ].where((n) => !gone.contains(n.id)).toList();
      if (!mounted) return;
      setState(() {
        _items = list;
        _loading = false;
        _failed = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _failed = _items.isEmpty;
      });
    }
  }

  void _open(_N n) {
    if (n.unread) {
      setState(() => n.unread = false);
      ref.read(apiClientProvider).send('POST', '/notifications/${n.id}/read').catchError((_) => null);
    }
    if (n.orderId != null) lastOrderId = n.orderId;
    if (n.recordLink case final link?) {
      // One record (a report that was read): opens it, or its analysis.
      resolveAppLink(context, ref, link: link).then((screen) {
        if (screen != null && mounted) go(context, screen);
      });
      return;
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
    return NScreen(
      headerHeight: 84,
      onRefresh: _load,
      header: TopBar(
          glass: true,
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
            if (today.isNotEmpty) Label('TODAY', padding: const EdgeInsets.only(left: 2)),
            for (final n in today) _row(n),
            if (earlier.isNotEmpty) ...[const SizedBox(height: 8), Label('EARLIER', padding: const EdgeInsets.only(left: 2))],
            for (final n in earlier) _row(n),
            if (_loading && _items.isEmpty)
              const Padding(padding: EdgeInsets.only(top: 80), child: Center(child: CupertinoActivityIndicator()))
            else if (_failed)
              Padding(
                  padding: const EdgeInsets.only(top: 80),
                  child: Column(children: [
                    const T('Couldn’t load your notifications', size: 15, w: 700, color: kSub, align: TextAlign.center),
                    const SizedBox(height: 10),
                    LinkButton('Try again', size: 15, onTap: _load),
                  ]))
            else if (_items.isEmpty)
              const Padding(
                  padding: EdgeInsets.only(top: 80),
                  child: T('You’re all caught up', size: 15, w: 700, color: kSub, align: TextAlign.center)),
          ]),
          t: 6,
          b: 20,
        ),
      ],
    );
  }

  Widget _row(_N n) => Swipe(
        id: n,
        label: 'Clear',
        icon: Icons.close_rounded,
        onSwipe: () => _clear(n),
        child: Tap(
          scale: 0.98,
          onTap: () => _open(n),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 250),
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: n.alert ? const Color(0xFFFFF8EF) : Colors.white,
              borderRadius: BorderRadius.circular(20),
              border: n.alert ? Border.all(color: kAmberLine) : null,
              boxShadow: cardShadow,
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
                    T(n.body, size: n.alert ? 14 : 13, lh: 1.45, color: n.alert ? kInk2 : kBody),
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
                    child: Container(width: 8, height: 8, decoration: const BoxDecoration(shape: BoxShape.circle, color: kAzure)),
                  ),
                ),
            ]),
          ),
        ),
      );
}

class NotifSettingsScreen extends ConsumerStatefulWidget {
  const NotifSettingsScreen({super.key});

  @override
  ConsumerState<NotifSettingsScreen> createState() => _NotifSettingsScreenState();
}

class _NotifSettingsScreenState extends ConsumerState<NotifSettingsScreen> {
  final Map<String, bool> _on = {
    'Refill reminders': true,
    'Dose reminders': true,
    'Family missed doses': true,
    'Doctor consults': true,
    'Lab reports': true,
    'Offers and savings': false,
    'Show medicine names on the lock screen': false,
  };
  final Map<String, TimeOfDay> _times = {
    'Morning': const TimeOfDay(hour: 9, minute: 0),
    'Afternoon': const TimeOfDay(hour: 14, minute: 0),
    'Night': const TimeOfDay(hour: 21, minute: 30),
  };
  final Set<String> _via = {'Push', 'WhatsApp'};
  bool _quiet = true;

  /// Each toggle's field in `/notification-preferences`.
  static const _keys = {
    'Refill reminders': 'reminders',
    'Dose reminders': 'doseReminders',
    'Family missed doses': 'caregiverAlerts',
    'Doctor consults': 'consultations',
    'Lab reports': 'labReports',
    'Offers and savings': 'offers',
    'Show medicine names on the lock screen': 'showHealthDetailsOnLockScreen',
  };

  /// Dose times and channels: kept on the phone too, so they hold offline
  /// and while the server doesn't store them yet.
  static const _timesKey = 'dose_times';
  static const _viaKey = 'notify_channels';
  Timer? _timesSave;

  static String _hhmm(TimeOfDay t) => '${t.hour.toString().padLeft(2, '0')}:${t.minute.toString().padLeft(2, '0')}';
  static TimeOfDay? _parse(Object? v) {
    final m = RegExp(r'^(\d{1,2}):(\d{2})$').firstMatch('${v ?? ''}');
    return m == null ? null : TimeOfDay(hour: int.parse(m[1]!) % 24, minute: int.parse(m[2]!) % 60);
  }

  void _applyTimes(Object? raw) {
    if (raw is! Map) return;
    for (final (k, f) in const [('Morning', 'morning'), ('Afternoon', 'afternoon'), ('Night', 'night')]) {
      final t = _parse(raw[f]);
      if (t != null) _times[k] = t;
    }
  }

  void _applyVia(Object? raw) {
    if (raw is! List || raw.isEmpty) return;
    final next = {
      for (final c in raw)
        switch ('$c') { 'push' => 'Push', 'sms' => 'SMS', 'whatsapp' => 'WhatsApp', _ => '' }
    }..remove('');
    if (next.isNotEmpty) {
      _via
        ..clear()
        ..addAll(next);
    }
  }

  Map<String, String> get _timesJson =>
      {'morning': _hhmm(_times['Morning']!), 'afternoon': _hhmm(_times['Afternoon']!), 'night': _hhmm(_times['Night']!)};
  /// Push, SMS and WhatsApp, as far as each is live.
  List<String> get _channels {
    final live = ref.read(liveConfigProvider);
    return [
      if (live.on(Feature.notifyPush)) 'Push',
      if (live.on(Feature.notifySms)) 'SMS',
      if (live.on(Feature.notifyWhatsapp)) 'WhatsApp',
    ];
  }

  /// Only channels that are live are saved.
  List<String> get _viaJson => [for (final v in _via) if (_channels.contains(v)) v.toLowerCase()];

  /// Saves times a moment after the last change (the ± buttons fire often).
  void _saveTimes() {
    _timesSave?.cancel();
    _timesSave = Timer(const Duration(milliseconds: 800), () {
      _kv.setString(_timesKey, jsonEncode(_timesJson));
      if (!_sample) _api.send('PATCH', '/notification-preferences', body: {'doseTimes': _timesJson}).catchError((_) => null);
    });
  }

  void _saveVia() {
    _kv.setString(_viaKey, jsonEncode(_viaJson));
    if (!_sample) _api.send('PATCH', '/notification-preferences', body: {'channels': _viaJson}).catchError((_) => null);
  }

  @override
  void dispose() {
    // Leaving within a moment of a change: save it now.
    if (_timesSave?.isActive ?? false) {
      _timesSave!.cancel();
      final body = {'doseTimes': _timesJson};
      _kv.setString(_timesKey, jsonEncode(_timesJson));
      if (!_sample) _api.send('PATCH', '/notification-preferences', body: body).catchError((_) => null);
    }
    super.dispose();
  }

  late final KeyValueStore _kv;
  late final ApiClient _api;
  late final bool _sample;

  @override
  void initState() {
    super.initState();
    _kv = ref.read(keyValueStoreProvider);
    _api = ref.read(apiClientProvider);
    _sample = ref.read(sampleModeProvider);
    final kv = _kv;
    try {
      final t = kv.getString(_timesKey);
      if (t != null) _applyTimes(jsonDecode(t));
      final v = kv.getString(_viaKey);
      if (v != null) _applyVia(jsonDecode(v));
    } catch (_) {}
    if (ref.read(sampleModeProvider)) return;
    ref.read(apiClientProvider).getMap('/notification-preferences').then((p) {
      if (!mounted) return;
      setState(() {
        _applyTimes(p['doseTimes']);
        _applyVia(p['channels']);
        for (final e in _keys.entries) {
          if (p[e.value] is bool) _on[e.key] = p[e.value] as bool;
        }
        final q = p['quietHours'];
        if (q is Map) _quiet = q['enabled'] is bool ? q['enabled'] as bool : '${q['start'] ?? ''}'.isNotEmpty;
      });
    }).catchError((_) {});
  }

  /// Saves one change; puts the switch back if the server says no.
  void _save(Map<String, Object?> body, VoidCallback undo) {
    if (ref.read(sampleModeProvider)) return;
    ref.read(apiClientProvider).send('PATCH', '/notification-preferences', body: body).catchError((_) {
      if (mounted) {
        setState(undo);
        toast(context, 'Couldn’t save. Try again.');
      }
      return null;
    });
  }

  void _set(String t, bool v) {
    setState(() => _on[t] = v);
    _save({_keys[t]!: v}, () => _on[t] = !v);
  }

  void _setQuiet(bool v) {
    setState(() => _quiet = v);
    _save({
      'quietHours': {'enabled': v, 'start': v ? '22:00' : '', 'end': v ? '07:00' : ''}
    }, () => _quiet = !v);
  }

  void _shift(String k, int mins) {
    HapticFeedback.selectionClick();
    final t = _times[k]!;
    final total = (t.hour * 60 + t.minute + mins) % (24 * 60);
    setState(() => _times[k] = TimeOfDay(hour: total ~/ 60, minute: total % 60));
    _saveTimes();
  }

  Future<void> _pick(String k) async {
    final t = await pickTime(context, title: '$k dose', initial: _times[k]!);
    if (t != null) {
      setState(() => _times[k] = t);
      _saveTimes();
    }
  }

  @override
  Widget build(BuildContext context) {
    ref.watch(liveConfigProvider);
    final channels = _channels;
    Widget toggle(String title, String sub, {String? tag}) => NRow(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
          leading: null,
          title: title,
          sub: sub,
          trailing: tag != null
              ? Row(mainAxisSize: MainAxisSize.min, children: [
                  Pill(tag, h: 24, padX: 9, w: 800),
                  const SizedBox(width: 10),
                  NSwitch(value: true, onChanged: (_) => toast(context, 'Order updates are always on'))
                ])
              : NSwitch(value: _on[title]!, onChanged: (v) => _set(title, v)),
          onTap: tag != null ? () => toast(context, 'Order updates are always on') : () => _set(title, !_on[title]!),
        );
    Widget time(String k, String icon) => Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          child: Row(children: [
            IconTile(icon),
            const SizedBox(width: 12),
            Expanded(child: T(k, size: 15, w: 700)),
            Container(
              height: 44,
              decoration: BoxDecoration(color: kBlueTint, borderRadius: BorderRadius.circular(999)),
              child: Row(children: [
                Tap(
                    haptic: false,
                    scale: 0.85,
                    label: '15 minutes earlier',
                    onTap: () => _shift(k, -15),
                    child: const SizedBox(width: 44, height: 44, child: Center(child: Sv('k1e581f', size: 14, color: kSapphire)))),
                Tap(
                  haptic: false,
                  scale: 0.95,
                  onTap: () => _pick(k),
                  child: SizedBox(width: 74, child: T(fmtTime(_times[k]!), size: 14, w: 700, color: kSapphire, align: TextAlign.center)),
                ),
                Tap(
                    haptic: false,
                    scale: 0.85,
                    label: '15 minutes later',
                    onTap: () => _shift(k, 15),
                    child: const SizedBox(width: 44, height: 44, child: Center(child: Sv('kafd43e', size: 14, color: kSapphire)))),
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
              Label('WHAT TO SEND', padding: const EdgeInsets.fromLTRB(4, 0, 0, 8)),
              NGroup(inset: 16, [
                toggle('Order updates', 'Verification, packing and delivery', tag: 'Always on'),
                toggle('Refill reminders', '3 days before a medicine runs out'),
                toggle('Dose reminders', 'A nudge at each dose time'),
                toggle('Family missed doses', 'When someone you care for misses a dose'),
                toggle('Doctor consults', 'Before a consult starts, and when notes are ready'),
                toggle('Lab reports', 'When a new report is ready'),
                toggle('Offers and savings', 'Occasional, never more than once a week'),
              ]),
            ]),
            AnimatedSize(
              duration: const Duration(milliseconds: 300),
              curve: Curves.easeOutCubic,
              child: _on['Dose reminders']!
                  ? Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                      Label('DOSE TIMES', padding: const EdgeInsets.fromLTRB(4, 0, 0, 8)),
                      NGroup(inset: 68, [time('Morning', 'kafb59a'), time('Afternoon', 'kafb59a'), time('Night', 'k7fb6c0')]),
                    ])
                  : const SizedBox(width: double.infinity),
            ),
            Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Label('HOW TO REACH YOU', padding: const EdgeInsets.fromLTRB(4, 0, 0, 8)),
              Row(children: [
                for (final v in channels) ...[
                  if (v != channels.first) const SizedBox(width: 8),
                  Expanded(
                    child: Choice(
                      v,
                      h: 44,
                      radius: 14,
                      selected: _via.contains(v),
                      onTap: () {
                        setState(() {
                          if (_via.contains(v)) {
                            if (_via.where(channels.contains).length > 1) _via.remove(v);
                          } else {
                            _via.add(v);
                          }
                        });
                        _saveVia();
                      },
                    ),
                  ),
                ],
              ]),
            ]),
            NGroup(inset: 68, [
              NRow(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                leading: IconTile('k7fb6c0'),
                title: 'Quiet hours',
                sub: '10 PM to 7 AM, except delivery updates',
                trailing: NSwitch(value: _quiet, onChanged: _setQuiet),
                onTap: () => _setQuiet(!_quiet),
              ),
              toggle('Show medicine names on the lock screen', 'Off: the lock screen only says “You have a reminder”'),
            ]),
          ]),
          t: 4,
          b: 20,
        ),
      ],
    );
  }
}
