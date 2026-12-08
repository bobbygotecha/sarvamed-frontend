import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/data/api_exception.dart';
import '../../core/live_config.dart';
import '../../core/providers.dart';
import '../data/doses.dart';
import '../data/format.dart';
import '../data/family.dart';
import '../data/meds.dart';
import '../data/records.dart';
import '../kit/hero.dart';
import '../kit/kit.dart';
import '../kit/scenes.dart';
import '../nav.dart';

class FamilyHubScreen extends ConsumerStatefulWidget {
  const FamilyHubScreen({super.key});

  @override
  ConsumerState<FamilyHubScreen> createState() => _FamilyHubScreenState();
}

class _FamilyHubScreenState extends ConsumerState<FamilyHubScreen> {

  int _sel = 0;

  List<Member> _members = const [];
  List<Dose> _doses = const [];

  Member? get _m => _sel < _members.length ? _members[_sel] : null;
  List<Dose> _of(Member? m) => [
        for (final d in _doses)
          if (d.memberId == m?.id) d
      ];
  int get _left => _of(_m).where((d) => !d.done).length;
  int get _total => _of(_m).length;
  String get _next {
    final n = _of(_m).where((d) => !d.done).firstOrNull;
    return n == null ? 'Nothing else today' : '${n.name.split(' ').first} at ${n.time}';
  }

  @override
  Widget build(BuildContext context) {
    final family = ref.watch(familyProvider).valueOrNull ?? const <Member>[];
    _members = [...family.where((m) => !m.isSelf), ...family.where((m) => m.isSelf)];
    _doses = ref.watch(dosesProvider).valueOrNull ?? const <Dose>[];
    return NScreen(
      underStatusBar: true,
      darkTop: true,
      extraBottom: 96,
      onRefresh: () async {
        ref.invalidate(familyProvider);
        ref.invalidate(dosesProvider);
        await ref.read(dosesProvider.future);
      },
      slivers: [
        SliverToBoxAdapter(child: _hero(context)),
        box(
          AnimatedSwitcher(
            duration: const Duration(milliseconds: 280),
            switchInCurve: Curves.easeOutCubic,
            transitionBuilder: (c, a) => FadeTransition(
              opacity: a,
              child: SlideTransition(position: Tween(begin: const Offset(0, 0.03), end: Offset.zero).animate(a), child: c),
            ),
            child: KeyedSubtree(key: ValueKey(_sel), child: _today(context)),
          ),
          t: 22,
        ),
      ],
    );
  }

