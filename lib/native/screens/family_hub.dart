import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../kit/kit.dart';
import '../nav.dart';

class _Dose {
  _Dose(this.name, this.how, {this.taken = false});
  final String name;
  final String how;
  bool taken;
}

class _Slot {
  _Slot(this.label, this.time, this.icon, this.doses);
  final String label;
  final String time;
  final String icon;
  final List<_Dose> doses;
}

class _Member {
  _Member(this.name, this.initials, this.ring, this.slots, this.next);
  final String name;
  final String initials;
  final String ring;
  final List<_Slot> slots;
  final String next;
}

class FamilyHubScreen extends StatefulWidget {
  const FamilyHubScreen({super.key});

  @override
  State<FamilyHubScreen> createState() => _FamilyHubScreenState();
}

class _FamilyHubScreenState extends State<FamilyHubScreen> {
  int _sel = 0;

  late final List<_Member> _members = [
    _Member('Papa', 'RS', 'k785175', [
      _Slot('Morning', '9:00 AM', 'kafb59a', [
        _Dose('Telmisartan 40 mg', '1 tablet after breakfast', taken: true),
        _Dose('Metformin 500 mg', '1 tablet after breakfast', taken: true),
      ]),
      _Slot('Night', '9:30 PM', 'k7fb6c0', [_Dose('Atorvastatin 10 mg', '1 tablet after dinner')]),
    ], 'Atorvastatin at 9:30 PM'),
    _Member('Maa', 'SS', 'k6e2862', [
      _Slot('Morning', '8:30 AM', 'kafb59a', [_Dose('Shelcal 500', '1 tablet after breakfast', taken: true)]),
      _Slot('Night', '9:00 PM', 'k7fb6c0', [_Dose('Uprise D3 60K', '1 capsule, Sundays')]),
    ], 'Uprise D3 at 9:00 PM'),
    _Member('You', 'AS', 'kcba2b8', [
      _Slot('Morning', '9:00 AM', 'kafb59a', [_Dose('Vitamin B12', '1 tablet after breakfast', taken: true)]),
    ], 'Nothing else today'),
  ];

  _Member get _m => _members[_sel];

  int get _left => _m.slots.expand((s) => s.doses).where((d) => !d.taken).length;
  int get _total => _m.slots.expand((s) => s.doses).length;

