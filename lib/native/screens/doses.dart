import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/providers.dart';
import '../kit/actions.dart';
import '../kit/kit.dart';
import '../kit/scenes.dart';
import '../nav.dart';

class _D {
  _D(this.name, this.when, this.slot, {this.status = 'upcoming', this.apiId});
  final String name;
  final String when;
  final String slot; // MORNING / NIGHT ...
  String status; // taken / due / upcoming / skipped / snoozed
  String? takenAt;
  final int? apiId;
}

class DoseTrackerScreen extends ConsumerStatefulWidget {
  const DoseTrackerScreen({super.key});

  @override
  ConsumerState<DoseTrackerScreen> createState() => _DoseTrackerScreenState();
}

class _DoseTrackerScreenState extends ConsumerState<DoseTrackerScreen> {
  String _who = 'Papa';
  late final Map<String, List<_D>> _data = {
    'Papa': [
      _D('Telmisartan 40 mg', '9:00 AM · 1 tablet after breakfast', 'MORNING', status: 'taken')..takenAt = '9:12 AM',
      _D('Metformin 500 mg', '9:00 AM · 1 tablet after breakfast', 'MORNING', status: 'taken')..takenAt = '9:12 AM',
      _D('Metformin 500 mg', '8:00 PM · 1 tablet after dinner', 'NIGHT', status: 'due', apiId: 3),
      _D('Atorvastatin 10 mg', '9:30 PM · 1 tablet at bedtime', 'NIGHT'),
    ],
    'Maa': [
      _D('Shelcal 500', '9:00 AM · 1 tablet after breakfast', 'MORNING', status: 'taken')..takenAt = '9:40 AM',
      _D('Thyronorm 50 mcg', '7:00 AM · empty stomach', 'MORNING', status: 'taken')..takenAt = '7:05 AM',
      _D('Uprise D3 60K', '8:30 PM · once a week', 'NIGHT', status: 'due'),
    ],
    'You': [
      _D('Vitamin B12', '9:00 AM · 1 tablet', 'MORNING', status: 'taken')..takenAt = '9:30 AM',
    ],
  };

  List<_D> get _list => _data[_who]!;

  Future<void> _act(_D d, String what) async {
    HapticFeedback.mediumImpact();
    final now = TimeOfDay.now();
    setState(() {
      if (what == 'taken') {
        d.status = 'taken';
        d.takenAt = '${now.hourOfPeriod == 0 ? 12 : now.hourOfPeriod}:${now.minute.toString().padLeft(2, '0')} ${now.period == DayPeriod.am ? 'AM' : 'PM'}';
      } else if (what == 'skipped') {
        d.status = 'skipped';
      } else {
        d.status = 'snoozed';
      }
      if (what != 'snooze') {
        for (final x in _list) {
          if (x.status == 'upcoming') {
            x.status = 'due';
            break;
          }
        }
      }
    });
    toast(context, switch (what) { 'taken' => 'Marked as taken', 'skipped' => 'Skipped this dose', _ => 'We’ll remind you in 10 minutes' });
    if (d.apiId != null) {
      final api = ref.read(apiClientProvider);
      final path = switch (what) { 'taken' => 'taken', 'skipped' => 'skipped', _ => 'snooze' };
      api.send('POST', '/doses/${d.apiId}/$path', body: what == 'snooze' ? {'minutes': 10} : {}).catchError((_) => null);
    }
  }

