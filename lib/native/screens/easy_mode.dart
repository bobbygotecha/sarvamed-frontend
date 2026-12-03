import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/data/api_exception.dart';
import '../../core/device/sounds.dart';
import '../../core/providers.dart';
import '../data/doses.dart';
import '../data/emergency.dart';
import '../data/family.dart';
import '../kit/actions.dart';
import '../kit/kit.dart';

/// Easy mode: this phone belongs to one person (often a parent), and the app
/// shows only their medicines for today in large type, with one big button
/// to call family. Kept on the phone.
class EasyMode extends Notifier<int?> {
  static const _key = 'easy_mode_member';

  @override
  int? build() => int.tryParse(ref.read(keyValueStoreProvider).getString(_key) ?? '');

  Future<void> set(int? memberId) async {
    state = memberId;
    final s = ref.read(keyValueStoreProvider);
    memberId == null ? await s.remove(_key) : await s.setString(_key, '$memberId');
  }
}

final easyModeProvider = NotifierProvider<EasyMode, int?>(EasyMode.new);

/// Turns Easy mode on after asking whose phone this is.
Future<void> startEasyMode(BuildContext context, WidgetRef ref) async {
  final family = ref.read(familyProvider).valueOrNull ?? const <Member>[];
  if (family.isEmpty) return;
  final names = [for (final m in family) m.short == 'You' ? 'Me' : m.short];
  final v = await pickOne(context, 'Whose phone is this?', names,
      subtitle: 'Easy mode shows only their medicines, in large text, with one button to call family. You can switch back any time.');
  if (v == null) return;
  await ref.read(easyModeProvider.notifier).set(family[names.indexOf(v)].id);
}

class EasyModeScreen extends ConsumerStatefulWidget {
  const EasyModeScreen({super.key});

  @override
  ConsumerState<EasyModeScreen> createState() => _EasyModeScreenState();
}

class _EasyModeScreenState extends ConsumerState<EasyModeScreen> {
  final _busy = <int>{};

  Future<void> _took(Dose d) async {
    if (!_busy.add(d.id)) return;
    setState(() {});
    HapticFeedback.heavyImpact();
    Sounds.success();
    try {
      await ref.read(dosesProvider.notifier).act(d, 'taken');
    } catch (e) {
      if (mounted) toast(context, friendlyError(e));
    } finally {
      _busy.remove(d.id);
      if (mounted) setState(() {});
    }
  }

  Future<void> _exit() async {
    final ok = await confirm(context, 'Leave Easy mode?', 'The full SarvaMed app comes back on this phone.', ok: 'Leave');
    if (ok) await ref.read(easyModeProvider.notifier).set(null);
  }

  String _hello() {
    final h = DateTime.now().hour;
    return h < 12 ? 'Good morning' : (h < 17 ? 'Good afternoon' : 'Good evening');
  }

