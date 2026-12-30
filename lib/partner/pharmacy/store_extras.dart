import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/data/api_exception.dart';
import '../../core/providers.dart';
import '../../native/kit/kit.dart';
import '../order_alert.dart';
import 'pharmacy_data.dart';

/// How long "Pause new orders" can be set for, in minutes.
const pauseChoices = [15, 30, 60];

/// "23 min" / "1 h 5 min" left until [until].
String timeLeft(DateTime until, DateTime now) {
  final m = (until.toUtc().difference(now.toUtc()).inSeconds / 60).ceil();
  if (m < 60) return tr('{0} min').replaceAll('{0}', '${m < 1 ? 1 : m}');
  return tr('{0} h {1} min').replaceAll('{0}', '${m ~/ 60}').replaceAll('{1}', '${m % 60}');
}

String _clock(DateTime t) {
  final l = t.toLocal();
  return '${l.hour.toString().padLeft(2, '0')}:${l.minute.toString().padLeft(2, '0')}';
}

/// Pauses new orders (or resumes them); refreshes the store. Returns
/// whether it worked; says what went wrong otherwise.
Future<bool> setStorePause(BuildContext context, WidgetRef ref, int? minutes) async {
  try {
    final repo = ref.read(pharmacyRepoProvider);
    if (minutes == null) {
      await repo.resume();
    } else {
      await repo.pause(minutes);
    }
    ref.invalidate(storeSettingsProvider);
    if (context.mounted) {
      toast(context, minutes == null ? 'New orders are on again' : tr('New orders paused for {0} min').replaceAll('{0}', '$minutes'));
    }
    return true;
  } catch (e) {
    if (context.mounted) {
      final missing = e is ApiException && const {404, 501}.contains(e.status);
      toast(context, missing ? 'Pausing isn’t available yet. Close the store instead.' : friendlyError(e));
    }
    return false;
  }
}

/// The sheet behind the Orders header's pause button and the Store tab's
/// row: pause for 15, 30 or 60 minutes, or resume.
Future<void> showPauseSheet(BuildContext context, WidgetRef ref) async {
  final now = ref.read(clockProvider)();
  final until = storePausedUntil(ref.read(storeSettingsProvider).valueOrNull, now);
  final picked = await showAppSheet<int>(
    context,
    title: until == null ? 'Pause new orders' : 'New orders are paused',
    subtitle: until == null
        ? 'Busy at the counter? Customers can’t send you new orders for a while. Orders you have keep going.'
        : tr('Until {0} ({1} left).').replaceAll('{0}', _clock(until)).replaceAll('{1}', timeLeft(until, now)),
    builder: (c, sc) => SheetList(controller: sc, padding: const EdgeInsets.fromLTRB(20, 4, 20, 24), children: [
      NGroup(inset: 16, [
        for (final m in pauseChoices)
          NRow(
            leading: const _Tile(Icons.pause_circle_outline_rounded),
            title: tr(until == null ? 'Pause for {0} min' : 'Pause {0} min from now').replaceAll('{0}', '$m'),
            onTap: () => Navigator.of(c).pop(m),
          ),
      ]),
      if (until != null) ...[
        const SizedBox(height: 16),
        PrimaryButton('Resume new orders', onTap: () => Navigator.of(c).pop(0)),
      ],
    ]),
  );
  if (picked == null || !context.mounted) return;
  await setStorePause(context, ref, picked == 0 ? null : picked);
}

/// Across the Orders tab while new orders are paused: the time left and
/// Resume.
class PauseBanner extends ConsumerWidget {
  const PauseBanner({super.key, required this.until, required this.now});
  final DateTime until;
  final DateTime now;

  @override
  Widget build(BuildContext context, WidgetRef ref) => Card2(
        color: kAmberSoft,
        shadow: null,
        border: Border.all(color: kAmberLine),
        padding: const EdgeInsets.fromLTRB(14, 10, 6, 10),
        child: Row(children: [
          const Icon(Icons.pause_circle_filled_rounded, color: kAmber, size: 24),
          const SizedBox(width: 10),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              const T('New orders paused', size: 14, w: 800, color: kInk),
              T(tr('{0} left · until {1}').replaceAll('{0}', timeLeft(until, now)).replaceAll('{1}', _clock(until)), size: 13, color: kInk2),
            ]),
          ),
          LinkButton('Resume', size: 14, onTap: () => setStorePause(context, ref, null)),
        ]),
      );
}

