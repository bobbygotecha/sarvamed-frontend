import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../kit/hero.dart';
import '../kit/kit.dart';
import '../nav.dart';

const _avatarGrad = LinearGradient(begin: Alignment(-0.5, -1), end: Alignment(0.5, 1), colors: [Color(0xFFDCE6F5), Color(0xFFB9CBE6)]);

Widget docAvatar(String i, {double size = 52, double radius = 17, double font = 16, Gradient gradient = _avatarGrad, bool online = true, double dot = 14}) => SizedBox(
      width: size,
      height: size,
      child: Stack(clipBehavior: Clip.none, children: [
        Container(
          width: size,
          height: size,
          decoration: BoxDecoration(borderRadius: BorderRadius.circular(radius), gradient: gradient),
          child: Center(child: T(i, size: font, w: 800, color: kSapphire)),
        ),
        if (online)
          Positioned(
            right: -3,
            bottom: -3,
            child: Container(width: dot, height: dot, decoration: BoxDecoration(shape: BoxShape.circle, color: const Color(0xFF2F9E6E), border: Border.all(color: Colors.white, width: 3))),
          ),
      ]),
    );

class _LiveDot extends StatefulWidget {
  const _LiveDot();
  @override
  State<_LiveDot> createState() => _LiveDotState();
}

class _LiveDotState extends State<_LiveDot> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 1400));
  @override
  void initState() {
    super.initState();
    if (!motionOff) _c.repeat(reverse: true);
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => FadeTransition(
        opacity: Tween(begin: 1.0, end: 0.35).animate(_c),
        child: Container(width: 7, height: 7, decoration: const BoxDecoration(shape: BoxShape.circle, color: Color(0xFF2F9E6E))),
      );
}

