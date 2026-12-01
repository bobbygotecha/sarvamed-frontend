import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../dc/dc_native.dart' show dcPickOne;
import '../kit/hero.dart';
import '../kit/kit.dart';
import '../kit/scenes.dart';
import '../nav.dart';

Widget _tick(String t) => Row(mainAxisSize: MainAxisSize.min, children: [const Sv('ka48c6f', size: 13, color: Color(0xFFD6E0EE)), const SizedBox(width: 6), T(t, size: 13, color: const Color(0xFFD6E0EE))]);

class LabHomeScreen extends StatefulWidget {
  const LabHomeScreen({super.key});

  @override
  State<LabHomeScreen> createState() => _LabHomeScreenState();
}

class _LabHomeScreenState extends State<LabHomeScreen> {
  final Set<String> _cart = {};
  static const _tests = [
    ('HbA1c', '3-month sugar average', 399),
    ('Lipid profile', 'Cholesterol and triglycerides', 499),
    ('Vitamin D', '25-OH vitamin D', 799),
    ('Thyroid profile', 'T3, T4, TSH', 349),
    ('CBC', 'Complete blood count', 299),
  ];

  @override
  Widget build(BuildContext context) {
    final card = [sh(0, 6, 18, const Color(0x0F10243E))];
    final total = _tests.where((t) => _cart.contains(t.$1)).fold<int>(0, (a, t) => a + t.$3);
    Widget concern(String i, String l) => Tap(
          scale: 0.92,
          onTap: () => go(context, 'LabTest'),
          child: Column(children: [
            Container(
              width: 68,
              height: 68,
              decoration: const BoxDecoration(shape: BoxShape.circle, gradient: RadialGradient(center: Alignment(0, -0.3), colors: [Colors.white, Color(0xFFE9EEF6)])),
              child: Center(child: img(i, w: 46, h: 46)),
            ),
            const SizedBox(height: 8),
            T(l, size: 13, w: 600, color: const Color(0xFF33445C), maxLines: 1),
          ]),
        );
    Widget pkg(String n, String tests, String tag, String sub, String price, String was, String off, Color c0) => Tap(
          scale: 0.97,
          onTap: () => go(context, 'LabTest'),
          child: Container(
            width: 236,
            clipBehavior: Clip.antiAlias,
            decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(22), border: Border.all(color: kLine), boxShadow: [sh(0, 10, 24, const Color(0x1410243E))]),
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Container(
                padding: const EdgeInsets.fromLTRB(16, 14, 16, 12),
                decoration: BoxDecoration(gradient: LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [c0, const Color(0xFF10243E)])),
                child: Stack(clipBehavior: Clip.none, children: [
                  Positioned(right: -40, top: -38, child: Container(width: 90, height: 90, decoration: BoxDecoration(shape: BoxShape.circle, border: Border.all(color: const Color(0x2EFFFFFF))))),
                  Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Row(children: [
                      T(tests, size: 12, w: 800, color: const Color(0xFFB4CCCB)),
                      const Spacer(),
                      if (tag.isNotEmpty) Pill(tag, bg: const Color(0x29FFFFFF), fg: Colors.white, size: 11, w: 800, h: 22, padX: 8),
                    ]),
                    const SizedBox(height: 6),
                    T(n, size: 17, w: 800, ls: -0.01, color: Colors.white),
                  ]),
                ]),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 14),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  T(sub, size: 13, color: kSub),
                  const SizedBox(height: 10),
                  Row(crossAxisAlignment: CrossAxisAlignment.baseline, textBaseline: TextBaseline.alphabetic, children: [
                    T(price, size: 18, w: 700),
                    const SizedBox(width: 6),
                    T(was, size: 12, color: const Color(0xFF93A3B8), decoration: TextDecoration.lineThrough),
                    const SizedBox(width: 6),
                    T(off, size: 12, w: 800, color: const Color(0xFF1E6B45)),
                    const Spacer(),
                    const Sv('k92cdba', size: 16, color: kSapphire),
                  ]),
                ]),
              ),
            ]),
          ),
        );
    return NScreen(
      underStatusBar: true,
      darkTop: true,
      bottom: _cart.isEmpty
          ? null
          : SheetBar(
              child: Row(children: [
                Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
                  T('${_cart.length} ${_cart.length == 1 ? 'test' : 'tests'}', size: 12, w: 700, color: kSub),
                  T('₹$total', size: 20, w: 800, ls: -0.02),
                ]),
                const SizedBox(width: 14),
                Expanded(child: PrimaryButton('Book home collection', onTap: () => go(context, 'LabTest'))),
              ]),
            ),
      slivers: [
        SliverToBoxAdapter(
          child: DarkHero(
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Row(children: [
                GlassSquare('k09c17d', onTap: () => back(context)),
                const SizedBox(width: 12),
                const Expanded(child: T('Lab tests', size: 17, w: 800, color: Colors.white)),
                Tap(
                  scale: 0.94,
                  onTap: () => go(context, 'Records'),
                  child: Container(
                    height: 36,
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                    decoration: BoxDecoration(color: const Color(0x1AFFFFFF), borderRadius: BorderRadius.circular(999), border: Border.all(color: const Color(0x29FFFFFF))),
                    child: const Row(children: [Sv('k0196e1', size: 15, color: Colors.white), SizedBox(width: 6), T('My reports', size: 13, w: 700, color: Colors.white)]),
                  ),
                ),
              ]),
              const SizedBox(height: 8),
              Row(children: [
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    const T('NABL CERTIFIED LABS', size: 11, w: 800, ls: 0.16, color: Color(0xFFB4CCCB)),
                    const SizedBox(height: 8),
                    const T('Tests at home,\nreports in 24 h', size: 27, w: 800, lh: 1.12, ls: -0.03, color: Colors.white),
                    const SizedBox(height: 12),
                    _tick('Free home collection'),
                    const SizedBox(height: 6),
                    _tick('Slots from 6 AM'),
                    const SizedBox(height: 6),
                    _tick('Up to 60% off'),
                  ]),
                ),
                Bob(dy: 8, ms: 5000, rotate: 0, child: Padding(padding: const EdgeInsets.only(right: 4), child: img('84191ce81e621071d2237e75410d9a23.png', w: 118, h: 150))),
              ]),
              const SizedBox(height: 18),
              Tap(
                scale: 0.98,
                onTap: () => go(context, 'Search'),
                child: Container(
                  height: 50,
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  decoration: BoxDecoration(color: const Color(0x1AFFFFFF), borderRadius: BorderRadius.circular(16), border: Border.all(color: const Color(0x2EFFFFFF))),
                  child: const Row(children: [Sv('k413a71', size: 19, color: Color(0xFFC9D6EA)), SizedBox(width: 10), T('Search tests, like HbA1c', size: 15, color: Color(0xFFC9D6EA))]),
                ),
              ),
            ]),
          ),
        ),
        box(
          VStack(gap: 26, [
            Tap(
              scale: 0.98,
              onTap: () => go(context, 'LabTest'),
              child: Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(color: const Color(0xFFF3DFC6)),
                  gradient: const LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [Color(0xFFFDF6EE), Color(0xFFF6F7F8)]),
                ),
                child: Row(children: [
                  personAvatar('Rajesh Sharma', size: 46, fontSize: 15),
                  const SizedBox(width: 14),
                  const Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      T('DR. VERMA ADVISED', size: 12, w: 800, ls: 0.08, color: Color(0xFF995800)),
                      SizedBox(height: 2),
                      T('HbA1c and Lipid profile for Papa', size: 15, w: 800),
                      T('In Diabetes care package · ₹699', size: 13, color: kBody),
                    ]),
                  ),
                  const Sv('k558ffa', size: 18, color: kSub),
                ]),
              ),
            ),
            Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              const Padding(padding: EdgeInsets.only(bottom: 14), child: T('Shop by health concern', size: 18, w: 800, ls: -0.01)),
              GridView.count(
                crossAxisCount: 4,
                shrinkWrap: true,
                padding: EdgeInsets.zero,
                physics: const NeverScrollableScrollPhysics(),
                mainAxisSpacing: 20,
                crossAxisSpacing: 6,
                childAspectRatio: 0.78,
                children: [
                  concern('6f408519ecc5412d51483a96b35fe6b2.png', 'Full body'),
                  concern('4e4dae96b864352bf610d4b160b5951c.png', 'Diabetes'),
                  concern('7879705a696870cf447ebb4e7d145a89.png', 'Heart'),
                  concern('0eedf203c6ef66b1450c6899fe29a74c.png', 'Vitamins'),
                  concern('ac3ec0c5788f9ac6b13259bcf839a173.png', 'Bones'),
                  concern('2bc8e2da9cff43e89fb852c5c17519d4.png', 'Women'),
                  concern('837dc87e1fd00039f34830100042a665.png', 'Child'),
                  concern('6499242cdadadb34f30bf34d3aa92c69.png', 'Hair and skin'),
                ],
              ),
            ]),
            Row(crossAxisAlignment: CrossAxisAlignment.baseline, textBaseline: TextBaseline.alphabetic, children: [
              const Expanded(child: T('Health packages', size: 18, w: 800, ls: -0.01)),
              LinkButton('See all', size: 14, onTap: () => go(context, 'LabTest')),
            ]),
          ]),
          t: 22,
        ),
        SliverToBoxAdapter(
          child: SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            physics: const BouncingScrollPhysics(),
            padding: const EdgeInsets.fromLTRB(20, 2, 20, 12),
            child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              pkg('Diabetes care', '9 tests', 'Advised for Papa', 'HbA1c · Fasting sugar · Kidney', '₹699', '₹1,200', '42% off', kSapphire),
              const SizedBox(width: 12),
              pkg('Full body checkup', '72 tests', 'Most booked', 'Heart · Liver · Thyroid · Vitamins', '₹1,499', '₹3,400', '56% off', const Color(0xFF2C5A97)),
              const SizedBox(width: 12),
              pkg('Heart health', '14 tests', '', 'Lipids · hs-CRP · ECG at home', '₹1,199', '₹2,100', '43% off', const Color(0xFF2F6E6B)),
              const SizedBox(width: 12),
              pkg('Vitamin profile', '4 tests', '', 'Vitamin D · B12 · Iron', '₹999', '₹1,800', '44% off', const Color(0xFF7A5600)),
            ]),
          ),
        ),
        box(
          VStack(gap: 26, [
            Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              const Padding(padding: EdgeInsets.only(bottom: 12), child: T('Popular tests', size: 18, w: 800, ls: -0.01)),
              NGroup(inset: 14, [
                for (final t in _tests)
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                    child: Row(children: [
                      Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [T(t.$1, size: 15, w: 700), T(t.$2, size: 12, color: kSub, maxLines: 1, ellipsis: true)])),
                      T('₹${t.$3}', size: 15, w: 700),
                      const SizedBox(width: 12),
                      Tap(
                        scale: 0.92,
                        haptic: false,
                        onTap: () {
                          HapticFeedback.selectionClick();
                          setState(() => _cart.contains(t.$1) ? _cart.remove(t.$1) : _cart.add(t.$1));
                        },
                        child: AnimatedContainer(
                          duration: const Duration(milliseconds: 180),
                          width: 74,
                          height: 34,
                          decoration: BoxDecoration(
                            color: _cart.contains(t.$1) ? kSapphire : Colors.white,
                            borderRadius: BorderRadius.circular(11),
                            border: Border.all(color: kSapphire, width: 1.5),
                          ),
                          child: Center(child: T(_cart.contains(t.$1) ? 'Added' : 'Add', size: 13, w: 800, color: _cart.contains(t.$1) ? Colors.white : kSapphire)),
                        ),
                      ),
                    ]),
                  ),
              ]),
            ]),
            Card2(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 18),
              shadow: card,
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                const Padding(padding: EdgeInsets.fromLTRB(8, 0, 8, 14), child: T('HOW IT WORKS', size: 12, w: 800, ls: 0.12, color: kSub)),
                Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  for (final s in const [('k7ce74b', 'Book a slot', 'From 6 AM'), ('k66423d', 'Sample at home', 'By a trained phlebotomist'), ('k0c8266', 'Report in app', 'Explained simply')])
                    Expanded(
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 2),
                        child: Column(children: [
                          Container(width: 42, height: 42, decoration: BoxDecoration(color: const Color(0xFFEEF3FA), borderRadius: BorderRadius.circular(14)), child: Center(child: Sv(s.$1, size: 19, color: kSapphire))),
                          const SizedBox(height: 6),
                          T(s.$2, size: 13, w: 800, align: TextAlign.center),
                          const SizedBox(height: 2),
                          T(s.$3, size: 11, lh: 1.35, color: kSub, align: TextAlign.center),
                        ]),
                      ),
                    ),
                ]),
              ]),
            ),
            Tap(
              scale: 0.98,
              onTap: () => go(context, 'RxUpload'),
              child: CustomPaint(
                painter: _Dash(),
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                  child: Row(children: [
                    Container(width: 40, height: 40, decoration: BoxDecoration(color: const Color(0xFFEEF3FA), borderRadius: BorderRadius.circular(12)), child: const Center(child: Sv('k75fa5b', size: 19, color: kSapphire))),
                    const SizedBox(width: 12),
                    const Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [T('Have a doctor’s test slip?', size: 15, w: 700), T('Upload it and we’ll book the right tests', size: 13, color: kSub)])),
                    const Sv('k619d45', size: 18, color: kMuted),
                  ]),
                ),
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