/// Today at the store, at the top of the Store tab: orders, delivered,
/// money in, and how fast prescriptions are verified and packed. Hidden
/// when the server has no numbers.
class StoreTodayCard extends ConsumerWidget {
  const StoreTodayCard({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final value = ref.watch(storeStatsProvider);
    final s = value.valueOrNull;
    if (s == null) {
      if (value.hasError) return const SizedBox.shrink();
      return const SkeletonCard(lines: 2);
    }
    String mins(double? m) => m == null || m <= 0 ? '–' : tr('{0} min').replaceAll('{0}', m < 10 ? m.toStringAsFixed(1).replaceAll('.0', '') : '${m.round()}');
    final stopped = s.cancelled + s.rejected;
    return Card2(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 16),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(children: [
          const Expanded(child: T('Today', size: 16, w: 800)),
          T(rupees(s.revenue), size: 18, w: 800, color: kGreen),
        ]),
        const T('Money from delivered orders', size: 12, color: kSub, align: TextAlign.end),
        const SizedBox(height: 14),
        Row(children: [
          _Stat(value: '${s.orders}', label: 'Orders'),
          _Stat(value: '${s.delivered}', label: 'Delivered', color: kGreen),
          _Stat(value: '$stopped', label: 'Cancelled or rejected', color: stopped > 0 ? kRed : kInk),
        ]),
        Container(height: 1, margin: const EdgeInsets.symmetric(vertical: 12), color: kLine),
        Row(children: [
          _Stat(value: mins(s.avgVerifyMinutes), label: 'To verify, on average'),
          _Stat(value: mins(s.avgPackMinutes), label: 'To pack, on average'),
        ]),
      ]),
    );
  }
}

class _Stat extends StatelessWidget {
  const _Stat({required this.value, required this.label, this.color = kInk});
  final String value;
  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) => Expanded(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          T(value, size: 20, w: 800, color: color),
          T(label, size: 12, color: kSub, lh: 1.3),
        ]),
      );
}

/// The Store tab's rows for the new-order alert: the tone (tap to hear
/// it), vibration, and whether it rings until the order is opened. Kept on
/// this device.
class AlertSettingsGroup extends ConsumerWidget {
  const AlertSettingsGroup({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = ref.watch(alertSettingsProvider);
    final set = ref.read(alertSettingsProvider.notifier).set;
    return NGroup(title: 'NEW ORDER ALERT', inset: 16, [
      for (final t in alertTones)
        NRow(
          leading: _Tile(t.$1 == s.tone ? Icons.music_note_rounded : Icons.music_note_outlined),
          title: t.$3,
          sub: t.$1 == s.tone ? 'Tap to hear it' : null,
          trailing: NRadio(value: t.$1 == s.tone),
          onTap: () {
            ref.read(orderAlertProvider).preview(t.$1);
            if (t.$1 != s.tone) set(s.copyWith(tone: t.$1));
          },
        ),
      _SwitchRow(
        icon: Icons.vibration_rounded,
        title: 'Vibrate',
        sub: 'Also vibrate this device',
        value: s.vibrate,
        onChanged: (v) => set(s.copyWith(vibrate: v)),
      ),
      _SwitchRow(
        icon: Icons.repeat_rounded,
        title: 'Ring until opened',
        sub: 'Keeps ringing every few seconds until you open the order',
        value: s.repeat,
        onChanged: (v) => set(s.copyWith(repeat: v)),
      ),
    ]);
  }
}

class _SwitchRow extends StatelessWidget {
  const _SwitchRow({required this.icon, required this.title, required this.sub, required this.value, required this.onChanged});
  final IconData icon;
  final String title;
  final String sub;
  final bool value;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        child: Row(children: [
          _Tile(icon),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              T(title, size: 15, w: 700),
              T(sub, size: 13, color: kSub),
            ]),
          ),
          Semantics(label: tr(title), child: NSwitch(value: value, onChanged: onChanged)),
        ]),
      );
}

class _Tile extends StatelessWidget {
  const _Tile(this.icon);
  final IconData icon;

  @override
  Widget build(BuildContext context) => Container(
        width: 40,
        height: 40,
        decoration: BoxDecoration(color: kBlueTint, borderRadius: BorderRadius.circular(12)),
        child: Icon(icon, size: 20, color: kSapphire),
      );
}