class DocHomeScreen extends StatelessWidget {
  const DocHomeScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final card = [sh(0, 6, 18, const Color(0x0F10243E))];
    Widget spec(String img0, String label) => Tap(
          scale: 0.92,
          onTap: () => go(context, 'DocList'),
          child: Column(children: [
            Container(
              width: 68,
              height: 68,
              decoration: const BoxDecoration(shape: BoxShape.circle, gradient: RadialGradient(center: Alignment(0, -0.3), colors: [Colors.white, Color(0xFFE9EEF6)])),
              child: Center(child: img(img0, w: 46, h: 46)),
            ),
            const SizedBox(height: 8),
            T(label, size: 13, w: 600, color: const Color(0xFF33445C)),
          ]),
        );
    Widget doc(String i, String n, String s, Widget status, String rating, String price, String cta) => Tap(
          scale: 0.97,
          onTap: () => go(context, 'DocProfile'),
          child: Container(
            width: 228,
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(22), boxShadow: card),
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Row(children: [
                docAvatar(i),
                const SizedBox(width: 12),
                Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [T(n, size: 15, w: 800, maxLines: 1, ellipsis: true), T(s, size: 12, color: kSub)])),
              ]),
              const SizedBox(height: 12),
              Row(children: [
                status,
                const Spacer(),
                const Sv('k5f2444', size: 13, color: Color(0xFFE0A43A)),
                const SizedBox(width: 3),
                T(rating, size: 13, w: 800),
              ]),
              const SizedBox(height: 12),
              Container(height: 1, color: kLine),
              const SizedBox(height: 10),
              Row(children: [
                T(price, size: 16, w: 700),
                const Spacer(),
                Pill(cta, bg: kSapphire, fg: Colors.white, size: 13, w: 800, h: 34, padX: 14),
              ]),
            ]),
          ),
        );
    Widget wait(String t) => Pill(t, bg: kBg, fg: kBody, size: 11, w: 800, padX: 9, icon: const Sv('k7a6e82', size: 12, color: kBody));
    return NScreen(
      underStatusBar: true,
      darkTop: true,
      slivers: [
        SliverToBoxAdapter(
          child: DarkHero(
            rings: const [(-70, -50, 240, 46), (-20, 0, 150, 31)],
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Row(children: [
                GlassSquare('k09c17d', onTap: () => back(context)),
                const SizedBox(width: 12),
                const Expanded(child: T('Consult a doctor', size: 17, w: 800, color: Colors.white)),
                Tap(
                  scale: 0.94,
                  onTap: () => go(context, 'Records'),
                  child: Container(
                    height: 36,
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                    decoration: BoxDecoration(color: const Color(0x1AFFFFFF), borderRadius: BorderRadius.circular(999), border: Border.all(color: const Color(0x29FFFFFF))),
                    child: const Row(children: [Sv('k0196e1', size: 15, color: Colors.white), SizedBox(width: 6), T('My consults', size: 13, w: 700, color: Colors.white)]),
                  ),
                ),
              ]),
              const SizedBox(height: 16),
              Tap(
                scale: 0.98,
                onTap: () => go(context, 'Search'),
                child: Container(
                  height: 50,
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  decoration: BoxDecoration(color: const Color(0x1AFFFFFF), borderRadius: BorderRadius.circular(16), border: Border.all(color: const Color(0x2EFFFFFF))),
                  child: const Row(children: [Sv('k413a71', size: 19, color: Color(0xFFC9D6EA)), SizedBox(width: 10), T('Search symptoms or specialties', size: 15, color: Color(0xFFC9D6EA))]),
                ),
              ),
              const SizedBox(height: 20),
              Row(children: [
                SizedBox(
                  width: 34 + 24.0 * 3,
                  height: 34,
                  child: Stack(children: [
                    for (var k = 0; k < 4; k++)
                      Positioned(
                        left: 24.0 * k,
                        child: Container(
                          width: 34,
                          height: 34,
                          decoration: BoxDecoration(shape: BoxShape.circle, gradient: _avatarGrad, border: Border.all(color: const Color(0xFF142E52), width: 2)),
                          child: Center(child: T(const ['RV', 'SB', 'KI', 'AM'][k], size: 11, w: 800, color: kSapphire)),
                        ),
                      ),
                  ]),
                ),
                const SizedBox(width: 10),
                const Expanded(child: Rt([R('6 doctors online', w: 700, color: Colors.white), R(' · wait about 4 min')], size: 13, color: Color(0xFFC9D6EA))),
              ]),
              const SizedBox(height: 12),
              const T('Talk to a doctor\nin under 10 minutes', size: 28, w: 800, lh: 1.12, ls: -0.03, color: Colors.white),
              const SizedBox(height: 8),
              const T('General physician · e-prescription included · ₹399', size: 14, color: Color(0xFFC9D6EA)),
              const SizedBox(height: 18),
              Row(children: [
                Expanded(
                  flex: 14,
                  child: Tap(
                    scale: 0.97,
                    onTap: () => go(context, 'DocProfile'),
                    child: Container(
                      height: 52,
                      decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(16), boxShadow: [sh(0, 14, 30, const Color(0x59040C18))]),
                      child: const Row(mainAxisAlignment: MainAxisAlignment.center, children: [Sv('k358ada', size: 18, color: kSapphire), SizedBox(width: 10), T('Video consult', size: 15, w: 800, color: kSapphire)]),
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  flex: 10,
                  child: Tap(
                    scale: 0.97,
                    onTap: () => go(context, 'DocProfile'),
                    child: Container(
                      height: 52,
                      decoration: BoxDecoration(color: const Color(0x14FFFFFF), borderRadius: BorderRadius.circular(16), border: Border.all(color: const Color(0x4DFFFFFF))),
                      child: const Row(mainAxisAlignment: MainAxisAlignment.center, children: [Sv('k9cd021', size: 17, color: Colors.white), SizedBox(width: 8), T('Audio', size: 15, w: 700, color: Colors.white)]),
                    ),
                  ),
                ),
              ]),
            ]),
          ),
        ),
        box(const Padding(padding: EdgeInsets.only(bottom: 12), child: T('What’s bothering you?', size: 18, w: 800, ls: -0.01)), t: 22),
        SliverToBoxAdapter(
          child: SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            physics: const BouncingScrollPhysics(),
            padding: const EdgeInsets.symmetric(horizontal: 20),
            child: Row(children: [
              for (final s in const ['Fever', 'Cough and cold', 'Headache', 'Stomach pain', 'Skin rash', 'High sugar', 'BP check', 'Back pain']) ...[
                Tap(
                  scale: 0.94,
                  onTap: () => go(context, 'DocList'),
                  child: Container(
                    height: 40,
                    padding: const EdgeInsets.symmetric(horizontal: 14),
                    decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(999), border: Border.all(color: const Color(0xFFE1E7F0))),
                    child: Center(child: T(s, size: 14, w: 700)),
                  ),
                ),
                const SizedBox(width: 8),
              ],
            ]),
          ),
        ),
        box(
          Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Row(crossAxisAlignment: CrossAxisAlignment.baseline, textBaseline: TextBaseline.alphabetic, children: [
              const Expanded(child: T('Specialties', size: 18, w: 800, ls: -0.01)),
              LinkButton('See all', size: 14, onTap: () => go(context, 'DocList')),
            ]),
            const SizedBox(height: 4),
            GridView.count(
              crossAxisCount: 4,
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              padding: const EdgeInsets.symmetric(vertical: 4),
              mainAxisSpacing: 20,
              crossAxisSpacing: 6,
              childAspectRatio: 0.78,
              children: [
                spec('a317253ebe82560291c70c19aefd0016.png', 'General'),
                spec('4e4dae96b864352bf610d4b160b5951c.png', 'Diabetes'),
                spec('7879705a696870cf447ebb4e7d145a89.png', 'Heart'),
                spec('6499242cdadadb34f30bf34d3aa92c69.png', 'Skin'),
                spec('837dc87e1fd00039f34830100042a665.png', 'Child'),
                spec('2bc8e2da9cff43e89fb852c5c17519d4.png', 'Women'),
                spec('ac3ec0c5788f9ac6b13259bcf839a173.png', 'Bones'),
                spec('52348bc2e2f2485b9d9e5bd93007d370.png', 'Mind'),
              ],
            ),
            const SizedBox(height: 18),
            Row(crossAxisAlignment: CrossAxisAlignment.baseline, textBaseline: TextBaseline.alphabetic, children: [
              const Expanded(child: T('Doctors you can see today', size: 18, w: 800, ls: -0.01)),
              LinkButton('All', size: 14, onTap: () => go(context, 'DocList')),
            ]),
          ]),
          t: 26,
        ),
        SliverToBoxAdapter(
          child: SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            physics: const BouncingScrollPhysics(),
            padding: const EdgeInsets.fromLTRB(20, 2, 20, 10),
            child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              doc('RV', 'Dr. Rohan Verma', 'General physician · 14 yrs',
                  const Pill('Available now', bg: Color(0xFFE3F1EA), fg: Color(0xFF1E6B45), size: 11, w: 800, padX: 9, icon: _LiveDot()), '4.9', '₹399', 'Consult'),
              const SizedBox(width: 12),
              doc('SB', 'Dr. Sana Baig', 'Family medicine · 9 yrs', wait('20 min'), '4.8', '₹349', 'Book'),
              const SizedBox(width: 12),
              doc('PK', 'Dr. Prakash Kulkarni', 'Internal medicine · 22 yrs', wait('6:30 PM'), '4.9', '₹599', 'Book'),
            ]),
          ),
        ),
        box(
          VStack(gap: 26, [
            Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              const Padding(padding: EdgeInsets.only(bottom: 12), child: T('Your last consult', size: 18, w: 800, ls: -0.01)),
              Card2(
                padding: const EdgeInsets.all(14),
                shadow: card,
                child: Column(children: [
                  Row(children: [
                    docAvatar('KI', size: 48, radius: 15, font: 14),
                    const SizedBox(width: 12),
                    const Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [T('Dr. Kavita Iyer', size: 15, w: 800), T('Bones and joints · for Maa · 10 Nov', size: 13, color: kSub)])),
                  ]),
                  const SizedBox(height: 12),
                  Row(children: [
                    Expanded(
                      child: Tap(
                        scale: 0.96,
                        onTap: () => go(context, 'DocSummary'),
                        child: Container(
                          height: 42,
                          decoration: BoxDecoration(borderRadius: BorderRadius.circular(12), border: Border.all(color: kChipLine, width: 1.5)),
                          child: const Row(mainAxisAlignment: MainAxisAlignment.center, children: [Sv('k0c8266', size: 16, color: kSapphire), SizedBox(width: 6), T('Prescription', size: 14, w: 700, color: kSapphire)]),
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Tap(
                        scale: 0.96,
                        onTap: () => go(context, 'DocProfile'),
                        child: Container(
                          height: 42,
                          decoration: BoxDecoration(color: const Color(0xFFEEF3FA), borderRadius: BorderRadius.circular(12)),
                          child: const Row(mainAxisAlignment: MainAxisAlignment.center, children: [Sv('k57d4c8', size: 16, color: kSapphire), SizedBox(width: 6), T('Follow up · ₹199', size: 14, w: 800, color: kSapphire)]),
                        ),
                      ),
                    ),
                  ]),
                ]),
              ),
            ]),
            Card2(
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 14),
              shadow: card,
              child: IntrinsicHeight(
                child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  for (final (k, f) in const [('k329e15', 'Verified doctors'), ('k0c8266', 'Digital prescription'), ('k57d4c8', 'Follow-up in 7 days')].indexed)
                    Expanded(
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 4),
                        decoration: BoxDecoration(border: k > 0 ? const Border(left: BorderSide(color: kLine)) : null),
                        child: Column(children: [
                          Container(
                            width: 36,
                            height: 36,
                            decoration: BoxDecoration(color: const Color(0xFFEEF3FA), borderRadius: BorderRadius.circular(12)),
                            child: Center(child: Sv(f.$1, size: 18, color: kSapphire)),
                          ),
                          const SizedBox(height: 6),
                          T(f.$2, size: 12, w: 700, lh: 1.3, color: const Color(0xFF33445C), align: TextAlign.center),
                        ]),
                      ),
                    ),
                ]),
              ),
            ),
          ]),
          t: 14,
          b: 20,
        ),
      ],
    );
  }
}