class _Dash extends CustomPainter {
  @override
  void paint(Canvas canvas, Size s) {
    final r = RRect.fromRectAndRadius(Offset.zero & s, const Radius.circular(18));
    canvas.drawRRect(r, Paint()..color = Colors.white);
    final p = Paint()
      ..color = const Color(0xFFA9B7CB)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.5;
    for (final m in (Path()..addRRect(r.deflate(0.75))).computeMetrics()) {
      for (double d = 0; d < m.length; d += 9) {
        canvas.drawPath(m.extractPath(d, d + 5), p);
      }
    }
  }

  @override
  bool shouldRepaint(_Dash old) => false;
}

class LabTestScreen extends StatefulWidget {
  const LabTestScreen({super.key});

  @override
  State<LabTestScreen> createState() => _LabTestScreenState();
}

class _LabTestScreenState extends State<LabTestScreen> {
  final Set<String> _who = {'Papa'};
  String _slot = 'Sat 28 Nov, 6:30 AM';

  @override
  Widget build(BuildContext context) {
    final n = _who.length;
    Widget group(String tag, Color bg, Color fg, List<(String, String)> tests, {bool line = true}) => Container(
          padding: const EdgeInsets.symmetric(vertical: 14),
          decoration: BoxDecoration(border: line ? const Border(top: BorderSide(color: kLine)) : null),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Row(children: [Pill(tag, bg: bg, fg: fg, w: 800, h: 26), const Spacer(), T('${tests.length} tests', size: 12, color: kMuted)]),
            for (final t in tests)
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Container(
                    margin: const EdgeInsets.only(top: 2),
                    width: 18,
                    height: 18,
                    decoration: const BoxDecoration(shape: BoxShape.circle, color: Color(0xFFE3F1EA)),
                    child: const Center(child: Sv('kb65fb9', size: 10, color: Color(0xFF1E6B45))),
                  ),
                  const SizedBox(width: 10),
                  Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [T(t.$1, size: 14, w: 700), T(t.$2, size: 12, color: kSub)])),
                ]),
              ),
          ]),
        );
    Widget person(String name, String full) {
      final on = _who.contains(name);
      return Expanded(
        child: Tap(
          scale: 0.95,
          onTap: () => setState(() {
            if (on && _who.length > 1) {
              _who.remove(name);
            } else {
              _who.add(name);
            }
          }),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 200),
            padding: const EdgeInsets.fromLTRB(6, 14, 6, 12),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: on ? kSapphire : const Color(0xFFE8EDF4), width: 1.5),
              boxShadow: on ? [sh(0, 8, 18, const Color(0x1A193A65))] : const [],
            ),
            child: Column(children: [
              SizedBox(
                width: 44,
                height: 44,
                child: Stack(clipBehavior: Clip.none, children: [
                  personAvatar(full, size: 44, fontSize: 14),
                  Positioned(
                    right: -4,
                    bottom: -4,
                    child: AnimatedScale(
                      scale: on ? 1 : 0,
                      duration: const Duration(milliseconds: 220),
                      curve: Curves.easeOutBack,
                      child: Container(
                        width: 20,
                        height: 20,
                        decoration: BoxDecoration(shape: BoxShape.circle, color: kSapphire, border: Border.all(color: Colors.white, width: 2)),
                        child: const Center(child: Sv('kc03364', size: 11, color: Colors.white)),
                      ),
                    ),
                  ),
                ]),
              ),
              const SizedBox(height: 8),
              T(name, size: 14, w: 700),
            ]),
          ),
        ),
      );
    }

    Widget choice(String icon, String k, String v, VoidCallback onTap) => Tap(
          scale: 0.98,
          onTap: onTap,
          child: Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(16), border: Border.all(color: const Color(0xFFE1E7F0), width: 1.5)),
            child: Row(children: [
              Container(width: 40, height: 40, decoration: BoxDecoration(color: const Color(0xFFEEF3FA), borderRadius: BorderRadius.circular(13)), child: Center(child: Sv(icon, size: 19, color: kSapphire))),
              const SizedBox(width: 12),
              Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [T(k, size: 12, w: 700, color: kSub), T(v, size: 15, w: 800, maxLines: 1, ellipsis: true)])),
              const T('Change', size: 14, w: 800, color: kSapphire),
            ]),
          ),
        );
    return NScreen(
      underStatusBar: true,
      darkTop: true,
      bottom: SheetBar(
        child: Row(children: [
          Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
            T('$n ${n == 1 ? 'person' : 'people'} · 9 tests', size: 12, w: 700, color: kSub),
            T('₹${699 * n}', size: 20, w: 800, ls: -0.02),
          ]),
          const SizedBox(width: 14),
          Expanded(
            child: PrimaryButton('Pay ₹${699 * n}', icon: const Sv('k5520fc', size: 17, color: Colors.white), onTap: () {
              HapticFeedback.heavyImpact();
              go(context, 'LabBooked');
            }),
          ),
        ]),
      ),
      slivers: [
        SliverToBoxAdapter(
          child: DarkHero(
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Row(children: [
                GlassSquare('k09c17d', onTap: () => back(context)),
                const SizedBox(width: 12),
                const Expanded(child: T('Health package', size: 15, w: 700, color: Color(0xFFC9D6EA))),
              ]),
              const SizedBox(height: 10),
              Row(children: [
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    const Pill('Advised for Papa', bg: Color(0x29E9A15C), fg: Color(0xFFF2C08F), w: 800, h: 26, icon: Sv('kbe451d', size: 12, color: Color(0xFFF2C08F))),
                    const SizedBox(height: 10),
                    const T('Diabetes care', size: 28, w: 800, lh: 1.1, ls: -0.03, color: Colors.white),
                    const SizedBox(height: 4),
                    const T('9 tests · Thyrocare · NABL certified', size: 13, color: Color(0xFFC9D6EA)),
                    const SizedBox(height: 14),
                    Row(crossAxisAlignment: CrossAxisAlignment.center, children: [
                      const T('₹699', size: 30, w: 700, ls: -0.03, color: Colors.white),
                      const SizedBox(width: 8),
                      const T('₹1,200', size: 15, color: Color(0xFF9FB3CF), decoration: TextDecoration.lineThrough),
                      const SizedBox(width: 8),
                      Container(
                        height: 24,
                        padding: const EdgeInsets.symmetric(horizontal: 8),
                        decoration: BoxDecoration(color: const Color(0x2E7FD3A8), borderRadius: BorderRadius.circular(8)),
                        child: const Center(child: T('42% off', size: 12, w: 800, color: Color(0xFF9BE3BE))),
                      ),
                    ]),
                  ]),
                ),
                Bob(dy: 8, ms: 5000, rotate: 0, child: img('84191ce81e621071d2237e75410d9a23.png', w: 104, h: 140)),
              ]),
              const SizedBox(height: 16),
              Container(
                decoration: BoxDecoration(color: const Color(0x14FFFFFF), borderRadius: BorderRadius.circular(16), border: Border.all(color: const Color(0x1FFFFFFF))),
                child: IntrinsicHeight(
                  child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                    for (final (k, f) in const [('ke276db', 'Report in 24 h'), ('kcd1612', '1 blood sample'), ('k221b17', 'Free pickup')].indexed)
                      Expanded(
                        child: Container(
                          padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 4),
                          decoration: BoxDecoration(border: k > 0 ? const Border(left: BorderSide(color: Color(0x1FFFFFFF))) : null),
                          child: Column(children: [Sv(f.$1, size: 16, color: Colors.white), const SizedBox(height: 4), T(f.$2, size: 12, w: 700, color: Colors.white)]),
                        ),
                      ),
                  ]),
                ),
              ),
            ]),
          ),
        ),
        box(
          VStack(gap: 18, [
            Tap(
              scale: 0.98,
              onTap: () => go(context, 'Analysis'),
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(18), border: Border.all(color: const Color(0xFFE8EDF4))),
                child: Row(children: [
                  Container(width: 40, height: 40, decoration: BoxDecoration(color: const Color(0xFFFDF1E4), borderRadius: BorderRadius.circular(13)), child: const Center(child: Sv('k66423d', size: 19, color: Color(0xFF995800)))),
                  const SizedBox(width: 12),
                  const Expanded(child: Rt([R('Why this package? ', w: 700, color: kInk), R('Papa’s HbA1c was 7.4% on 14 Nov. Dr. Verma asked to recheck sugar and cholesterol.')], size: 13, lh: 1.45, color: kBody)),
                  const Sv('k619d45', size: 18, color: kMuted),
                ]),
              ),
            ),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
              decoration: BoxDecoration(color: const Color(0xFFFDF6EE), borderRadius: BorderRadius.circular(18), border: Border.all(color: const Color(0xFFF3DFC6))),
              child: const Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Sv('ke2f0be', size: 20, color: Color(0xFF995800)),
                SizedBox(width: 12),
                Expanded(child: Rt([R('Fast for 10 to 12 hours. ', w: 700, color: kInk), R('Water is fine. Take BP medicines as usual, but skip Metformin until after the sample.')], size: 13, lh: 1.5, color: Color(0xFF2A3A52))),
              ]),
            ),
            Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              const Padding(padding: EdgeInsets.only(bottom: 10), child: T('Who’s getting tested?', size: 17, w: 800)),
              Row(children: [person('You', 'Ananya Sharma'), const SizedBox(width: 10), person('Papa', 'Rajesh Sharma'), const SizedBox(width: 10), person('Maa', 'Sunita Sharma')]),
            ]),
            Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              const Padding(padding: EdgeInsets.only(bottom: 10), child: T('Home collection', size: 17, w: 800)),
              choice('k052533', 'Papa’s home', '12, 4th Cross, Jayanagar', () => go(context, 'Addresses')),
              const SizedBox(height: 8),
              choice('k7ce74b', 'Collection time', _slot, () async {
                final v = await dcPickOne(context, 'Collection time', const ['Sat 28 Nov, 6:30 AM', 'Sat 28 Nov, 7:00 AM', 'Sat 28 Nov, 8:00 AM', 'Sun 29 Nov, 6:30 AM', 'Sun 29 Nov, 7:30 AM']);
                if (v != null) setState(() => _slot = v);
              }),
            ]),
            Card2(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
              shadow: [sh(0, 6, 18, const Color(0x0F10243E))],
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                const Padding(
                  padding: EdgeInsets.only(top: 14),
                  child: Row(crossAxisAlignment: CrossAxisAlignment.baseline, textBaseline: TextBaseline.alphabetic, children: [T('What’s included', size: 17, w: 800), Spacer(), T('9 tests', size: 13, color: kSub)]),
                ),
                group('Sugar', const Color(0xFFFDF1E4), const Color(0xFF995800), const [
                  ('HbA1c', 'Average sugar over 3 months'),
                  ('Fasting blood sugar', 'After 10 to 12 hours without food'),
                  ('Insulin, fasting', 'How well insulin is working'),
                ], line: false),
                group('Kidney', const Color(0xFFE8F1F0), const Color(0xFF2F6E6B), const [('Kidney function', 'Creatinine, urea, eGFR'), ('Urine microalbumin', 'Early kidney check for diabetes')]),
                group('Heart', const Color(0xFFEEF3FA), kSapphire, const [('Lipid profile', 'Cholesterol, HDL, LDL, triglycerides'), ('hs-CRP', 'Inflammation linked to heart risk')]),
                group('Other', kBg, kBody, const [('Urine routine', 'Sugar and protein in urine'), ('Vitamin B12', 'Often low on long-term Metformin')]),
              ]),
            ),
          ]),
          t: 20,
          b: 20,
        ),
      ],
    );
  }
}

