import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/i18n.dart';
import '../../core/data/api_exception.dart';
import '../../core/device/sounds.dart';
import '../../core/providers.dart';
import '../data/doses.dart';
import '../data/meds.dart';
import '../data/interactions.dart';
import '../data/family.dart';
import '../kit/glass_header.dart';
import '../kit/native_segmented.dart';
import '../kit/actions.dart';
import '../kit/hero.dart';
import '../kit/kit.dart';
import '../kit/safety.dart';
import '../kit/scenes.dart';
import '../nav.dart';
import 'schedule_sheet.dart';

class DoseTrackerScreen extends ConsumerStatefulWidget {
  const DoseTrackerScreen({super.key});

  @override
  ConsumerState<DoseTrackerScreen> createState() => _DoseTrackerScreenState();
}

class _DoseTrackerScreenState extends ConsumerState<DoseTrackerScreen> {
  int? _who; // a family member id; the first person with doses until picked
  List<Dose> _list = const [];

  Future<void> _act(Dose d, String what) async {
    if (what == 'taken') {
      Sounds.success();
    } else {
      HapticFeedback.mediumImpact();
    }
    try {
      await ref.read(dosesProvider.notifier).act(d, what);
      if (mounted) {
        toast(context,
            switch (what) { 'taken' => 'Marked as taken', 'skipped' => 'Skipped this dose', _ => 'We’ll remind you in 10 minutes' });
      }
    } catch (e) {
      if (mounted) toast(context, friendlyError(e));
    }
  }