class DocListScreen extends StatefulWidget {
  const DocListScreen({super.key});

  @override
  State<DocListScreen> createState() => _DocListScreenState();
}

class _DocListScreenState extends State<DocListScreen> {
  final Set<String> _f = {};
  String _sort = 'Relevance';

  static const _docs = [
    ('MK', 'Dr. Meera Krishnan', 'Family Medicine · 11 yrs', '4.9', 'Available now', '₹449', 'Consult', [Color(0xFFE8F1F0), Color(0xFFB4CCCB)], true, 449, 11, 'F'),
    ('SB', 'Dr. Sana Baig', 'DNB Family Medicine · 9 yrs', '4.8', 'Next in 20 min', '₹349', 'Book', [Color(0xFFF6EEF8), Color(0xFFDCC6E4)], false, 349, 9, 'F'),
    ('PK', 'Dr. Prakash Kulkarni', 'Internal Medicine · 22 yrs', '4.9', 'Next 6:30 PM', '₹599', 'Book', [Color(0xFFFDF1E4), Color(0xFFEFD3B0)], false, 599, 22, 'M'),
    ('AM', 'Dr. Arjun Menon', 'MD General Medicine · 7 yrs', '4.7', 'Next 5:00 PM', '₹299', 'Book', [Color(0xFFE3F1EA), Color(0xFFBFDCCB)], false, 299, 7, 'M'),
  ];