  @override
  Widget build(BuildContext context) {
    final top = MediaQuery.paddingOf(context).top;
    return NScreen(
      underStatusBar: true,
      darkTop: true,
      extraBottom: 96,
      onRefresh: () => Future<void>.delayed(const Duration(milliseconds: 800)),
      slivers: [
        SliverToBoxAdapter(child: _hero(context, top)),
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

  Widget _hero(BuildContext context, double top) => Stack(clipBehavior: Clip.none, children: [
        const Positioned(left: 0, right: 0, top: -600, height: 640, child: ColoredBox(color: Color(0xFF0C1D33))),
        Container(
          padding: EdgeInsets.fromLTRB(20, 22 + top, 20, 24),
          decoration: const BoxDecoration(
            borderRadius: BorderRadius.vertical(bottom: Radius.circular(28)),
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [Color(0xFF0C1D33), Color(0xFF10243E), Color(0xFF142E52)],
              stops: [0, 0.55, 1],
            ),
          ),
          foregroundDecoration: const BoxDecoration(
            borderRadius: BorderRadius.vertical(bottom: Radius.circular(28)),
            gradient: RadialGradient(center: Alignment(0.7, -1), radius: 1, colors: [Color(0x992A5590), Color(0x002A5590)]),
          ),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              const Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  T('Family', size: 28, w: 800, ls: -0.025, color: Colors.white),
                  SizedBox(height: 2),
                  T('Thursday, 26 November', size: 14, color: Color(0xFFC9D6EA)),
                ]),
              ),
              Tap(
                scale: 0.92,
                onTap: () => go(context, 'AddMember'),
                child: Container(
                  width: 44,
                  height: 44,
                  decoration: BoxDecoration(
                    color: const Color(0x1AFFFFFF),
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: const Color(0x29FFFFFF)),
                  ),
                  child: const Center(child: Sv('kb52136', size: 20, color: Colors.white)),
                ),
              ),
            ]),
            const SizedBox(height: 20),
            SizedBox(
              height: 92,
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
                              decoration: BoxDecoration(shape: BoxShape.circle, border: Border.all(color: const Color(0x66FFFFFF), width: 1.5)),
                              child: const Center(child: Sv('kb52136', size: 20, color: Colors.white)),
                            ),
                          ),
                        ),
                        const SizedBox(height: 8),
                        const T('Add', size: 13, w: 600, color: Color(0xFFC9D6EA)),
                      ]),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 18),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
              decoration: BoxDecoration(
                color: const Color(0x14FFFFFF),
                borderRadius: BorderRadius.circular(18),
                border: Border.all(color: const Color(0x1FFFFFFF)),
              ),
              child: HStack(gap: 14, [
                Container(
                  width: 44,
                  height: 44,
                  decoration: BoxDecoration(color: const Color(0x297FD3A8), borderRadius: BorderRadius.circular(14)),
                  child: const Center(child: Sv('ked6d41', size: 20, color: Color(0xFF7FD3A8))),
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
                    T(_left == 0 ? 'Nothing else due today' : 'Next: ${_m.next}', size: 13, color: const Color(0xFFC9D6EA), ellipsis: true),
                  ]),
                ),
                Tap(
                  scale: 0.94,
                  onTap: () => go(context, 'DoseTracker'),
                  child: Container(
                    height: 36,
                    padding: const EdgeInsets.symmetric(horizontal: 14),
                    decoration: BoxDecoration(
                      color: const Color(0x1FFFFFFF),
                      borderRadius: BorderRadius.circular(999),
                      border: Border.all(color: const Color(0x3DFFFFFF)),
                    ),
                    alignment: Alignment.center,
                    child: const T('Full day', size: 13, w: 800, color: Colors.white),
                  ),
                ),
              ]),
            ),
          ]),
        ),
      ]);

  Widget _avatar(int i) {
    final m = _members[i];
    final on = i == _sel;
    final Widget face = switch (m.initials) {
      'AS' => Container(
          width: 52,
          height: 52,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            gradient: const LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [Color(0xFF2C5A97), Color(0xFF193A65)]),
            border: Border.all(color: const Color(0x4DFFFFFF), width: 1.5),
          ),
          alignment: Alignment.center,
          child: const T('AS', size: 16, w: 800, color: Colors.white),
        ),
      'SS' => const Initials('SS', size: 52, fontSize: 16, bg: Color(0xFFE3ECEB), fg: kInk),
      _ => const Initials('RS', size: 52, fontSize: 16),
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
              Sv(m.ring, size: 64),
              AnimatedScale(
                scale: on ? 1.06 : 1,
                duration: const Duration(milliseconds: 220),
                curve: Curves.easeOutBack,
                child: AnimatedOpacity(opacity: on ? 1 : 0.55, duration: const Duration(milliseconds: 220), child: face),
              ),
            ]),
          ),
          const SizedBox(height: 8),
          T(m.name, size: 13, w: on ? 800 : 600, color: on ? Colors.white : const Color(0xFFC9D6EA)),
        ]),
      ),
    );
  }

  Widget _today(BuildContext context) {
    final slots = _m.slots;
    return VStack(gap: 14, [
      const Label('TODAY'),
      Column(children: [
        for (var s = 0; s < slots.length; s++) _slot(slots[s], last: s == slots.length - 1),
      ]),
      const Label('COMING UP'),
      _coming(context, 'kaac9a5', const Color(0xFFFDF1E4), const Color(0xFF995800), 'Refill Telmisartan', 'Runs out in 3 days', 'Refill', 'Refill'),
      _coming(context, 'k5e70c7', const Color(0xFFE3F1EA), const Color(0xFF1E6B45), 'HbA1c test due', 'Every 3 months', 'Book', 'LabTest'),
      HStack(gap: 10, [
        _shortcut(context, 'k49f39f', 'Profile', 'MemberProfile'),
        _shortcut(context, 'k203295', 'Records', 'Records'),
        _shortcut(context, 'k563048', 'Consult', 'DocProfile'),
      ]),
    ]);
  }

  Widget _slot(_Slot s, {required bool last}) => IntrinsicHeight(
        child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          SizedBox(
            width: 40,
            child: Column(children: [
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(color: const Color(0xFFEEF3FA), borderRadius: BorderRadius.circular(12)),
                child: Center(child: Sv(s.icon, size: 19, color: kSapphire)),
              ),
              if (!last)
                Expanded(
                  child: Container(
                    width: 2,
                    margin: const EdgeInsets.only(top: 6),
                    decoration: BoxDecoration(color: const Color(0xFFE1E7F0), borderRadius: BorderRadius.circular(2)),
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
                    Expanded(child: T(s.label, size: 15, w: 800)),
                    T(s.time, size: 13, w: 700, color: kSub),
                  ]),
                ),
                VStack(gap: 8, [for (final d in s.doses) _dose(d)]),
              ]),
            ),
          ),
        ]),
      );

  Widget _dose(_Dose d) => Tap(
        scale: 0.98,
        haptic: false,
        onTap: () {
          HapticFeedback.mediumImpact();
          setState(() => d.taken = !d.taken);
          toast(context, d.taken ? '${d.name} marked as taken' : '${d.name} marked as not taken');
        },
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 240),
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          decoration: BoxDecoration(
            color: d.taken ? const Color(0xFFF1F8F4) : Colors.white,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: d.taken ? const Color(0xFFD5E9DD) : const Color(0xFFE8EDF4)),
            boxShadow: d.taken ? null : [sh(0, 4, 12, const Color(0x0D10243E))],
          ),
          child: HStack(gap: 12, [
            AnimatedContainer(
              duration: const Duration(milliseconds: 240),
              width: 26,
              height: 26,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: d.taken ? const Color(0xFF1E6B45) : Colors.white,
                border: d.taken ? null : Border.all(color: const Color(0xFFC3CEDD), width: 2),
              ),
              child: d.taken ? const Center(child: Sv('kb10611', size: 14, color: Colors.white)) : null,
            ),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                T(d.name, size: 15, w: 700, color: d.taken ? kInk.withValues(alpha: 0.7) : kInk),
                T(d.how, size: 12, color: kSub),
              ]),
            ),
            T(d.taken ? 'Taken' : 'Due', size: 12, w: 800, color: d.taken ? const Color(0xFF1E6B45) : const Color(0xFF995800)),
          ]),
        ),
      );

  Widget _coming(BuildContext context, String icon, Color tint, Color ink, String title, String sub, String action, String to) => Tap(
        scale: 0.98,
        onTap: () => go(context, to),
        child: Card2(
          padding: const EdgeInsets.all(14),
          shadow: [sh(0, 6, 18, const Color(0x0F10243E))],
          child: HStack(gap: 12, [
            Container(
              width: 40,
              height: 40,
              decoration: BoxDecoration(color: tint, borderRadius: BorderRadius.circular(12)),
              child: Center(child: Sv(icon, size: 19, color: ink)),
            ),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                T(title, size: 15, w: 700),
                T(sub, size: 13, color: kSub),
              ]),
            ),
            Container(
              height: 32,
              padding: const EdgeInsets.symmetric(horizontal: 12),
              decoration: BoxDecoration(color: const Color(0xFFEEF3FA), borderRadius: BorderRadius.circular(999)),
              alignment: Alignment.center,
              child: T(action, size: 13, w: 700, color: kSapphire),
            ),
          ]),
        ),
      );

  Widget _shortcut(BuildContext context, String icon, String label, String to) => Expanded(
        child: Tap(
          scale: 0.95,
          onTap: () => go(context, to),
          child: Card2(
            padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 6),
            shadow: [sh(0, 6, 18, const Color(0x0F10243E))],
            child: Column(children: [
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(color: const Color(0xFFEEF3FA), borderRadius: BorderRadius.circular(12)),
                child: Center(child: Sv(icon, size: 19, color: kSapphire)),
              ),
              const SizedBox(height: 8),
              T(label, size: 13, w: 700),
            ]),
          ),
        ),
      );
}