  @override
  Widget build(BuildContext context) {
    final top = MediaQuery.paddingOf(context).top;
    final all = ref.watch(dosesProvider).valueOrNull ?? const <Dose>[];
    final family = ref.watch(familyProvider).valueOrNull ?? const <Member>[];
    final people = [
      for (final m in [...family.where((m) => !m.isSelf), ...family.where((m) => m.isSelf)])
        if (all.any((d) => d.memberId == m.id)) m
    ];
    _who ??= people.firstOrNull?.id;
    final me = people.where((m) => m.id == _who).firstOrNull;
    _list = [
      for (final d in all)
        if (d.memberId == _who) d
    ];
    final done = _list.where((d) => d.done).length;
    final left = _list.length - done;
    final next = _list.where((d) => d.status == 'due' || d.status == 'upcoming' || d.status == 'snoozed').firstOrNull;
    final slots = <String, List<Dose>>{};
    for (final d in _list) {
      slots.putIfAbsent(d.slot, () => []).add(d);
    }
    final clash = checkInteractions([for (final d in _list) (name: d.name, at: d.at)]);
    final week = _Week.of(ref, _who ?? family.where((m) => m.isSelf).firstOrNull?.id);
    String who(Member? m) => m == null ? 'Nobody has' : (m.isSelf ? 'You have' : '${m.short} has');

    return NScreen(
      underStatusBar: true,
      darkTop: true,
      slivers: [
        SliverToBoxAdapter(
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Stack(clipBehavior: Clip.none, children: [
              Positioned(left: 0, right: 0, top: -600, height: 601, child: Container(color: kNavyDeep)),
              Layered(
                padding: EdgeInsets.fromLTRB(20, top + 18, 20, 54),
                base: const BoxDecoration(
                  gradient: LinearGradient(
                      begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [kNavyDeep, kNavy, kNavyMid], stops: [0, 0.55, 1]),
                ),
                overlay: const BoxDecoration(
                    gradient: RadialGradient(center: Alignment(0.7, -1), radius: 1.2, colors: [kGlow, kGlow00], stops: [0, 0.6])),
                child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  Row(children: [
                    BackSquare(dark: true, onTap: () => back(context)),
                    const SizedBox(width: 12),
                    Expanded(child: HeroTitle('Today’s doses', size: 21, sub: fmtLong(clock()), subColor: kWhite70)),
                    if (!ref.watch(sampleModeProvider)) ...[
                      if (glassHeaderHere(context))
                        GlassHeaderItems.at(
                          HeaderButton(id: 'add', symbol: 'plus', label: tr('Add reminder'), onTap: () => addToSchedule(context, ref, memberId: _who)),
                          dark: true,
                        )
                      else
                        Tap(
                          scale: 0.92,
                          label: 'Add a medicine',
                          onTap: () => addToSchedule(context, ref, memberId: _who),
                          child: Container(
                            width: 44,
                            height: 44,
                            decoration: BoxDecoration(
                                color: kWhite10, borderRadius: BorderRadius.circular(14), border: Border.all(color: kWhite20)),
                            child: const Center(child: Icon(CupertinoIcons.add, size: 20, color: Colors.white)),
                          ),
                        ),
                      const SizedBox(width: 8),
                    ],
                    GlassSquare('kfe8507', size: 19, onTap: () => go(context, 'NotifSettings')),
                  ]),
                  const SizedBox(height: 18),
                  if (glassInPageOn && people.isNotEmpty)
                    // iOS 26: the people pills on Apple's glass (the app's while the page moves)
                    SettledNative(fallback: (_) => _peopleRow(people), native: (_) => NativeChips(
                      items: [
                        for (final m in people)
                          ChipChoice(tr(m.short),
                              initials: m.name.split(' ').where((e) => e.isNotEmpty).map((e) => e[0]).take(2).join().toUpperCase()),
                      ],
                      index: people.indexWhere((m) => m.id == _who).clamp(0, people.length - 1),
                      onChanged: (k) => setState(() => _who = people[k].id),
                    ))
                  else
                    _peopleRow(people),
                  const SizedBox(height: 20),
                  Row(children: [
                    ProgressRing(
                      value: _list.isEmpty ? 0 : done / _list.length,
                      size: 96,
                      stroke: 8,
                      color: kMint,
                      track: kWhite14,
                      animate: !motionOff,
                      child: T('$done/${_list.length}', size: 22, w: 800, color: Colors.white),
                    ),
                    const SizedBox(width: 18),
                    Expanded(
                      child: AnimatedSwitcher(
                        duration: const Duration(milliseconds: 250),
                        child: Column(key: ValueKey('$_who$left'), crossAxisAlignment: CrossAxisAlignment.start, children: [
                          T(_list.isEmpty ? 'No doses today' : left == 0 ? 'All done for today' : '${who(me)} $left ${left == 1 ? 'dose' : 'doses'} left',
                              size: 19, w: 800, lh: 1.25, color: Colors.white),
                          const SizedBox(height: 4),
                          T(_list.isEmpty ? 'Add a reminder and we’ll nudge you on time' : next == null ? 'Nothing else due today' : 'Next: ${next.name} at ${next.when.split(' · ').first}',
                              size: 13, lh: 1.4, color: kWhite72),
                        ]),
                      ),
                    ),
                  ]),
                  const SizedBox(height: 20),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                    decoration:
                        BoxDecoration(color: kWhite10, borderRadius: BorderRadius.circular(18), border: Border.all(color: kWhite20)),
                    child: Column(children: [
                      Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
                        const T('THIS WEEK', size: 11, w: 800, ls: 0.1, color: kWhite70),
                        const SizedBox(width: 12),
                        if (week.missedCount > 0)
                          Flexible(
                            child: Tap(
                                onTap: () {
                                  missedDoseFocus = week.lastMissed;
                                  go(context, 'MissedDose');
                                },
                                child: T(week.missedLine, size: 12, w: 700, color: const Color(0xFFF1C58E), align: TextAlign.end)),
                          )
                        else if (week.known)
                          const Flexible(child: T('All on track', size: 12, w: 700, color: kWhite70, align: TextAlign.end)),
                      ]),
                      const SizedBox(height: 10),
                      Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
                        for (final d in week.cells)
                          Column(children: [
                            // one letter in English, the short day in Hindi
                            T(appLang.value != 'en' ? tr(d.$1) : d.$1[0], size: 11, w: 700, color: d.$2 == 3 ? Colors.white : kWhite60),
                            const SizedBox(height: 6),
                            Container(
                              width: 10,
                              height: 10,
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                color: switch (d.$2) { 1 => kMint, 2 => const Color(0xFFF1B38E), 0 => kWhite18, _ => null },
                                border: d.$2 == 3 ? Border.all(color: Colors.white, width: 2) : null,
                              ),
                            ),
                          ]),
                      ]),
                    ]),
                  ),
                ]),
              ),
            ]),
            Transform.translate(
              offset: const Offset(0, -30),
              child: Container(
                padding: const EdgeInsets.fromLTRB(20, 22, 20, 0),
                // Tall enough to reach the bottom even with nothing in it.
                constraints: BoxConstraints(minHeight: MediaQuery.sizeOf(context).height),
                decoration: const BoxDecoration(color: kBg, borderRadius: BorderRadius.vertical(top: Radius.circular(28))),
                child: AnimatedSwitcher(
                  duration: const Duration(milliseconds: 280),
                  // Top-aligned, so the list stays at the top when the sheet is taller than it.
                  layoutBuilder: (current, previous) => Stack(alignment: Alignment.topCenter, children: [...previous, if (current != null) current]),
                  child: VStack(key: ValueKey(_who), gap: 18, [
                    if (_list.isEmpty && !ref.watch(sampleModeProvider))
                      VStack(gap: 14, [
                        const SwaraEmpty('No reminders yet', body: 'Add your medicines and we’ll remind you when it’s time.', top: 8),
                        PrimaryButton('Add a reminder', onTap: () => addToSchedule(context, ref, memberId: _who)),
                      ]),
                    if (clash.isNotEmpty) InteractionCard(clash, who: me == null ? null : (me.isSelf ? 'your medicines' : '${me.short}’s medicines')),
                    for (final s in slots.entries)
                      VStack(gap: 10, [
                        Padding(
                          padding: const EdgeInsets.fromLTRB(2, 4, 2, 0),
                          child: Row(children: [
                            Sv(s.key == 'MORNING' || s.key == 'AFTERNOON' ? 'k27ae4e' : 'k707953', size: 15, color: kTealText),
                            const SizedBox(width: 8),
                            T(s.key, size: 12, w: 800, ls: 0.1, color: kTealText),
                          ]),
                        ),
                        for (final d in s.value) _dose(d),
                      ]),
                    if (!ref.watch(sampleModeProvider) && me != null)
                      for (final low in (ref.watch(scheduledMedsProvider).valueOrNull ?? const <ScheduledMed>[])
                          .where((x) => x.memberId == me.id && x.low)
                          .take(1))
                        Tap(
                          scale: 0.98,
                          onTap: () => go(context, 'Refill'),
                          child: Container(
                            padding: const EdgeInsets.all(14),
                            decoration: BoxDecoration(
                                color: kAmberSoft, borderRadius: BorderRadius.circular(18), border: Border.all(color: kAmberLine)),
                            child: Row(children: [
                              IconTile('k57d4c8', tone: Tone.white, fg: kAmber),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                                  T('${low.name} · ${low.left == 1 ? tr('1 left') : '${low.left} ${tr('left')}'}', size: 14, w: 800),
                                  const T('Refill now and it arrives before then', size: 12, color: Color(0xFF6B5A45)),
                                ]),
                              ),
                              const Pill('Refill', bg: kAmber, fg: Colors.white, size: 13, w: 800, h: 34, padX: 14),
                            ]),
                          ),
                        ),
                    if (ref.watch(sampleModeProvider) && me?.relation == 'father')
                      Tap(
                        scale: 0.98,
                        onTap: () => go(context, 'Refill'),
                        child: Container(
                          padding: const EdgeInsets.all(14),
                          decoration: BoxDecoration(
                              color: kAmberSoft, borderRadius: BorderRadius.circular(18), border: Border.all(color: kAmberLine)),
                          child: Row(children: [
                            IconTile('k57d4c8', tone: Tone.white, fg: kAmber),
                            const SizedBox(width: 12),
                            const Expanded(
                              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                                T('Telmisartan runs out in 3 days', size: 14, w: 800),
                                T('Refill now and it arrives before then', size: 12, color: Color(0xFF6B5A45)),
                              ]),
                            ),
                            const Pill('Refill', bg: kAmber, fg: Colors.white, size: 13, w: 800, h: 34, padX: 14),
                          ]),
                        ),
                      ),
                  ]),
                ),
              ),
            ),
          ]),
        ),
      ],
    );
  }

  Widget _peopleRow(List<Member> people) => Row(children: [
        for (final m in people) ...[
          _chip(m),
          const SizedBox(width: 8),
        ],
      ]);

  Widget _chip(Member m) {
    final on = _who == m.id;
    return Tap(
      scale: 0.94,
      onTap: () => setState(() => _who = m.id),
      child: LiquidGlass(height: 40, radius: 999, tint: on ? const Color(0xF2FFFFFF) : null, dark: true, padding: const EdgeInsets.fromLTRB(7, 0, 14, 0), child: Row(children: [
          personAvatar(m.name, size: 26, fontSize: 10),
          const SizedBox(width: 8),
          T(m.short, size: 14, w: 700, color: on ? kInk : Colors.white),
        ])),
    );
  }

  Widget _dose(Dose d) {
    final taken = d.status == 'taken';
    final skipped = d.status == 'skipped';
    final due = d.status == 'due' || d.status == 'snoozed';
    final (Color ibg, Color ifg) = taken
        ? (kGreenTint, kGreen)
        : due
            ? (kBlueTint, kSapphire)
            : (kBg, kMuted);
    final (String tag, Color tbg, Color tfg) = switch (d.status) {
      'taken' => ('Taken ${d.takenAt}', kGreenTint, kGreen),
      'skipped' => ('Skipped', const Color(0xFFF1F3F6), kSub),
      'snoozed' => ('Snoozed 10 min', kAmberTint, kAmber),
      _ => ('Upcoming', const Color(0xFFF1F3F6), kSub),
    };
    return AnimatedOpacity(
      duration: const Duration(milliseconds: 300),
      opacity: taken || skipped ? 0.86 : 1,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 300),
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(20),
          border: d.status == 'due' ? Border.all(color: kAzure, width: 2) : null,
          boxShadow: [d.status == 'due' ? sh(0, 12, 26, kSapphire14) : sh(0, 6, 18, kInk06)],
        ),
        child: Column(children: [
          Row(children: [
            AnimatedContainer(
              duration: const Duration(milliseconds: 300),
              width: 44,
              height: 44,
              decoration: BoxDecoration(color: ibg, borderRadius: BorderRadius.circular(14)),
              child: Center(child: Sv('k4eaef7', size: 20, color: ifg)),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                T(d.name, size: 15, w: 800, decoration: skipped ? TextDecoration.lineThrough : null),
                const SizedBox(height: 2),
                T(d.when, size: 13, color: kSub),
              ]),
            ),
            if (d.status != 'due') Pill(tag, bg: tbg, fg: tfg, w: 800, h: 26),
          ]),
          AnimatedSize(
            duration: const Duration(milliseconds: 280),
            curve: Curves.easeOutCubic,
            child: d.status != 'due'
                ? const SizedBox(width: double.infinity)
                : Padding(
                    padding: const EdgeInsets.only(top: 12),
                    child: Row(children: [
                      Expanded(
                        flex: 14,
                        child: PrimaryButton('I took it',
                            height: 44, icon: const Sv('k3b9c37', size: 16, color: Colors.white), onTap: () => _act(d, 'taken')),
                      ),
                      const SizedBox(width: 8),
                      Expanded(flex: 10, child: SecondaryButton('Snooze', height: 44, onTap: () => _act(d, 'snooze'))),
                      const SizedBox(width: 8),
                      Expanded(flex: 10, child: SecondaryButton('Skip', height: 44, color: kSub, onTap: () => _act(d, 'skipped'))),
                    ]),
                  ),
          ),
        ]),
      ),
    );
  }
}