  @override
  Widget build(BuildContext context) {
    final id = ref.watch(easyModeProvider);
    final family = ref.watch(familyProvider).valueOrNull ?? const <Member>[];
    final me = family.where((m) => m.id == id).firstOrNull;
    final doses = (ref.watch(dosesProvider).valueOrNull ?? const <Dose>[]).where((d) => d.memberId == id).toList();
    final card = id == null ? null : ref.watch(emergencyProvider(id)).valueOrNull;
    final callee = card?.contacts.firstOrNull;
    final left = doses.where((d) => !d.done).toList();
    final pad = MediaQuery.paddingOf(context);
    // Easy mode is meant to be read without glasses: a fixed, generous size.
    return MediaQuery(
      data: MediaQuery.of(context).copyWith(textScaler: const TextScaler.linear(1.15)),
      child: Scaffold(
        backgroundColor: kBg,
        body: ListView(
          padding: EdgeInsets.fromLTRB(20, pad.top + 16, 20, pad.bottom + 24),
          children: [
            Row(children: [
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  T(_hello(), size: 17, w: 600, color: kSub),
                  T(me == null ? 'Hello' : (me.isSelf ? me.firstName : me.short), size: 34, w: 800, ls: -0.02),
                ]),
              ),
              Tap(
                scale: 0.9,
                label: 'Leave Easy mode',
                onTap: _exit,
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                  decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(999), border: Border.all(color: kLine)),
                  child: const T('Full app', size: 13, w: 700, color: kSub),
                ),
              ),
            ]),
            const SizedBox(height: 20),
            Container(
              padding: const EdgeInsets.all(18),
              decoration: BoxDecoration(
                color: left.isEmpty ? kGreenTint : kSky,
                borderRadius: BorderRadius.circular(24),
              ),
              child: Row(children: [
                Icon(left.isEmpty ? CupertinoIcons.checkmark_seal_fill : CupertinoIcons.clock_fill,
                    size: 34, color: left.isEmpty ? kGreen : kSapphire),
                const SizedBox(width: 14),
                Expanded(
                  child: T(
                    doses.isEmpty
                        ? 'No medicines today'
                        : left.isEmpty
                            ? 'All medicines taken today. Well done!'
                            : '${left.length} ${left.length == 1 ? 'medicine' : 'medicines'} left today',
                    size: 21,
                    w: 800,
                    lh: 1.25,
                    color: left.isEmpty ? kGreen : kSapphire,
                  ),
                ),
              ]),
            ),
            const SizedBox(height: 18),
            for (final d in doses) ...[
              _dose(d),
              const SizedBox(height: 14),
            ],
            const SizedBox(height: 10),
            if (callee != null)
              Tap(
                scale: 0.97,
                label: 'Call ${callee.$1}',
                onTap: () => call(callee.$3.replaceAll(' ', '')),
                child: Container(
                  height: 76,
                  decoration: BoxDecoration(color: kGreen, borderRadius: BorderRadius.circular(24), boxShadow: [sh(0, 10, 24, kInk12)]),
                  child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                    const Icon(CupertinoIcons.phone_fill, size: 28, color: Colors.white),
                    const SizedBox(width: 12),
                    T('Call ${callee.$1.split(' ').first}', size: 22, w: 800, color: Colors.white),
                  ]),
                ),
              ),
            const SizedBox(height: 14),
            Tap(
              scale: 0.97,
              label: 'Call an ambulance, 108',
              onTap: () async {
                final ok = await confirm(context, 'Call 108?', 'This calls the national ambulance service.', ok: 'Call');
                if (ok) call('108');
              },
              child: Container(
                height: 60,
                decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(20), border: Border.all(color: const Color(0xFFF2CFCC), width: 1.5)),
                child: const Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                  Icon(CupertinoIcons.staroflife_fill, size: 22, color: kRed),
                  SizedBox(width: 10),
                  T('Emergency · 108', size: 19, w: 800, color: kRed),
                ]),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _dose(Dose d) {
    final done = d.done;
    final busy = _busy.contains(d.id);
    return AnimatedContainer(
      duration: const Duration(milliseconds: 250),
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: done ? const Color(0xFFF3F6F4) : Colors.white,
        borderRadius: BorderRadius.circular(24),
        boxShadow: done ? null : softShadow,
        border: d.status == 'due' ? Border.all(color: kSapphire, width: 2) : null,
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(children: [
          T(d.time, size: 20, w: 800, color: done ? kMuted : kSapphire),
          const Spacer(),
          if (done)
            Row(children: [
              Icon(d.status == 'taken' ? CupertinoIcons.checkmark_circle_fill : CupertinoIcons.minus_circle_fill,
                  size: 24, color: d.status == 'taken' ? kGreen : kMuted),
              const SizedBox(width: 6),
              T(d.status == 'taken' ? 'Taken' : 'Skipped', size: 17, w: 800, color: d.status == 'taken' ? kGreen : kMuted),
            ]),
        ]),
        const SizedBox(height: 6),
        T(d.name, size: 24, w: 800, lh: 1.2, color: done ? kSub : kInk),
        T('${d.amount} · ${d.how}', size: 17, lh: 1.4, color: kSub),
        if (!done) ...[
          const SizedBox(height: 14),
          Tap(
            scale: 0.97,
            label: 'I took ${d.name}',
            onTap: busy ? null : () => _took(d),
            child: Container(
              height: 64,
              decoration: BoxDecoration(color: kSapphire, borderRadius: BorderRadius.circular(18)),
              child: Center(
                child: busy
                    ? const CupertinoActivityIndicator(color: Colors.white)
                    : const Row(mainAxisSize: MainAxisSize.min, children: [
                        Icon(CupertinoIcons.checkmark_alt, size: 26, color: Colors.white),
                        SizedBox(width: 10),
                        T('I took it', size: 21, w: 800, color: Colors.white),
                      ]),
              ),
            ),
          ),
        ],
      ]),
    );
  }
}