class LabBookedScreen extends StatelessWidget {
  const LabBookedScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final top = MediaQuery.paddingOf(context).top;
    Widget step(String t, String when, int state, {bool last = false}) => IntrinsicHeight(
          child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Column(children: [
              Container(
                width: 22,
                height: 22,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: state == 2 ? const Color(0xFF1E6B45) : Colors.white,
                  border: state == 2 ? null : Border.all(color: state == 1 ? const Color(0xFF2C5A97) : const Color(0xFFC3CEDD), width: state == 1 ? 6 : 2),
                ),
                child: state == 2 ? const Center(child: Sv('k4ccb9c', size: 12, color: Colors.white)) : null,
              ),
              if (!last)
                Expanded(
                  child: Container(
                    width: 2,
                    constraints: const BoxConstraints(minHeight: 12),
                    margin: const EdgeInsets.symmetric(vertical: 4),
                    decoration: BoxDecoration(color: state == 2 ? const Color(0xFF1E6B45) : const Color(0xFFE1E7F0), borderRadius: BorderRadius.circular(2)),
                  ),
                ),
            ]),
            const SizedBox(width: 14),
            Expanded(
              child: Padding(
                padding: EdgeInsets.only(bottom: last ? 0 : 14),
                child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Expanded(child: T(t, size: 14, w: 700, color: state == 0 ? kMuted : kInk)),
                  T(when, size: 13, color: kSub),
                ]),
              ),
            ),
          ]),
        );
    return scene(children: [
      const SoftBackdrop(),
      Positioned(top: top + 18, right: 20, child: IconBtn('k4b8ed7', label: 'Close', onTap: () => Navigator.of(context, rootNavigator: true).popUntil((r) => r.isFirst))),
      Positioned(
        top: top + 30,
        left: 0,
        right: 0,
        child: Column(children: [
          const SizedBox(
            width: 232,
            height: 200,
            child: Stack(alignment: Alignment.center, children: [
              Confetti(width: 232, height: 220),
              MascotFrames(MascotFrames.happy, size: 190, halo: Color(0x80B4CCCB), pop: true),
            ]),
          ),
          Transform.translate(
            offset: const Offset(0, -6),
            child: const Column(children: [
              T('Test booked', size: 26, w: 800, ls: -0.02),
              SizedBox(height: 4),
              T('Home collection · Fri 27 Nov, 7:00 – 8:00 AM', size: 14, color: kBody),
            ]),
          ),
        ]),
      ),
      Positioned(
        left: 0,
        right: 0,
        bottom: 0,
        child: GlassSheet(
          padding: const EdgeInsets.fromLTRB(22, 24, 22, 22),
          child: VStack(gap: 14, [
            Card2(
              shadow: [sh(0, 6, 18, const Color(0x0F10243E))],
              child: Column(children: [
                step('Booked', 'Today, 6:52 PM', 2),
                step('Phlebotomist assigned', 'Tomorrow by 6 AM', 1),
                step('Sample collected', '', 0),
                step('Report ready', 'Within 24 hours', 0, last: true),
              ]),
            ),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
              decoration: BoxDecoration(color: const Color(0xFFFDF6EE), borderRadius: BorderRadius.circular(18)),
              child: const Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Sv('k8edf6f', size: 20, color: Color(0xFF995800)),
                SizedBox(width: 12),
                Expanded(child: Rt([R('We’ll remind Papa to start fasting at '), R('8 PM tonight', w: 700, color: kInk), R('.')], size: 13, lh: 1.5, color: Color(0xFF2A3A52))),
              ]),
            ),
            PrimaryButton('See how reports look', onTap: () => go(context, 'Analysis')),
            SizedBox(
              height: 48,
              child: Center(child: LinkButton('Back to Home', onTap: () => Navigator.of(context, rootNavigator: true).popUntil((r) => r.isFirst))),
            ),
          ]),
        ),
      ),
    ]);
  }
}