  Widget _hero(BuildContext context) => DarkHero(
        radius: 28,
        padding: const EdgeInsets.fromLTRB(20, 22, 20, 24),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          HeroTitle('Family', sub: fmtLong(clock()), trailing: GlassSquare('kb52136', onTap: () => go(context, 'AddMember'))),
          const SizedBox(height: 20),
          SizedBox(
            height: 92,
            child: TextCap(
                child: ListView(
              scrollDirection: Axis.horizontal,
              physics: const BouncingScrollPhysics(),
              clipBehavior: Clip.none,
              children: [
                for (var i = 0; i < _members.length; i++) ...[if (i > 0) const SizedBox(width: 4), _avatar(i)],
                const SizedBox(width: 4),
                Tap(
                  scale: 0.92,
                  onTap: () => go(context, 'AddMember'),
                  child: SizedBox(
                    width: 74,
                    child: Column(children: [
                      SizedBox(
                        width: 64,
                        height: 64,
                        child: Center(
                          child: Container(
                            width: 52,
                            height: 52,
                            decoration: BoxDecoration(shape: BoxShape.circle, border: Border.all(color: kWhite40, width: 1.5)),
                            child: const Center(child: Sv('kb52136', size: 20, color: Colors.white)),
                          ),
                        ),
                      ),
                      const SizedBox(height: 8),
                      const T('Add', size: 13, w: 600, color: kOnDark),
                    ]),
                  ),
                ),
              ],
            )),
          ),
          if (ref.watch(liveConfigProvider).on(Feature.doseReminders)) ...[
          const SizedBox(height: 18),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
            decoration: BoxDecoration(
              color: kWhite08,
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: kWhite12),
            ),
            child: HStack(gap: 14, [
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(color: kMint16, borderRadius: BorderRadius.circular(14)),
                child: const Center(child: Sv('ked6d41', size: 20, color: kMint)),
              ),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  AnimatedSwitcher(
                    duration: const Duration(milliseconds: 200),
                    child: T(
                      _left == 0 ? 'All $_total doses done today' : '$_left of $_total doses left today',
                      key: ValueKey('$_sel/$_left'),
                      size: 16,
                      w: 800,
                      color: Colors.white,
                    ),
                  ),
                  const SizedBox(height: 2),
                  T(_left == 0 ? 'Nothing else due today' : 'Next: $_next', size: 13, color: kOnDark, ellipsis: true),
                ]),
              ),
              Tap(
                scale: 0.94,
                onTap: () => go(context, 'DoseTracker'),
                child: Container(
                  height: 36,
                  padding: const EdgeInsets.symmetric(horizontal: 14),
                  decoration: BoxDecoration(
                    color: kWhite12,
                    borderRadius: BorderRadius.circular(999),
                    border: Border.all(color: kWhite24),
                  ),
                  alignment: Alignment.center,
                  child: const T('Full day', size: 13, w: 800, color: Colors.white),
                ),
              ),
            ]),
          ),
          ],
        ]),
      );

  Widget _avatar(int i) {
    final m = _members[i];
    final on = i == _sel;
    final ds = _of(m);
    final ini = initials(m.name);
    final Widget face = switch (m.relation) {
      'self' => Container(
          width: 52,
          height: 52,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            gradient: const LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [kAzure, kSapphire]),
            border: Border.all(color: kWhite30, width: 1.5),
          ),
          alignment: Alignment.center,
          child: T(ini, size: 16, w: 800, color: Colors.white),
        ),
      'mother' || 'spouse' => Initials(ini, size: 52, fontSize: 16, bg: kTealPale, fg: kInk),
      _ => Initials(ini, size: 52, fontSize: 16),
    };
    return Tap(
      scale: 0.92,
      haptic: false,
      onTap: () {
        if (_sel == i) return;
        HapticFeedback.selectionClick();
        setState(() => _sel = i);
      },
      child: SizedBox(
        width: 74,
        child: Column(children: [
          SizedBox(
            width: 64,
            height: 64,
            child: Stack(alignment: Alignment.center, children: [
              ProgressRing(
                value: ds.isEmpty ? 0 : ds.where((d) => d.done).length / ds.length,
                size: 64,
                stroke: 3,
                color: kMint,
                track: kWhite14,
              ),
              AnimatedScale(
                scale: on ? 1.06 : 1,
                duration: const Duration(milliseconds: 220),
                curve: Curves.easeOutBack,
                child: AnimatedOpacity(opacity: on ? 1 : 0.55, duration: const Duration(milliseconds: 220), child: face),
              ),
            ]),
          ),
          const SizedBox(height: 8),
          T(m.short, size: 13, w: on ? 800 : 600, color: on ? Colors.white : kOnDark, ellipsis: true),
        ]),
      ),
    );
  }

  Widget _today(BuildContext context) {
    final slots = <String, List<Dose>>{};
    for (final d in _of(_m)) {
      slots.putIfAbsent(d.slot, () => []).add(d);
    }
    final groups = slots.entries.toList();
    final lows = [
      for (final x in ref.watch(scheduledMedsProvider).valueOrNull ?? const <ScheduledMed>[])
        if (x.memberId == _m?.id && x.low) x
    ];
    final live = ref.watch(liveConfigProvider);
    return VStack(gap: 14, [
      if (live.on(Feature.doseReminders)) ...[
        const Label('TODAY'),
        Column(children: [
          for (var s = 0; s < groups.length; s++) _slot(groups[s].key, groups[s].value, last: s == groups.length - 1),
          if (groups.isEmpty) const SwaraEmpty('A free day', body: 'No medicines scheduled today.', frames: SwaraEmpty.relaxed, size: 96, top: 4),
        ]),
        const SizedBox(height: 4),
      ],
      if (ref.watch(sampleModeProvider)) ...[
        const Label('COMING UP'),
        NGroup(inset: 68, [
          if (live.on(Feature.refills)) _coming(context, 'kaac9a5', Tone.amber, 'Refill Telmisartan', 'Runs out in 3 days', 'Refill', 'Refill'),
          if (live.on(Feature.labTests)) _coming(context, 'k5e70c7', Tone.green, 'HbA1c test due', 'Every 3 months', 'Book', 'LabTest'),
        ]),
        const SizedBox(height: 4),
      ] else if (lows.isNotEmpty && live.on(Feature.refills)) ...[
        const Label('COMING UP'),
        NGroup(inset: 68, [
          for (final l in lows)
            _coming(context, 'kaac9a5', Tone.amber, '${tr('Refill')} ${l.name}', l.left == 1 ? tr('1 left') : '${l.left} ${tr('left')}',
                'Refill', 'Refill'),
        ]),
        const SizedBox(height: 4),
      ],
      _everything(context),
    ]);
  }

  Widget _slot(String slot, List<Dose> doses, {required bool last}) => IntrinsicHeight(
        child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          SizedBox(
            width: 40,
            child: Column(children: [
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(color: kBlueTint, borderRadius: BorderRadius.circular(12)),
                child: Center(child: Sv(slot == 'MORNING' || slot == 'AFTERNOON' ? 'kafb59a' : 'k7fb6c0', size: 19, color: kSapphire)),
              ),
              if (!last)
                Expanded(
                  child: Container(
                    width: 2,
                    margin: const EdgeInsets.only(top: 6),
                    decoration: BoxDecoration(color: kBorder, borderRadius: BorderRadius.circular(2)),
                  ),
                ),
            ]),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.only(bottom: 16),
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                SizedBox(
                  height: 40,
                  child: Row(children: [
                    Expanded(child: T(slotTitle(slot), size: 15, w: 800)),
                    T(doses.first.time, size: 13, w: 700, color: kSub),
                  ]),
                ),
                VStack(gap: 8, [for (final d in doses) _dose(d)]),
              ]),
            ),
          ),
        ]),
      );

  Future<void> _toggle(Dose d) async {
    if (d.done) return; // already taken: nothing to undo from here
    try {
      await ref.read(dosesProvider.notifier).act(d, 'taken');
      if (mounted) toast(context, '${d.name} marked as taken');
    } catch (e) {
      if (mounted) toast(context, friendlyError(e));
    }
  }

  Widget _dose(Dose d) => Tap(
        scale: 0.98,
        haptic: false,
        onTap: () {
          HapticFeedback.mediumImpact();
          _toggle(d);
        },
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 240),
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          decoration: BoxDecoration(
            color: d.done ? kGreenWash : Colors.white,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: d.done ? kGreenLine : kBorderSoft),
            boxShadow: d.done ? null : [sh(0, 4, 12, kInk05)],
          ),
          child: HStack(gap: 12, [
            AnimatedContainer(
              duration: const Duration(milliseconds: 240),
              width: 26,
              height: 26,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: d.done ? kGreen : Colors.white,
                border: d.done ? null : Border.all(color: kDash, width: 2),
              ),
              child: d.done ? const Center(child: Sv('kb10611', size: 14, color: Colors.white)) : null,
            ),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                T(d.name, size: 15, w: 700, color: d.done ? kInk.withValues(alpha: 0.7) : kInk),
                T(d.how, size: 12, color: kSub),
              ]),
            ),
            T(d.done ? 'Taken' : 'Due', size: 12, w: 800, color: d.done ? kGreen : (d.status == 'due' ? kAmber : kSub)),
          ]),
        ),
      );

  Widget _coming(BuildContext context, String icon, Tone tone, String title, String sub, String action, String to) => NRow(
        leading: IconTile(icon, tone: tone),
        title: title,
        sub: sub,
        onTap: () => go(context, to),
        trailing: Container(
          height: 32,
          padding: const EdgeInsets.symmetric(horizontal: 14),
          decoration: BoxDecoration(color: kSapphire, borderRadius: BorderRadius.circular(999)),
          alignment: Alignment.center,
          child: T(action, size: 13, w: 800, color: Colors.white),
        ),
      );

  /// One card with the selected person and their three shortcuts.
  Widget _everything(BuildContext context) {
    final m = _m;
    if (m == null) return const SizedBox.shrink();
    final records = (ref.watch(recordsProvider).valueOrNull ?? const <HealthRecord>[]).where((r) => r.memberId == m.id).length;
    Widget cell(String icon, String label, String sub, VoidCallback onTap) => Expanded(
          child: Tap(
            scale: 0.95,
            onTap: onTap,
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 4),
              child: Column(children: [
                IconTile(icon, size: 42, radius: 14),
                const SizedBox(height: 8),
                T(label, size: 14, w: 800, ellipsis: true),
                T(sub, size: 12, color: kSub, ellipsis: true),
              ]),
            ),
          ),
        );
    return Card2(
      padding: EdgeInsets.zero,
      child: Column(children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 12),
          child: Row(children: [
            personAvatar(m.name, size: 36, fontSize: 13),
            const SizedBox(width: 12),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                T(m.isSelf ? 'Everything for you' : 'Everything for ${m.short}', size: 15, w: 800, ellipsis: true),
                T([m.name, if (m.age != null) '${m.age} yrs'].join(' · '), size: 12, color: kSub, ellipsis: true),
              ]),
            ),
          ]),
        ),
        const Divider(height: 1, thickness: 1, color: kLine),
        IntrinsicHeight(
          child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            cell('k49f39f', 'Profile', 'Health details', () {
              profileMemberId = m.id;
              go(context, 'MemberProfile');
            }),
            if (ref.watch(liveConfigProvider).on(Feature.records)) ...[
              const VerticalDivider(width: 1, thickness: 1, color: kLine),
              cell('k203295', 'Records', records == 1 ? '1 record' : '$records records', () => go(context, 'Records')),
            ],
            if (ref.watch(liveConfigProvider).on(Feature.doctorConsults)) ...[
              const VerticalDivider(width: 1, thickness: 1, color: kLine),
              cell('k563048', 'Consult', 'See a doctor', () => go(context, 'DocHome')),
            ],
          ]),
        ),
      ]),
    );
  }
}