/// What the "this week" strip shows: the design's sample in sample mode,
/// otherwise Monday to today from the server.
class _Week {
  const _Week(this.cells, this.missedCount, this.lastMissed, this.missedLine, this.known);
  final List<(String, int)> cells;
  final int missedCount;
  final Dose? lastMissed;
  final String missedLine;
  final bool known;

  static const _names = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
  static const _long = ['Monday', 'Tuesday', 'Wednesday', 'Thursday', 'Friday', 'Saturday', 'Sunday'];

  static _Week of(WidgetRef ref, int? who) {
    if (ref.watch(sampleModeProvider)) {
      return const _Week(
          [('Mon', 1), ('Tue', 1), ('Wed', 2), ('Thu', 1), ('Fri', 3), ('Sat', 0), ('Sun', 0)], 1, null, '1 missed on Wednesday · See', true);
    }
    final days = who == null ? null : ref.watch(weekDosesProvider(who)).valueOrNull;
    final today = DateTime.now().weekday - 1;
    final cells = [
      for (var i = 0; i < 7; i++) (_names[i], i == today ? 3 : (days == null ? 0 : days[i].state)),
    ];
    final missed = [for (final d in days ?? const <WeekDay>[]) ...d.missed];
    final last = missed.isEmpty ? null : (missed..sort((a, b) => b.at.compareTo(a.at))).first;
    final line = last == null ? '' : '${missed.length} missed on ${_long[last.at.weekday - 1]} · See';
    return _Week(cells, missed.length, last, line, days != null && days.any((d) => d.state == 1));
  }
}