  @override
  Widget build(BuildContext context) {
    final top = MediaQuery.paddingOf(context).top;
    final done = _list.where((d) => d.status == 'taken' || d.status == 'skipped').length;
    final left = _list.length - done;
    final next = _list.where((d) => d.status == 'due' || d.status == 'upcoming' || d.status == 'snoozed').firstOrNull;
    final slots = <String, List<_D>>{};
    for (final d in _list) {
      slots.putIfAbsent(d.slot, () => []).add(d);
    }
    String who(String w) => w == 'You' ? 'You have' : '$w has';

    return NScreen(
      underStatusBar: true,
      darkTop: true,
      slivers: [
        SliverToBoxAdapter(
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Stack(clipBehavior: Clip.none, children: [
            Positioned(left: 0, right: 0, top: -600, height: 601, child: Container(color: const Color(0xFF0C1D33))),
            Layered(
              padding: EdgeInsets.fromLTRB(20, top + 18, 20, 54),
              base: const BoxDecoration(
                gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFF0C1D33), Color(0xFF10243E), Color(0xFF142E52)], stops: [0, 0.55, 1]),
              ),
              overlay: const BoxDecoration(gradient: RadialGradient(center: Alignment(0.7, -1), radius: 1.2, colors: [Color(0xFF2A5590), Color(0x002A5590)], stops: [0, 0.6])),
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                Row(children: [
                  BackSquare(dark: true, onTap: () => back(context)),
                  const SizedBox(width: 12),
                  const Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      T('Today’s doses', size: 21, w: 800, ls: -0.02, color: Colors.white),
                      T('Friday, 27 November', size: 13, color: Color(0xB3FFFFFF)),
                    ]),
                  ),
                  Tap(
                    scale: 0.92,
                    onTap: () => go(context, 'NotifSettings'),
                    child: Container(
                      width: 44,
                      height: 44,
                      decoration: BoxDecoration(color: const Color(0x1AFFFFFF), borderRadius: BorderRadius.circular(14), border: Border.all(color: const Color(0x33FFFFFF))),
                      child: const Center(child: Sv('kfe8507', size: 19, color: Colors.white)),
                    ),
                  ),
                ]),
                const SizedBox(height: 18),
                Row(children: [
                  for (final m in const [('Papa', 'RS'), ('Maa', 'SS'), ('You', 'AS')]) ...[
                    _chip(m.$1, m.$2),
                    const SizedBox(width: 8),
                  ],
                ]),
                const SizedBox(height: 20),
                Row(children: [
                  SizedBox(
                    width: 96,
                    height: 96,
                    child: TweenAnimationBuilder<double>(
                      tween: Tween(end: _list.isEmpty ? 0 : done / _list.length),
                      duration: const Duration(milliseconds: 700),
                      curve: Curves.easeOutCubic,
                      builder: (_, v, __) => CustomPaint(
                        painter: _Ring(v),
                        child: Center(child: T('$done/${_list.length}', size: 22, w: 800, color: Colors.white)),
                      ),
                    ),
                  ),
                  const SizedBox(width: 18),
                  Expanded(
                    child: AnimatedSwitcher(
                      duration: const Duration(milliseconds: 250),
                      child: Column(key: ValueKey('$_who$left'), crossAxisAlignment: CrossAxisAlignment.start, children: [
                        T(left == 0 ? 'All done for today' : '${who(_who)} $left ${left == 1 ? 'dose' : 'doses'} left', size: 19, w: 800, lh: 1.25, color: Colors.white),
                        const SizedBox(height: 4),
                        T(next == null ? 'Nothing else due today' : 'Next: ${next.name} at ${next.when.split(' · ').first}', size: 13, lh: 1.4, color: const Color(0xB8FFFFFF)),
                      ]),
                    ),
                  ),
                ]),
                const SizedBox(height: 20),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                  decoration: BoxDecoration(color: const Color(0x1AFFFFFF), borderRadius: BorderRadius.circular(18), border: Border.all(color: const Color(0x33FFFFFF))),
                  child: Column(children: [
                    Row(children: [
                      const T('THIS WEEK', size: 11, w: 800, ls: 0.1, color: Color(0xB3FFFFFF)),
                      const Spacer(),
                      Tap(onTap: () => go(context, 'MissedDose'), child: const T('1 missed on Wednesday · See', size: 12, w: 700, color: Color(0xFFF1C58E))),
                    ]),
                    const SizedBox(height: 10),
                    Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
                      for (final d in const [('M', 1), ('T', 1), ('W', 2), ('T', 1), ('F', 3), ('S', 0), ('S', 0)])
                        Column(children: [
                          T(d.$1, size: 11, w: 700, color: d.$2 == 3 ? Colors.white : const Color(0x99FFFFFF)),
                          const SizedBox(height: 6),
                          Container(
                            width: 10,
                            height: 10,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              color: switch (d.$2) { 1 => const Color(0xFF7FD3A8), 2 => const Color(0xFFF1B38E), 0 => const Color(0x2EFFFFFF), _ => null },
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
              decoration: const BoxDecoration(color: kBg, borderRadius: BorderRadius.vertical(top: Radius.circular(28))),
              child: AnimatedSwitcher(
                duration: const Duration(milliseconds: 280),
                child: VStack(key: ValueKey(_who), gap: 18, [
                  for (final s in slots.entries)
                    VStack(gap: 10, [
                      Padding(
                        padding: const EdgeInsets.fromLTRB(2, 4, 2, 0),
                        child: Row(children: [
                          Sv(s.key == 'MORNING' ? 'k27ae4e' : 'k707953', size: 15, color: const Color(0xFF2B7772)),
                          const SizedBox(width: 8),
                          T(s.key, size: 12, w: 800, ls: 0.1, color: const Color(0xFF2B7772)),
                        ]),
                      ),
                      for (final d in s.value) _dose(d),
                    ]),
                  if (_who == 'Papa')
                    Tap(
                      scale: 0.98,
                      onTap: () => go(context, 'Refill'),
                      child: Container(
                        padding: const EdgeInsets.all(14),
                        decoration: BoxDecoration(color: const Color(0xFFFDF6EE), borderRadius: BorderRadius.circular(18), border: Border.all(color: const Color(0xFFF3DFC6))),
                        child: Row(children: [
                          Container(
                            width: 40,
                            height: 40,
                            decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(12)),
                            child: const Center(child: Sv('k57d4c8', size: 19, color: Color(0xFF995800))),
                          ),
                          const SizedBox(width: 12),
                          const Expanded(
                            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                              T('Telmisartan runs out in 3 days', size: 14, w: 800),
                              T('Refill now and it arrives before then', size: 12, color: Color(0xFF6B5A45)),
                            ]),
                          ),
                          const Pill('Refill', bg: Color(0xFF995800), fg: Colors.white, size: 13, w: 800, h: 34, padX: 14),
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

  Widget _chip(String name, String i) {
    final on = _who == name;
    return Tap(
      scale: 0.94,
      onTap: () => setState(() => _who = name),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        height: 40,
        padding: const EdgeInsets.fromLTRB(7, 0, 14, 0),
        decoration: BoxDecoration(
          color: on ? Colors.white : const Color(0x14FFFFFF),
          borderRadius: BorderRadius.circular(999),
          border: on ? null : Border.all(color: const Color(0x33FFFFFF)),
        ),
        child: Row(children: [
          personAvatar(name == 'Papa' ? 'Rajesh Sharma' : name == 'Maa' ? 'Sunita Sharma' : 'Ananya Sharma', size: 26, fontSize: 10),
          const SizedBox(width: 8),
          T(name, size: 14, w: 700, color: on ? kInk : Colors.white),
        ]),
      ),
    );
  }

  Widget _dose(_D d) {
    final taken = d.status == 'taken';
    final skipped = d.status == 'skipped';
    final due = d.status == 'due' || d.status == 'snoozed';
    final (Color ibg, Color ifg) = taken
        ? (const Color(0xFFE3F2E9), const Color(0xFF17794A))
        : due
            ? (const Color(0xFFEEF3FA), kSapphire)
            : (kBg, kMuted);
    final (String tag, Color tbg, Color tfg) = switch (d.status) {
      'taken' => ('Taken ${d.takenAt}', const Color(0xFFE3F2E9), const Color(0xFF17794A)),
      'skipped' => ('Skipped', const Color(0xFFF1F3F6), kSub),
      'snoozed' => ('Snoozed 10 min', const Color(0xFFFDF1E4), const Color(0xFF995800)),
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
          border: d.status == 'due' ? Border.all(color: const Color(0xFF2C5A97), width: 2) : null,
          boxShadow: [d.status == 'due' ? sh(0, 12, 26, const Color(0x24193A65)) : sh(0, 6, 18, const Color(0x0F10243E))],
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
                        child: PrimaryButton('I took it', height: 44, icon: const Sv('k3b9c37', size: 16, color: Colors.white), onTap: () => _act(d, 'taken')),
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

class _Ring extends CustomPainter {
  _Ring(this.v);
  final double v;

  @override
  void paint(Canvas canvas, Size s) {
    final r = (Offset.zero & s).deflate(5);
    canvas.drawArc(r, 0, 6.2832, false, Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 8
      ..color = const Color(0x24FFFFFF));
    if (v > 0) {
      canvas.drawArc(r, -1.5708, 6.2832 * v, false, Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 8
        ..strokeCap = StrokeCap.round
        ..color = const Color(0xFF7FD3A8));
    }
  }

  @override
  bool shouldRepaint(_Ring old) => old.v != v;
}

class MissedDoseScreen extends ConsumerWidget {
  const MissedDoseScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final top = MediaQuery.paddingOf(context).top;
    final bottom = MediaQuery.paddingOf(context).bottom;
    return scene(children: [
      const Positioned.fill(
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: kBg,
            gradient: RadialGradient(center: Alignment(0, -0.64), radius: 0.8, colors: [Color(0xFFFFF4E6), Color(0x00FFF4E6)], stops: [0, 0.7]),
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
                const T('MISSED DOSE · 8:45 PM', size: 12, w: 800, ls: 0.12, color: Color(0xFF995800)),
                const SizedBox(height: 8),
                const T('Papa hasn’t taken his 8:00 PM Metformin', size: 24, w: 800, ls: -0.02, lh: 1.25, align: TextAlign.center),
                const SizedBox(height: 8),
                const T('I reminded him at 8:00 and 8:15 PM. His phone was last active at 8:32 PM.', size: 14, lh: 1.5, color: kSub, align: TextAlign.center),
                const SizedBox(height: 18),
                Card2(
                  padding: const EdgeInsets.all(14),
                  shadow: [sh(0, 6, 18, const Color(0x0F10243E))],
                  child: Column(children: [
                    Row(children: [
                      Container(
                        width: 44,
                        height: 44,
                        decoration: BoxDecoration(color: const Color(0xFFFDF1E4), borderRadius: BorderRadius.circular(14)),
                        child: const Center(child: Sv('k4eaef7', size: 20, color: Color(0xFF995800))),
                      ),
                      const SizedBox(width: 12),
                      const Expanded(
                        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          T('Metformin 500 mg', size: 15, w: 800),
                          T('1 tablet after dinner', size: 13, color: kSub),
                        ]),
                      ),
                      const Pill('45 min late', bg: Color(0xFFFDF1E4), fg: Color(0xFF995800), w: 800, h: 26),
                    ]),
                    const SizedBox(height: 12),
                    Container(height: 1, color: kLine),
                    const SizedBox(height: 12),
                    const Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Sv('k353dff', size: 16, color: Color(0xFF33445C)),
                      SizedBox(width: 8),
                      Expanded(
                        child: T('If it’s close to his next dose, he should skip this one. He shouldn’t take two at once. Check with Dr. Meera Rao if unsure.', size: 13, lh: 1.5, color: Color(0xFF33445C)),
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
                HapticFeedback.heavyImpact();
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
