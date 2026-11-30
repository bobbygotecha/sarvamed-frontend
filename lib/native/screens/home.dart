import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../features/home/swara_sheet.dart';
import '../kit/kit.dart';
import '../nav.dart';

const _heroGradient = LinearGradient(
  begin: Alignment.topCenter,
  end: Alignment.bottomCenter,
  colors: [Color(0xFF0C1D33), Color(0xFF10243E), Color(0xFF142E52)],
  stops: [0, 0.45, 1],
);

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  final PageController _pages = PageController();
  int _page = 0;

  @override
  void dispose() {
    _pages.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    // inside the tab shell the bottom padding already includes the nav bar
    final pad = MediaQuery.paddingOf(context).bottom;
    final fabBottom = pad > 60 ? pad + 16 : math.max(16.0, pad) + 86;
    return Stack(
      children: [
        NScreen(
          bg: kBg,
          topBg: const Color(0xFF0C1D33),
          darkTop: true,
          underStatusBar: true,
          extraBottom: 96,
          onRefresh: () => Future<void>.delayed(const Duration(milliseconds: 900)),
          slivers: [
            SliverToBoxAdapter(child: _hero(context)),
            box(
              VStack(gap: 24, [
                FadeIn(child: _tiles(context)),
                FadeIn(delay: const Duration(milliseconds: 50), child: _greeting(context)),
                FadeIn(delay: const Duration(milliseconds: 100), child: _setup(context)),
                FadeIn(delay: const Duration(milliseconds: 150), child: _insights(context)),
                FadeIn(delay: const Duration(milliseconds: 200), child: _refill(context)),
                FadeIn(delay: const Duration(milliseconds: 200), child: _family(context)),
              ]),
              t: 22,
            ),
          ],
        ),
        Positioned(right: 18, bottom: fabBottom, child: _swaraButton(context)),
      ],
    );
  }

  // --- hero ------------------------------------------------------------------

  Widget _hero(BuildContext context) {
    return Stack(
      clipBehavior: Clip.none,
      children: [
        // pulling down past the top shows more of the hero, not a white gap
        Positioned(left: 0, right: 0, top: -600, height: 640, child: const ColoredBox(color: Color(0xFF0C1D33))),
        Container(
          padding: EdgeInsets.only(top: 18 + MediaQuery.paddingOf(context).top, bottom: 18),
          decoration: const BoxDecoration(
            borderRadius: BorderRadius.vertical(bottom: Radius.circular(28)),
            gradient: _heroGradient,
          ),
          foregroundDecoration: const BoxDecoration(
            borderRadius: BorderRadius.vertical(bottom: Radius.circular(28)),
            gradient: RadialGradient(
              center: Alignment(0.7, 0.24),
              radius: 0.85,
              colors: [Color(0x5524508A), Color(0x0024508A)],
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 20),
                child: HStack(gap: 12, [
                  Expanded(
                    child: Tap(
                      scale: 0.98,
                      onTap: () => go(context, 'Addresses'),
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        HStack(gap: 6, [
                          const Sv('k27c9c7', size: 20, color: Colors.white),
                          const T('Home', size: 22, w: 800, ls: -0.02, color: Colors.white),
                          const Sv('kb032d9', size: 16, color: Colors.white),
                        ]),
                        const SizedBox(height: 2),
                        const T('Flat 302, 5th Block, Koramangala, Bengaluru', size: 14, color: Color(0xFFC9D6EA), ellipsis: true),
                      ]),
                    ),
                  ),
                  Tap(
                    scale: 0.9,
                    onTap: () => go(context, 'Notifications'),
                    child: Container(
                      width: 44,
                      height: 44,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: const Color(0x0FFFFFFF),
                        border: Border.all(color: const Color(0x24FFFFFF)),
                      ),
                      child: Stack(children: [
                        const Center(child: Sv('kaac9a5', size: 20, color: Colors.white)),
                        Positioned(
                          top: 9,
                          right: 10,
                          child: Container(
                            width: 8,
                            height: 8,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              color: const Color(0xFFFFB86B),
                              border: Border.all(color: const Color(0xFF10243E), width: 2),
                            ),
                          ),
                        ),
                      ]),
                    ),
                  ),
                  Tap(
                    scale: 0.9,
                    onTap: () => go(context, 'Account'),
                    child: Container(
                      width: 46,
                      height: 46,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        border: Border.all(color: const Color(0xFFB4CCCB), width: 2),
                        gradient: const LinearGradient(
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                          colors: [Color(0xFFF6F7F8), Color(0xFFDCE6F0)],
                        ),
                      ),
                      alignment: Alignment.center,
                      child: const T('A', size: 17, w: 800, color: kSapphire),
                    ),
                  ),
                ]),
              ),
              const SizedBox(height: 18),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 20),
                child: HStack(gap: 10, [
                  Expanded(
                    child: Tap(
                      scale: 0.98,
                      onTap: () => go(context, 'Search'),
                      child: Container(
                        height: 52,
                        padding: const EdgeInsets.symmetric(horizontal: 18),
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(999),
                          color: const Color(0x12FFFFFF),
                          border: Border.all(color: const Color(0x1FFFFFFF)),
                        ),
                        child: HStack(gap: 10, const [
                          Sv('k0f84d0', size: 20, color: Colors.white),
                          Expanded(child: T('Search "paracetamol"', size: 16, color: Color(0xFFA9B7CB), ellipsis: true)),
                        ]),
                      ),
                    ),
                  ),
                  Tap(
                    scale: 0.9,
                    onTap: () => go(context, 'RxCamera'),
                    child: Container(
                      width: 52,
                      height: 52,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: const Color(0x12FFFFFF),
                        border: Border.all(color: const Color(0x1FFFFFFF)),
                      ),
                      child: const Center(child: Sv('kde6a1d', size: 21, color: Colors.white)),
                    ),
                  ),
                ]),
              ),
              const SizedBox(height: 10),
              SizedBox(
                height: 216,
                child: PageView(
                  controller: _pages,
                  onPageChanged: (p) {
                    HapticFeedback.selectionClick();
                    setState(() => _page = p);
                  },
                  children: [
                    _slide(
                      art: '0f1636888968f5598bd34f1d4a8e7a8d.png',
                      artRight: -6,
                      artTop: 0,
                      artW: 180,
                      artH: 200,
                      kicker: 'VERIFIED IN 10 MINUTES',
                      title: 'Upload your prescription',
                      a: ('FLAT', '20% OFF'),
                      b: ('DELIVERY', 'SAME DAY'),
                      cta: 'Upload now',
                      onTap: () => go(context, 'RxUpload'),
                    ),
                    _slide(
                      art: '1ec47475548323b75d27266c4e35b9b1.png',
                      kicker: 'ONE PLAN, WHOLE FAMILY',
                      title: 'Care for everyone you love',
                      a: ('ADD UP TO', '6 MEMBERS'),
                      b: ('REMINDERS', 'FOR EACH'),
                      cta: 'Add family',
                      onTap: () => go(context, 'AddMember'),
                    ),
                    _slide(
                      art: '66bbe7c3a50fc5997f112e2c4a7a9366.png',
                      kicker: 'NEVER MISS A DOSE',
                      title: 'Smart refill reminders',
                      a: ('ALERTS', 'ON TIME'),
                      b: ('AUTO', 'REFILLS'),
                      cta: 'Turn on',
                      onTap: () => go(context, 'NotifSettings'),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 4),
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  for (var i = 0; i < 3; i++)
                    AnimatedContainer(
                      duration: const Duration(milliseconds: 260),
                      curve: Curves.easeOutCubic,
                      margin: const EdgeInsets.symmetric(horizontal: 3),
                      width: i == _page ? 18 : 6,
                      height: 6,
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(3),
                        color: i == _page ? Colors.white : const Color(0x59FFFFFF),
                      ),
                    ),
                ],
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _slide({
    required String art,
    double artRight = 4,
    double artTop = 6,
    double artW = 170,
    double artH = 190,
    required String kicker,
    required String title,
    required (String, String) a,
    required (String, String) b,
    required String cta,
    required VoidCallback onTap,
  }) {
    Widget stat((String, String) s) => Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          T(s.$1, size: 12, w: 600, ls: 0.04, color: const Color(0xFFC9D6EA)),
          T(s.$2, size: 15, w: 800, color: Colors.white),
        ]);
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20),
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          Positioned(right: artRight - 20, top: artTop, child: Bob(dy: 6, ms: 6000, rotate: 0, child: img(art, w: artW, h: artH))),
          SizedBox(
            width: 226,
            child: Padding(
              padding: const EdgeInsets.only(top: 22),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                T(kicker, size: 11, w: 700, ls: 0.2, color: const Color(0xFFB4CCCB)),
                const SizedBox(height: 8),
                T(title, size: 25, w: 500, ls: -0.02, lh: 1.12, color: Colors.white),
                const SizedBox(height: 14),
                IntrinsicHeight(
                  child: HStack(gap: 14, cross: CrossAxisAlignment.stretch, [
                    stat(a),
                    Container(width: 1, color: const Color(0x2EFFFFFF)),
                    stat(b),
                  ]),
                ),
                const SizedBox(height: 18),
                Tap(
                  onTap: onTap,
                  child: Container(
                    height: 42,
                    padding: const EdgeInsets.fromLTRB(18, 0, 14, 0),
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(999),
                      border: Border.all(color: const Color(0x38FFFFFF)),
                      gradient: const LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: [Color(0x24FFFFFF), Color(0x0AFFFFFF)],
                      ),
                      boxShadow: [sh(0, 8, 18, const Color(0x59040C18))],
                    ),
                    child: Row(mainAxisSize: MainAxisSize.min, children: [
                      T(cta, size: 15, w: 700, color: Colors.white),
                      const SizedBox(width: 6),
                      const Sv('ka012b3', size: 14, color: Colors.white),
                    ]),
                  ),
                ),
              ]),
            ),
          ),
        ],
      ),
    );
  }

  // --- body ------------------------------------------------------------------

  Widget _tiles(BuildContext context) {
    Widget tile(String icon, String label, String to, {bool primary = false}) => Expanded(
          child: Tap(
            scale: 0.95,
            onTap: () => go(context, to),
            child: Container(
              height: 88,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(20),
                color: primary ? null : Colors.white,
                gradient: primary
                    ? const LinearGradient(
                        begin: Alignment(-0.35, -1),
                        end: Alignment(0.35, 1),
                        colors: [Color(0xFF2C5A97), Color(0xFF193A65)],
                      )
                    : null,
                boxShadow: [
                  primary ? sh(0, 12, 22, const Color(0x47193A65)) : sh(0, 6, 16, const Color(0x0F10243E)),
                ],
              ),
              child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                Sv(icon, size: 24, color: primary ? Colors.white : kSapphire),
                const SizedBox(height: 8),
                T(label, size: 13, w: 700, color: primary ? Colors.white : kInk),
              ]),
            ),
          ),
        );
    return HStack(gap: 12, [
      tile('k24a4fc', 'Medicines', 'Search', primary: true),
      tile('k7f8ecb', 'Doctor', 'DocHome'),
      tile('k7976be', 'Lab tests', 'LabHome'),
      tile('k64e4ba', 'More', 'MoreServices'),
    ]);
  }

  Widget _greeting(BuildContext context) => Tap(
        scale: 0.98,
        onTap: () => go(context, 'DoseTracker'),
        child: Container(
          constraints: const BoxConstraints(minHeight: 92),
          clipBehavior: Clip.antiAlias,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(22),
            gradient: const LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [Color(0xFFEAF1FB), Color(0xFFF6F7F8)],
              stops: [0, 0.7],
            ),
            border: Border.all(color: const Color(0xFFDCE6F3)),
          ),
          child: Stack(children: [
            Positioned(
              left: -2,
              bottom: -22,
              child: Bob(child: img('1a667929f10626ea018fb26116d3d21f.png', w: 112, h: 112)),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(110, 14, 16, 14),
              child: HStack(gap: 12, [
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: const [
                    T('GOOD AFTERNOON, ANANYA', size: 11, w: 800, ls: 0.08, color: Color(0xFF2B7772), maxLines: 1),
                    SizedBox(height: 3),
                    T('Papa has 2 doses left today. I’ll remind him at 8 PM.', size: 14, w: 700, lh: 1.35),
                  ]),
                ),
                const Sv('k7d348b', size: 18),
              ]),
            ),
          ]),
        ),
      );

  Widget _setup(BuildContext context) => Tap(
        scale: 0.98,
        onTap: () => go(context, 'Setup'),
        child: Card2(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
          shadow: [sh(0, 6, 18, const Color(0x0F10243E))],
          child: HStack(gap: 14, [
            SizedBox(
              width: 44,
              height: 44,
              child: Stack(children: const [
                Sv('k063991', size: 44),
                Center(child: T('2/4', size: 13, w: 800)),
              ]),
            ),
            const Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                T('Finish setting up', size: 15, w: 700),
                T('Add family and turn on reminders', size: 13, color: kBody),
              ]),
            ),
            const Sv('k7d348b', size: 18),
          ]),
        ),
      );

  Widget _insights(BuildContext context) => Tap(
        scale: 0.98,
        onTap: () => go(context, 'RxUpload'),
        child: Container(
          clipBehavior: Clip.antiAlias,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(22),
            gradient: const LinearGradient(
              begin: Alignment(-0.5, -1),
              end: Alignment(0.5, 1),
              colors: [Color(0xFF193A65), Color(0xFF10243E)],
            ),
            boxShadow: [sh(0, 14, 30, const Color(0x3810243E))],
          ),
          foregroundDecoration: BoxDecoration(
            borderRadius: BorderRadius.circular(22),
            gradient: const RadialGradient(
              center: Alignment(1, -1),
              radius: 1.1,
              colors: [Color(0x992C5A97), Color(0x002C5A97)],
            ),
          ),
          child: Stack(children: [
            Positioned(
              right: -30,
              bottom: -40,
              child: Container(
                width: 140,
                height: 140,
                decoration: BoxDecoration(shape: BoxShape.circle, border: Border.all(color: const Color(0x33B4CCCB))),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(18, 18, 12, 18),
              child: HStack(gap: 8, [
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    HStack(gap: 6, const [
                      Sv('k57ca2c', size: 13),
                      T('NEW · INSIGHTS', size: 11, w: 800, ls: 0.16, color: Color(0xFFB4CCCB)),
                    ]),
                    const SizedBox(height: 6),
                    const T('Confused by a lab report?', size: 18, w: 700, lh: 1.25, ls: -0.01, color: Colors.white),
                    const SizedBox(height: 4),
                    const T('Upload it and get a clear explanation in 30 seconds', size: 13, lh: 1.4, color: Color(0xFFC9D6EA)),
                    const SizedBox(height: 12),
                    Container(
                      height: 36,
                      padding: const EdgeInsets.symmetric(horizontal: 14),
                      decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(999)),
                      child: Row(mainAxisSize: MainAxisSize.min, children: const [
                        T('Analyse a report', size: 14, w: 700, color: kSapphire),
                        SizedBox(width: 6),
                        Sv('kedc8f5', size: 14, color: kSapphire),
                      ]),
                    ),
                  ]),
                ),
                const Bob(dy: 6, ms: 5000, rotate: 0, child: Sv('k031456', w: 96, h: 104)),
              ]),
            ),
          ]),
        ),
      );

  Widget _sectionHead(BuildContext context, String title, String action, String to) => Row(children: [
        Expanded(child: T(title, size: 18, w: 800, ls: -0.015)),
        Tap(
          scale: 0.94,
          onTap: () => go(context, to),
          child: Row(children: [
            T(action, size: 14, w: 700, color: kSapphire),
            const SizedBox(width: 2),
            const Sv('k039a88', size: 16, color: kSapphire),
          ]),
        ),
      ]);

  Widget _refill(BuildContext context) => VStack(gap: 12, [
        _sectionHead(context, 'Upcoming refill', 'View all', 'Orders'),
        Card2(
          padding: const EdgeInsets.all(14),
          shadow: [sh(0, 6, 18, const Color(0x0F10243E))],
          child: HStack(gap: 14, [
            Container(
              width: 50,
              height: 50,
              decoration: BoxDecoration(color: const Color(0xFFEEF3FA), borderRadius: BorderRadius.circular(16)),
              child: const Center(child: Sv('k24a4fc', size: 23, color: kSapphire)),
            ),
            const Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                T('Telmisartan 40 mg', size: 15, w: 700, ellipsis: true),
                SizedBox(height: 2),
                Rt([R('For Papa · '), R('refill in 3 days', w: 700, color: Color(0xFF995800))], size: 13, color: kBody),
              ]),
            ),
            Tap(
              scale: 0.94,
              onTap: () => go(context, 'Refill'),
              child: Container(
                height: 38,
                padding: const EdgeInsets.symmetric(horizontal: 16),
                decoration: BoxDecoration(color: const Color(0xFFEEF3FA), borderRadius: BorderRadius.circular(999)),
                alignment: Alignment.center,
                child: const T('Refill', size: 14, w: 700, color: kSapphire),
              ),
            ),
          ]),
        ),
      ]);

  Widget _family(BuildContext context) {
    Widget member(String initials, String name, String status, {Color statusColor = kSub, Gradient? g, Color bg = const Color(0xFFDCE6F5), Color fg = kSapphire}) =>
        Expanded(
          child: Tap(
            scale: 0.94,
            onTap: () => go(context, 'MemberProfile'),
            child: Column(children: [
              Container(
                width: 56,
                height: 56,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: g == null ? bg : null,
                  gradient: g,
                  border: Border.all(color: Colors.white, width: 3),
                  boxShadow: [sh(0, 6, 14, const Color(0x1A10243E))],
                ),
                alignment: Alignment.center,
                child: T(initials, size: 16, w: 800, color: fg),
              ),
              const SizedBox(height: 6),
              T(name, size: 13, w: 700),
              const SizedBox(height: 6),
              T(status, size: 13, w: 600, color: statusColor, maxLines: 1),
            ]),
          ),
        );
    return VStack(gap: 14, [
      _sectionHead(context, 'Your family', 'Manage', 'FamilyHub'),
      Card2(
        padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 8),
        shadow: [sh(0, 6, 18, const Color(0x0F10243E))],
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          member('AS', 'You', 'All good',
              g: const LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [Color(0xFF2C5A97), Color(0xFF193A65)]),
              fg: Colors.white),
          member('RS', 'Papa', 'Refill due', statusColor: const Color(0xFF995800)),
          member('SS', 'Maa', 'Physio Thu', bg: const Color(0xFFE3ECEB), fg: kInk),
          Expanded(
            child: Tap(
              scale: 0.94,
              onTap: () => go(context, 'AddMember'),
              child: Column(children: [
                Container(
                  width: 56,
                  height: 56,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: Colors.white,
                    border: Border.all(color: const Color(0xFFA9B7CB), width: 1.5),
                  ),
                  child: const Center(child: Sv('kb52136', size: 22, color: kSapphire)),
                ),
                const SizedBox(height: 6),
                const T('Add', size: 13, w: 700),
                const SizedBox(height: 6),
                const T(' ', size: 13),
              ]),
            ),
          ),
        ]),
      ),
    ]);
  }

  Widget _swaraButton(BuildContext context) => FadeIn(
        delay: const Duration(milliseconds: 300),
        dy: 16,
        child: Tap(
          onTap: () => showSwaraSheet(context, firstName: 'Ananya'),
          child: Container(
            height: 56,
            padding: const EdgeInsets.fromLTRB(8, 0, 20, 0),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(999),
              gradient: const LinearGradient(
                begin: Alignment(-0.6, -1),
                end: Alignment(0.6, 1),
                colors: [Color(0xFF2C5A97), Color(0xFF193A65), Color(0xFF10243E)],
                stops: [0, 0.6, 1],
              ),
              boxShadow: [sh(0, 14, 30, const Color(0x5910243E))],
            ),
            child: Row(mainAxisSize: MainAxisSize.min, children: [
              SizedBox(
                width: 40,
                height: 40,
                child: Stack(clipBehavior: Clip.none, children: [
                  const PulseRing(size: 40),
                  Container(
                    width: 40,
                    height: 40,
                    clipBehavior: Clip.antiAlias,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      gradient: const RadialGradient(center: Alignment(0, -0.4), colors: [Colors.white, Color(0xFFDCE8F8)]),
                      border: Border.all(color: const Color(0xE6FFFFFF), width: 2),
                    ),
                    child: OverflowBox(
                      maxWidth: 64,
                      maxHeight: 64,
                      alignment: const Alignment(0, -0.2),
                      child: img('1a667929f10626ea018fb26116d3d21f.png', w: 64, h: 64),
                    ),
                  ),
                  Positioned(
                    right: -1,
                    bottom: 1,
                    child: Container(
                      width: 10,
                      height: 10,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: const Color(0xFF3FBF7F),
                        border: Border.all(color: kSapphire, width: 2),
                      ),
                    ),
                  ),
                ]),
              ),
              const SizedBox(width: 10),
              const Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
                T('Ask Swara', size: 15, w: 800, color: Colors.white, lh: 1.1),
                SizedBox(height: 2),
                T('Health assistant', size: 11, w: 600, color: Color(0xFFB4CCCB), lh: 1.1),
              ]),
            ]),
          ),
        ),
      );
}