class MissedDoseScreen extends ConsumerWidget {
  const MissedDoseScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (!ref.watch(sampleModeProvider)) return const _LiveMissed();
    final top = MediaQuery.paddingOf(context).top;
    final bottom = MediaQuery.paddingOf(context).bottom;
    return scene(children: [
      const Positioned.fill(
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: kBg,
            gradient:
                RadialGradient(center: Alignment(0, -0.64), radius: 0.8, colors: [Color(0xFFFFF4E6), Color(0x00FFF4E6)], stops: [0, 0.7]),
          ),
        ),
      ),
      Padding(
        padding: EdgeInsets.fromLTRB(20, top + 18, 20, bottom > 0 ? bottom : 28),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Row(children: [
            IconBtn('k09c17d', label: 'Back', onTap: () => back(context)),
            const Spacer(),
            LinkButton('Alert settings', size: 14, onTap: () => go(context, 'NotifSettings')),
          ]),
          Expanded(
            child: SingleChildScrollView(
              physics: const BouncingScrollPhysics(),
              child: Column(children: [
                const SizedBox(height: 4),
                const MascotFrames(MascotFrames.worried, size: 180, halo: Color(0x73F1B38E)),
                const SizedBox(height: 4),
                const T('MISSED DOSE · 8:45 PM', size: 12, w: 800, ls: 0.12, color: kAmber),
                const SizedBox(height: 8),
                const T('Papa hasn’t taken his 8:00 PM Metformin', size: 24, w: 800, ls: -0.02, lh: 1.25, align: TextAlign.center),
                const SizedBox(height: 8),
                const T('I reminded him at 8:00 and 8:15 PM. His phone was last active at 8:32 PM.',
                    size: 14, lh: 1.5, color: kSub, align: TextAlign.center),
                const SizedBox(height: 18),
                Card2(
                  padding: const EdgeInsets.all(14),
                  child: Column(children: [
                    Row(children: [
                      IconTile('k4eaef7', size: 44, iconSize: 20, tone: Tone.amber, radius: 14),
                      const SizedBox(width: 12),
                      const Expanded(
                        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          T('Metformin 500 mg', size: 15, w: 800),
                          T('1 tablet after dinner', size: 13, color: kSub),
                        ]),
                      ),
                      const Pill('45 min late', bg: kAmberTint, fg: kAmber, w: 800, h: 26),
                    ]),
                    const SizedBox(height: 12),
                    Container(height: 1, color: kLine),
                    const SizedBox(height: 12),
                    const Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Sv('k353dff', size: 16, color: kInk2),
                      SizedBox(width: 8),
                      Expanded(
                        child: T(
                            'If it’s close to his next dose, he should skip this one. He shouldn’t take two at once. Check with Dr. Meera Rao if unsure.',
                            size: 13,
                            lh: 1.5,
                            color: kInk2),
                      ),
                    ]),
                  ]),
                ),
                const SizedBox(height: 18),
              ]),
            ),
          ),
          PrimaryButton('Call Papa', icon: const Sv('kb37874', size: 19, color: Colors.white), onTap: () => call('+919845011223')),
          const SizedBox(height: 10),
          Row(children: [
            Expanded(
              child: SecondaryButton('Remind him again', icon: const Sv('kfe8507', size: 17, color: kSapphire), onTap: () {
                HapticFeedback.mediumImpact();
                toast(context, 'Reminder sent to Papa’s phone');
              }),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: SecondaryButton('He’s taken it', icon: const Sv('k7c85d8', size: 17, color: kSapphire), onTap: () {
                Sounds.success();
                ref.read(apiClientProvider).send('POST', '/doses/3/taken').catchError((_) => null);
                toast(context, 'Marked as taken');
                back(context);
              }),
            ),
          ]),
        ]),
      ),
    ]);
  }
}