  @override
  Widget build(BuildContext context) {
    final list = _docs.where((d) {
      if (_f.contains('Available now') && !d.$9) return false;
      if (_f.contains('Female doctor') && d.$12 != 'F') return false;
      if (_f.contains('Under ₹400') && d.$10 >= 400) return false;
      if (_f.contains('10+ years') && d.$11 < 10) return false;
      return true;
    }).toList();
    if (_sort == 'Price: low to high') list.sort((a, b) => a.$10.compareTo(b.$10));
    if (_sort == 'Experience') list.sort((a, b) => b.$11.compareTo(a.$11));
    if (_sort == 'Rating') list.sort((a, b) => b.$4.compareTo(a.$4));
    Widget stat(String v, String l, bool first) => Expanded(
          child: Container(
            padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 6),
            decoration: BoxDecoration(border: first ? null : const Border(left: BorderSide(color: Color(0x1FFFFFFF)))),
            child: Column(children: [T(v, size: 17, w: 800, color: Colors.white), T(l, size: 11, color: const Color(0xFFC9D6EA))]),
          ),
        );
    return NScreen(
      underStatusBar: true,
      darkTop: true,
      slivers: [
        SliverToBoxAdapter(
          child: DarkHero(
            radius: 28,
            padding: const EdgeInsets.fromLTRB(20, 18, 20, 18),
            rings: const [(-70, -60, 230, 41)],
            child: Column(children: [
              Row(children: [
                GlassSquare('k09c17d', onTap: () => back(context)),
                const SizedBox(width: 12),
                const Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    T('General physicians', size: 19, w: 800, ls: -0.015, color: Colors.white),
                    T('Fever, cold, BP, infections', size: 13, color: Color(0xFFC9D6EA)),
                  ]),
                ),
                GlassSquare('k51d503', size: 19, onTap: () => go(context, 'Search')),
              ]),
              const SizedBox(height: 16),
              Container(
                decoration: BoxDecoration(color: const Color(0x14FFFFFF), borderRadius: BorderRadius.circular(16), border: Border.all(color: const Color(0x1FFFFFFF))),
                child: IntrinsicHeight(child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [stat('24', 'Doctors', true), stat('6', 'Online now', false), stat('4.8★', 'Avg rating', false), stat('~4 min', 'Wait time', false)])),
              ),
            ]),
          ),
        ),
        box(
          VStack(gap: 12, [
            Tap(
              scale: 0.98,
              onTap: () => go(context, 'DocCall'),
              child: Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(color: const Color(0xFFD5E3E2)),
                  gradient: const LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [Color(0xFFE8F1F0), Color(0xFFF6F7F8)]),
                ),
                child: Row(children: [
                  SizedBox(
                    width: 48,
                    height: 48,
                    child: Stack(clipBehavior: Clip.none, children: [
                      Container(
                        decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(16), boxShadow: [sh(0, 4, 12, const Color(0x0F10243E))]),
                        child: const Center(child: Sv('k838af4', size: 22, color: kSapphire)),
                      ),
                      const Positioned(right: -3, top: -3, child: PulseRing(size: 12, color: Color(0xFF2F9E6E))),
                      Positioned(
                        right: -3,
                        top: -3,
                        child: Container(width: 12, height: 12, decoration: BoxDecoration(shape: BoxShape.circle, color: const Color(0xFF2F9E6E), border: Border.all(color: Colors.white, width: 2))),
                      ),
                    ]),
                  ),
                  const SizedBox(width: 14),
                  const Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      T('Not sure who to pick?', size: 15, w: 800),
                      T('First available doctor in ~4 min · ₹399', size: 13, color: kBody),
                    ]),
                  ),
                  const Pill('Start', bg: kSapphire, fg: Colors.white, size: 13, w: 800, h: 36, padX: 12),
                ]),
              ),
            ),
            SizedBox(
              height: 38,
              child: ListView(
                scrollDirection: Axis.horizontal,
                physics: const BouncingScrollPhysics(),
                clipBehavior: Clip.none,
                children: [
                  Tap(
                    scale: 0.94,
                    onTap: () async {
                      HapticFeedback.selectionClick();
                      final v = await showModalBottomSheet<String>(
                        context: context,
                        backgroundColor: Colors.white,
                        showDragHandle: true,
                        shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
                        builder: (c) => SafeArea(
                          child: Column(mainAxisSize: MainAxisSize.min, children: [
                            for (final o in const ['Relevance', 'Rating', 'Price: low to high', 'Experience'])
                              NRow(title: o, trailing: _sort == o ? const Sv('k4bdee8', size: 18, color: kSapphire) : null, onTap: () => Navigator.pop(c, o)),
                            const SizedBox(height: 8),
                          ]),
                        ),
                      );
                      if (v != null) setState(() => _sort = v);
                    },
                    child: Container(
                      height: 38,
                      padding: const EdgeInsets.symmetric(horizontal: 12),
                      decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(999), border: Border.all(color: kChipLine, width: 1.5)),
                      child: Row(children: [const Sv('kdf8b0f', size: 15, color: kInk), const SizedBox(width: 6), T(_sort, size: 13, w: 700)]),
                    ),
                  ),
                  const SizedBox(width: 8),
                  for (final f in const ['Available now', 'Female doctor', 'Hindi', 'Kannada', 'Under ₹400', '10+ years']) ...[
                    Choice(f, size: 13, padX: 14, selected: _f.contains(f), onTap: () => setState(() => _f.contains(f) ? _f.remove(f) : _f.add(f))),
                    const SizedBox(width: 8),
                  ],
                ],
              ),
            ),
            if (_f.isEmpty) _topPick(),
            Padding(
              padding: const EdgeInsets.fromLTRB(2, 8, 2, 0),
              child: Row(crossAxisAlignment: CrossAxisAlignment.baseline, textBaseline: TextBaseline.alphabetic, children: [
                T(_f.isEmpty ? 'More doctors' : 'Doctors', size: 17, w: 800),
                const Spacer(),
                T('${list.length} available', size: 13, color: kSub),
              ]),
            ),
            for (final d in list) _row(d),
            if (list.isEmpty) const Padding(padding: EdgeInsets.symmetric(vertical: 30), child: T('No doctors match these filters', size: 14, color: kSub, align: TextAlign.center)),
          ]),
          t: 18,
          b: 20,
        ),
      ],
    );
  }

  Widget _topPick() => Tap(
        scale: 0.98,
        onTap: () => go(context, 'DocProfile'),
        child: Container(
          padding: const EdgeInsets.all(18),
          clipBehavior: Clip.antiAlias,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(24),
            gradient: const LinearGradient(begin: Alignment(-0.5, -1), end: Alignment(0.5, 1), colors: [Colors.white, Color(0xFFEEF3FA)]),
            border: Border.all(color: const Color(0xFFE4EAF3)),
            boxShadow: [sh(0, 14, 30, const Color(0x1710243E))],
          ),
          child: Stack(clipBehavior: Clip.none, children: [
            Positioned(right: -58, top: -58, child: Container(width: 160, height: 160, decoration: BoxDecoration(shape: BoxShape.circle, border: Border.all(color: const Color(0x1A2C5A97))))),
            Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              const Row(children: [Sv('k549bff', size: 12, color: Color(0xFF2C5A97)), SizedBox(width: 6), T('TOP PICK FOR YOU', size: 11, w: 800, ls: 0.14, color: Color(0xFF2C5A97))]),
              const SizedBox(height: 12),
              Row(children: [
                docAvatar('RV', size: 72, radius: 22, font: 21, dot: 16),
                const SizedBox(width: 14),
                const Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Row(children: [T('Dr. Rohan Verma', size: 18, w: 800, ls: -0.01), SizedBox(width: 5), Sv('k9a015e', size: 16, color: Color(0xFF2C5A97))]),
                    T('MD, General Medicine · 14 yrs', size: 13, color: kSub),
                    SizedBox(height: 6),
                    Row(children: [
                      Sv('k5f2444', size: 13, color: Color(0xFFE0A43A)),
                      SizedBox(width: 6),
                      T('4.9', size: 13, w: 700),
                      T(' (2,310)', size: 13, color: kMuted),
                      T(' · ', size: 13, color: Color(0xFFC3CEDD)),
                      _LiveDot(),
                      SizedBox(width: 5),
                      Flexible(child: T('Available now', size: 13, w: 700, color: Color(0xFF1E6B45), maxLines: 1, ellipsis: true)),
                    ]),
                  ]),
                ),
              ]),
              const SizedBox(height: 16),
              Row(children: [
                const Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Row(children: [
                      T('₹399', size: 20, w: 700, ls: -0.02),
                      SizedBox(width: 6),
                      T('₹499', size: 13, color: Color(0xFF93A3B8), decoration: TextDecoration.lineThrough),
                    ]),
                    T('8k+ consults · Rx included', size: 12, color: kSub),
                  ]),
                ),
                Container(
                  height: 46,
                  padding: const EdgeInsets.symmetric(horizontal: 18),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(15),
                    gradient: const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFF24508C), kSapphire]),
                    boxShadow: [sh(0, 10, 22, const Color(0x47193A65))],
                  ),
                  child: const Row(children: [Sv('k358ada', size: 17, color: Colors.white), SizedBox(width: 8), T('Consult now', size: 15, w: 800, color: Colors.white)]),
                ),
              ]),
            ]),
          ]),
        ),
      );

  Widget _row(dynamic d) {
    final (String i, String n, String s, String r, String av, String p, String cta, List<Color> g, bool live, int _, int __, String ___) =
        d as (String, String, String, String, String, String, String, List<Color>, bool, int, int, String);
    return Tap(
      scale: 0.98,
      onTap: () => go(context, 'DocProfile'),
      child: Card2(
        padding: const EdgeInsets.all(14),
        shadow: [sh(0, 6, 18, const Color(0x0F10243E))],
        child: Row(children: [
          docAvatar(i, size: 54, radius: 22, font: 21, dot: 16, online: live, gradient: LinearGradient(begin: const Alignment(-0.5, -1), end: const Alignment(0.5, 1), colors: g)),
          const SizedBox(width: 14),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [Flexible(child: T(n, size: 15, w: 800, maxLines: 1, ellipsis: true)), const SizedBox(width: 4), const Sv('k9a015e', size: 16, color: Color(0xFF2C5A97))]),
              T(s, size: 12, color: kSub, maxLines: 1, ellipsis: true),
              const SizedBox(height: 5),
              Row(children: [
                const Sv('k5f2444', size: 12, color: Color(0xFFE0A43A)),
                const SizedBox(width: 3),
                T(r, size: 12, w: 700, color: const Color(0xFF33445C)),
                const T(' · ', size: 12, color: Color(0xFFC3CEDD)),
                if (live) ...[const _LiveDot(), const SizedBox(width: 5)] else ...[const Sv('kc3a889', size: 13, color: kSub), const SizedBox(width: 5)],
                Flexible(child: T(av, size: 12, w: live ? 700 : 600, color: live ? const Color(0xFF1E6B45) : kSub, maxLines: 1, ellipsis: true)),
              ]),
            ]),
          ),
          Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
            T(p, size: 15, w: 700),
            const SizedBox(height: 8),
            Container(
              height: 32,
              padding: const EdgeInsets.symmetric(horizontal: 14),
              decoration: BoxDecoration(borderRadius: BorderRadius.circular(11), border: Border.all(color: kSapphire, width: 1.5)),
              child: Center(child: T(cta, size: 13, w: 800, color: kSapphire)),
            ),
          ]),
        ]),
      ),
    );
  }
}