/// The missed dose from the real schedule: what it was, when, and what to do.
class _LiveMissed extends ConsumerStatefulWidget {
  const _LiveMissed();

  @override
  ConsumerState<_LiveMissed> createState() => _LiveMissedState();
}

class _LiveMissedState extends ConsumerState<_LiveMissed> {
  bool _busy = false;

  Future<void> _act(Dose d, String what) async {
    setState(() => _busy = true);
    try {
      await ref.read(apiClientProvider).send('POST', '/doses/${d.id}/$what');
      Sounds.success();
      ref.invalidate(weekDosesProvider(d.memberId));
      ref.invalidate(dosesProvider);
      if (!mounted) return;
      toast(context, what == 'taken' ? 'Marked as taken' : 'Skipped this dose');
      back(context);
    } catch (e) {
      if (mounted) {
        setState(() => _busy = false);
        toast(context, friendlyError(e));
      }
    }
  }

  static String _late(DateTime at) {
    final m = DateTime.now().difference(at).inMinutes;
    if (m < 60) return '$m min late';
    if (m < 60 * 24) return '${m ~/ 60} h late';
    return '${m ~/ (60 * 24)} d late';
  }

  @override
  Widget build(BuildContext context) {
    final top = MediaQuery.paddingOf(context).top;
    final bottom = MediaQuery.paddingOf(context).bottom;
    final d = missedDoseFocus;
    final family = ref.watch(familyProvider).valueOrNull ?? const <Member>[];
    final who = d == null ? null : family.where((m) => m.id == d.memberId).firstOrNull;
    final self = who?.isSelf ?? true;
    final name = who?.short ?? '';
    final title = d == null
        ? 'Nothing missed'
        : (self ? 'You haven’t taken your ${d.time} ${d.name}' : '$name hasn’t taken a ${d.time} ${d.name}');
    return scene(children: [
      const Positioned.fill(
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: kBg,
            gradient:
                RadialGradient(center: Alignment(0, -0.64), radius: 0.8, colors: [Color(0xFFFFF4E6), Color(0x00FFF4E6)], stops: [0, 0.7]),
          ),
        ),
      ),
      Padding(
        padding: EdgeInsets.fromLTRB(20, top + 18, 20, bottom > 0 ? bottom : 28),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Row(children: [
            IconBtn('k09c17d', label: 'Back', onTap: () => back(context)),
            const Spacer(),
            LinkButton('Alert settings', size: 14, onTap: () => go(context, 'NotifSettings')),
          ]),
          Expanded(
            child: SingleChildScrollView(
              physics: const BouncingScrollPhysics(),
              child: Column(children: [
                const SizedBox(height: 4),
                const MascotFrames(MascotFrames.worried, size: 180, halo: Color(0x73F1B38E)),
                const SizedBox(height: 4),
                if (d != null) T('MISSED DOSE · ${d.time}', size: 12, w: 800, ls: 0.12, color: kAmber),
                const SizedBox(height: 8),
                T(title, size: 24, w: 800, ls: -0.02, lh: 1.25, align: TextAlign.center),
                if (d != null) ...[
                  const SizedBox(height: 18),
                  Card2(
                    padding: const EdgeInsets.all(14),
                    child: Column(children: [
                      Row(children: [
                        IconTile('k4eaef7', size: 44, iconSize: 20, tone: Tone.amber, radius: 14),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                            T(d.name, size: 15, w: 800),
                            T(d.how, size: 13, color: kSub),
                          ]),
                        ),
                        Pill(_late(d.at), bg: kAmberTint, fg: kAmber, w: 800, h: 26),
                      ]),
                      const SizedBox(height: 12),
                      Container(height: 1, color: kLine),
                      const SizedBox(height: 12),
                      const Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Sv('k353dff', size: 16, color: kInk2),
                        SizedBox(width: 8),
                        Expanded(
                          child: T(
                              'If it’s close to the next dose, skip this one. Don’t take two doses at once. Ask your doctor or pharmacist if you’re unsure.',
                              size: 13,
                              lh: 1.5,
                              color: kInk2),
                        ),
                      ]),
                    ]),
                  ),
                ],
                const SizedBox(height: 18),
              ]),
            ),
          ),
          if (d != null) ...[
            _busy
                ? const PrimaryButton('Saving…', enabled: false)
                : PrimaryButton('Mark as taken', icon: const Sv('k7c85d8', size: 19, color: Colors.white), onTap: () => _act(d, 'taken')),
            const SizedBox(height: 10),
            SecondaryButton('Skip this dose', icon: const Sv('kfe8507', size: 17, color: kSapphire), onTap: _busy ? null : () => _act(d, 'skipped')),
          ],
        ]),
      ),
    ]);
  }
}
