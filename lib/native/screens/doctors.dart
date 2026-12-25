import 'dart:async';
import 'dart:ui' show ImageFilter;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/data/api_exception.dart';
import '../../core/providers.dart';
import '../data/consults.dart';
import '../data/doctors.dart';
import '../data/family.dart';
import '../data/format.dart';
import '../kit/actions.dart';
import '../kit/hero.dart';
import '../kit/kit.dart';
import '../kit/scenes.dart';
import '../nav.dart';
import '../data/app_link.dart';
import 'consults.dart';

const _avatarGrad = LinearGradient(begin: Alignment(-0.5, -1), end: Alignment(0.5, 1), colors: [kSky, Color(0xFFB9CBE6)]);

Widget docAvatar(String i,
        {double size = 52, double radius = 17, double font = 16, Gradient gradient = _avatarGrad, bool online = true, double dot = 14}) =>
    SizedBox(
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
            child: Container(
                width: dot,
                height: dot,
                decoration: BoxDecoration(shape: BoxShape.circle, color: kLive, border: Border.all(color: Colors.white, width: 3))),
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
        child: Container(width: 7, height: 7, decoration: const BoxDecoration(shape: BoxShape.circle, color: kLive)),
      );
}

class DocHomeScreen extends ConsumerWidget {
  const DocHomeScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    const card = cardShadow;
    final docs = [...?ref.watch(doctorsProvider).valueOrNull]..sort((a, b) => (b.online ? 1 : 0) - (a.online ? 1 : 0));
    final live = !ref.watch(sampleModeProvider);
    final consults = live ? (ref.watch(consultsProvider).valueOrNull ?? const <Consult>[]) : const <Consult>[];
    final next = consults.where((c) => c.upcoming).fold<Consult?>(
        null, (b, c) => b == null || (c.startAt ?? DateTime(0)).isBefore(b.startAt ?? DateTime(0)) ? c : b);
    final lastDone = consults.where((c) => c.status == 'completed').firstOrNull;
    final specs = live ? ref.watch(specialtiesProvider).valueOrNull : null;
    final online = docs.where((d) => d.online).toList();
    final best = online.fold<Doctor?>(null, (b, d) => b == null || d.rating > b.rating ? d : b) ?? docs.firstOrNull;
    final cheapest = online.fold<Doctor?>(null, (b, d) => b == null || d.fee < b.fee ? d : b);
    void open(Doctor? d) {
      if (d != null) selectedDoctorId = d.id;
      go(context, d == null ? 'DocList' : 'DocProfile');
    }

    Widget spec(String img0, String label) => Tap(
          scale: 0.92,
          onTap: () => go(context, 'DocList'),
          child: Column(children: [
            Container(
              width: 68,
              height: 68,
              decoration: const BoxDecoration(
                  shape: BoxShape.circle, gradient: RadialGradient(center: Alignment(0, -0.3), colors: [Colors.white, kFieldLine])),
              child: Center(child: img(img0, w: 46, h: 46)),
            ),
            const SizedBox(height: 8),
            T(label, size: 13, w: 600, color: kInk2),
          ]),
        );
    Widget wait(String t) => Pill(t, bg: kBg, fg: kBody, size: 11, w: 800, padX: 9, icon: const Sv('k7a6e82', size: 12, color: kBody));
    Widget doc(Doctor d) => Tap(
          scale: 0.97,
          onTap: () => open(d),
          child: Container(
            width: 228,
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(22), boxShadow: card),
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Row(children: [
                docAvatar(d.initials, gradient: d.avatar, online: d.online),
                const SizedBox(width: 12),
                Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  T(d.name, size: 15, w: 800, maxLines: 1, ellipsis: true),
                  T(d.line, size: 12, color: kSub, ellipsis: true),
                ])),
              ]),
              const SizedBox(height: 12),
              Row(children: [
                d.online
                    ? const Pill('Available now', bg: kGreenTint, fg: kGreen, size: 11, w: 800, padX: 9, icon: _LiveDot())
                    : wait(d.availability.replaceFirst('Next in ', '').replaceFirst('Next ', '')),
                const Spacer(),
                const Sv('k5f2444', size: 13, color: kStar),
                const SizedBox(width: 3),
                T(d.ratingText, size: 13, w: 800),
              ]),
              const SizedBox(height: 12),
              Container(height: 1, color: kLine),
              const SizedBox(height: 10),
              Row(children: [
                T(rupees(d.fee), size: 16, w: 700),
                const Spacer(),
                Pill(d.online ? 'Consult' : 'Book', bg: kSapphire, fg: Colors.white, size: 13, w: 800, h: 34, padX: 14),
              ]),
            ]),
          ),
        );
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
                  onTap: () => go(context, live ? 'Consults' : 'Records'),
                  child: Container(
                    height: 36,
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                    decoration:
                        BoxDecoration(color: kWhite10, borderRadius: BorderRadius.circular(999), border: Border.all(color: kWhite16)),
                    child: const Row(children: [
                      Sv('k0196e1', size: 15, color: Colors.white),
                      SizedBox(width: 6),
                      T('My consults', size: 13, w: 700, color: Colors.white)
                    ]),
                  ),
                ),
              ]),
              const SizedBox(height: 16),
              Tap(
                scale: 0.98,
                onTap: () => openMedicineSearch(context),
                child: const LiquidGlass(
                  height: 50,
                  dark: true,
                  padding: EdgeInsets.symmetric(horizontal: 18),
                  child: Row(children: [
                    Sv('k413a71', size: 19, color: kOnDark),
                    SizedBox(width: 10),
                    T('Search symptoms or specialties', size: 15, color: kOnDark)
                  ]),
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
                          decoration:
                              BoxDecoration(shape: BoxShape.circle, gradient: _avatarGrad, border: Border.all(color: kNavyMid, width: 2)),
                          child: Center(child: T(k < docs.length ? docs[k].initials : '', size: 11, w: 800, color: kSapphire)),
                        ),
                      ),
                  ]),
                ),
                const SizedBox(width: 10),
                Expanded(
                    child: Rt([
                  R(online.length == 1 ? '1 doctor online' : '${online.length} doctors online', w: 700, color: Colors.white),
                  if (!live) const R(' · wait about 4 min'),
                ], size: 13, color: kOnDark)),
              ]),
              const SizedBox(height: 12),
              T(live ? 'Talk to a doctor\nfrom home' : 'Talk to a doctor\nin under 10 minutes',
                  size: 28, w: 800, lh: 1.12, ls: -0.03, color: Colors.white),
              const SizedBox(height: 8),
              T(
                  live
                      ? '${tr('E-prescription included')}${cheapest == null ? '' : ' · ${tr('from')} ${rupees(cheapest.fee)}'}'
                      : 'General physician · e-prescription included${cheapest == null ? '' : ' · ${rupees(cheapest.fee)}'}',
                  size: 14,
                  color: kOnDark),
              const SizedBox(height: 18),
              Row(children: [
                Expanded(
                  flex: 14,
                  child: Tap(
                    scale: 0.97,
                    onTap: () => open(best),
                    child: Container(
                      height: 52,
                      decoration:
                          BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(16), boxShadow: [sh(0, 14, 30, kShade35)]),
                      child: const Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                        Sv('k358ada', size: 18, color: kSapphire),
                        SizedBox(width: 10),
                        T('Video consult', size: 15, w: 800, color: kSapphire)
                      ]),
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  flex: 10,
                  child: Tap(
                    scale: 0.97,
                    onTap: () => open(best),
                    child: Container(
                      height: 52,
                      decoration:
                          BoxDecoration(color: kWhite08, borderRadius: BorderRadius.circular(16), border: Border.all(color: kWhite30)),
                      child: const Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                        Sv('k9cd021', size: 17, color: Colors.white),
                        SizedBox(width: 8),
                        T('Audio', size: 15, w: 700, color: Colors.white)
                      ]),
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
              for (final s in const [
                'Fever',
                'Cough and cold',
                'Headache',
                'Stomach pain',
                'Skin rash',
                'High sugar',
                'BP check',
                'Back pain'
              ]) ...[
                Tap(
                  scale: 0.94,
                  onTap: () => go(context, 'DocList'),
                  child: Container(
                    height: 40,
                    padding: const EdgeInsets.symmetric(horizontal: 14),
                    decoration:
                        BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(999), border: Border.all(color: kBorder)),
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
              children: specs != null && specs.isNotEmpty
                  ? [for (final sp in specs.take(8)) spec(_specImage(sp), sp)]
                  : [
                spec('a317253ebe82560291c70c19aefd0016.png', 'General'),
                spec('4e4dae96b864352bf610d4b160b5951c.png', 'Diabetes'),
                spec('7879705a696870cf447ebb4e7d145a89.webp', 'Heart'),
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
              for (final (k, d) in docs.take(4).indexed) ...[if (k > 0) const SizedBox(width: 12), doc(d)],
              if (docs.isEmpty && live && ref.watch(doctorsProvider).hasValue)
                const SizedBox(
                  key: ValueKey('doctors-empty'),
                  width: 300,
                  child: Card2(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      T('No doctors available yet', size: 15, w: 800),
                      SizedBox(height: 4),
                      T('Doctors show here as soon as they start seeing patients on SarvaMed.', size: 13, lh: 1.45, color: kSub),
                    ]),
                  ),
                )
              else if (docs.isEmpty)
                for (var k = 0; k < 2; k++) ...[
                  if (k > 0) const SizedBox(width: 12),
                  const SizedBox(width: 228, child: SkeletonCard(lines: 3))
                ],
            ]),
          ),
        ),
        box(
          VStack(gap: 26, [
            if (live && next != null)
              Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                const Padding(padding: EdgeInsets.only(bottom: 12), child: T('Your next consult', size: 18, w: 800, ls: -0.01)),
                _consultCard(context, ref, next),
              ]),
            if (live && lastDone != null)
              Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                const Padding(padding: EdgeInsets.only(bottom: 12), child: T('Your last consult', size: 18, w: 800, ls: -0.01)),
                _consultCard(context, ref, lastDone),
              ]),
            if (!live)
            Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              const Padding(padding: EdgeInsets.only(bottom: 12), child: T('Your last consult', size: 18, w: 800, ls: -0.01)),
              Card2(
                padding: const EdgeInsets.all(14),
                shadow: card,
                child: Column(children: [
                  Row(children: [
                    docAvatar('KI', size: 48, radius: 15, font: 14),
                    const SizedBox(width: 12),
                    const Expanded(
                        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      T('Dr. Kavita Iyer', size: 15, w: 800),
                      T('Bones and joints · for Maa · 10 Nov', size: 13, color: kSub)
                    ])),
                  ]),
                  const SizedBox(height: 12),
                  Row(children: [
                    Expanded(
                      child: Tap(
                        scale: 0.96,
                        onTap: () => go(context, 'DocSummary'),
                        child: Container(
                          height: 42,
                          decoration:
                              BoxDecoration(borderRadius: BorderRadius.circular(12), border: Border.all(color: kChipLine, width: 1.5)),
                          child: const Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                            Sv('k0c8266', size: 16, color: kSapphire),
                            SizedBox(width: 6),
                            T('Prescription', size: 14, w: 700, color: kSapphire)
                          ]),
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Tap(
                        scale: 0.96,
                        onTap: () => go(context, 'DocProfile'),
                        child: LiquidGlass(height: 42, radius: 12, tint: const Color(0xD9E3ECF8), child: const Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                            Sv('k57d4c8', size: 16, color: kSapphire),
                            SizedBox(width: 6),
                            T('Follow up · ₹199', size: 14, w: 800, color: kSapphire)
                          ])),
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
                  for (final (k, f) in [
                    ('k329e15', 'Verified doctors'),
                    ('k0c8266', 'Digital prescription'),
                    live ? ('k0196e1', 'Notes saved to Records') : ('k57d4c8', 'Follow-up in 7 days')
                  ].indexed)
                    Expanded(
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 4),
                        decoration: BoxDecoration(border: k > 0 ? const Border(left: BorderSide(color: kLine)) : null),
                        child: Column(children: [
                          IconTile(f.$1, size: 36, iconSize: 18),
                          const SizedBox(height: 6),
                          T(f.$2, size: 12, w: 700, lh: 1.3, color: kInk2, align: TextAlign.center),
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

/// A picture for a specialty, by its name.
String _specImage(String name) {
  final n = name.toLowerCase();
  if (n.contains('diabet') || n.contains('endocr')) return '4e4dae96b864352bf610d4b160b5951c.png';
  if (n.contains('cardio') || n.contains('heart')) return '7879705a696870cf447ebb4e7d145a89.webp';
  if (n.contains('derma') || n.contains('skin')) return '6499242cdadadb34f30bf34d3aa92c69.png';
  if (n.contains('pediat') || n.contains('paediat') || n.contains('child')) return '837dc87e1fd00039f34830100042a665.png';
  if (n.contains('gyn') || n.contains('women') || n.contains('obst')) return '2bc8e2da9cff43e89fb852c5c17519d4.png';
  if (n.contains('ortho') || n.contains('bone')) return 'ac3ec0c5788f9ac6b13259bcf839a173.png';
  if (n.contains('psych') || n.contains('mind')) return '52348bc2e2f2485b9d9e5bd93007d370.png';
  return 'a317253ebe82560291c70c19aefd0016.png';
}

/// A consult on the doctors page: who, when, its status; opens its details.
Widget _consultCard(BuildContext context, WidgetRef ref, Consult c) {
  final (label, bg, fg) = consultStatus(c);
  return Tap(
    scale: 0.98,
    onTap: () => showConsult(context, ref, c),
    child: Card2(
      padding: const EdgeInsets.all(14),
      shadow: cardShadow,
      child: Row(children: [
        docAvatar(c.initials, size: 48, radius: 15, font: 14, online: false),
        const SizedBox(width: 12),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            T(c.doctorName, size: 15, w: 800, ellipsis: true),
            T([if (c.specialty.isNotEmpty) c.specialty, consultWhen(c.startAt)].join(' · '), size: 13, color: kSub, ellipsis: true),
          ]),
        ),
        const SizedBox(width: 8),
        Pill(label, bg: bg, fg: fg, size: 11, w: 800, padX: 8),
      ]),
    ),
  );
}

class DocListScreen extends ConsumerStatefulWidget {
  const DocListScreen({super.key});

  @override
  ConsumerState<DocListScreen> createState() => _DocListScreenState();
}

class _DocListScreenState extends ConsumerState<DocListScreen> {
  final Set<String> _f = {};
  String _sort = 'Relevance';

  void _open(Doctor d) {
    selectedDoctorId = d.id;
    go(context, 'DocProfile');
  }

  @override
  Widget build(BuildContext context) {
    final all = ref.watch(doctorsProvider);
    final docs = all.valueOrNull ?? const <Doctor>[];
    final pick = docs.where((d) => d.online).fold<Doctor?>(null, (b, d) => b == null || d.rating > b.rating ? d : b);
    final list = docs.where((d) {
      if (_f.isEmpty && d == pick) return false;
      if (_f.contains('Available now') && !d.online) return false;
      if (_f.contains('Female doctor') && !d.female) return false;
      if (_f.contains('Hindi') && !d.languages.contains('Hindi')) return false;
      if (_f.contains('Kannada') && !d.languages.contains('Kannada')) return false;
      if (_f.contains('Under ₹400') && d.fee >= 400) return false;
      if (_f.contains('10+ years') && d.years < 10) return false;
      return true;
    }).toList();
    if (_sort == 'Price: low to high') list.sort((a, b) => a.fee.compareTo(b.fee));
    if (_sort == 'Experience') list.sort((a, b) => b.years.compareTo(a.years));
    if (_sort == 'Rating') list.sort((a, b) => b.rating.compareTo(a.rating));
    final first = docs.where((d) => d.online).fold<Doctor?>(null, (b, d) => b == null || d.fee < b.fee ? d : b);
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
                    T('Fever, cold, BP, infections', size: 13, color: kOnDark),
                  ]),
                ),
                GlassSquare('k51d503', size: 19, onTap: () => openMedicineSearch(context)),
              ]),
              const SizedBox(height: 16),
              GlassStrip([
                GlassStat('${docs.length}', 'Doctors'),
                GlassStat('${docs.where((d) => d.online).length}', 'Online now'),
                GlassStat(
                    docs.isEmpty ? '–' : (docs.fold<double>(0, (a, d) => a + d.rating) / docs.length).toStringAsFixed(1), 'Avg rating',
                    star: true),
                const GlassStat('~4 min', 'Wait time'),
              ]),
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
                  border: Border.all(color: kTealLine),
                  gradient: const LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [kTealTint, kPaper]),
                ),
                child: Row(children: [
                  SizedBox(
                    width: 48,
                    height: 48,
                    child: Stack(clipBehavior: Clip.none, children: [
                      Container(
                        decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(16), boxShadow: softShadow),
                        child: const Center(child: Sv('k838af4', size: 22, color: kSapphire)),
                      ),
                      const Positioned(right: -3, top: -3, child: PulseRing(size: 12, color: kLive)),
                      Positioned(
                        right: -3,
                        top: -3,
                        child: Container(
                            width: 12,
                            height: 12,
                            decoration:
                                BoxDecoration(shape: BoxShape.circle, color: kLive, border: Border.all(color: Colors.white, width: 2))),
                      ),
                    ]),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      T('Not sure who to pick?', size: 15, w: 800),
                      T(
                          first == null
                              ? 'We’ll connect you to the first available doctor'
                              : 'First available doctor in ~4 min · ${rupees(first.fee)}',
                          size: 13,
                          color: kBody),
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
                      final v = await pickOne(context, 'Sort by', const ['Relevance', 'Rating', 'Price: low to high', 'Experience'],
                          current: _sort);
                      if (v != null) setState(() => _sort = v);
                    },
                    child: Container(
                      height: 38,
                      padding: const EdgeInsets.symmetric(horizontal: 12),
                      decoration: BoxDecoration(
                          color: Colors.white, borderRadius: BorderRadius.circular(999), border: Border.all(color: kChipLine, width: 1.5)),
                      child:
                          Row(children: [const Sv('kdf8b0f', size: 15, color: kInk), const SizedBox(width: 6), T(_sort, size: 13, w: 700)]),
                    ),
                  ),
                  const SizedBox(width: 8),
                  for (final f in const ['Available now', 'Female doctor', 'Hindi', 'Kannada', 'Under ₹400', '10+ years']) ...[
                    Choice(f,
                        size: 13,
                        padX: 14,
                        selected: _f.contains(f),
                        onTap: () => setState(() => _f.contains(f) ? _f.remove(f) : _f.add(f))),
                    const SizedBox(width: 8),
                  ],
                ],
              ),
            ),
            if (!all.hasValue && !all.hasError)
              for (var i = 0; i < 3; i++) const SkeletonCard(),
            if (all.hasError) LoadError(all.error, onRetry: () => ref.invalidate(doctorsProvider)),
            if (_f.isEmpty && pick != null) _topPick(pick),
            Padding(
              padding: const EdgeInsets.fromLTRB(2, 8, 2, 0),
              child: Row(crossAxisAlignment: CrossAxisAlignment.baseline, textBaseline: TextBaseline.alphabetic, children: [
                T(_f.isEmpty ? 'More doctors' : 'Doctors', size: 17, w: 800),
                const Spacer(),
                T('${list.length + (_f.isEmpty && pick != null ? 1 : 0)} available', size: 13, color: kSub),
              ]),
            ),
            for (final d in list) _row(d),
            if (all.hasValue && list.isEmpty)
              const SwaraEmpty('No doctors match', body: 'Try another speciality, language or time.'),
          ]),
          t: 18,
          b: 20,
        ),
      ],
    );
  }

  Widget _topPick(Doctor d) => Tap(
        scale: 0.98,
        onTap: () => _open(d),
        child: Container(
          padding: const EdgeInsets.all(18),
          clipBehavior: Clip.antiAlias,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(24),
            gradient: const LinearGradient(begin: Alignment(-0.5, -1), end: Alignment(0.5, 1), colors: [Colors.white, kBlueTint]),
            border: Border.all(color: const Color(0xFFE4EAF3)),
            boxShadow: [sh(0, 14, 30, kInk09)],
          ),
          child: Stack(clipBehavior: Clip.none, children: [
            Positioned(
                right: -58,
                top: -58,
                child: Container(
                    width: 160, height: 160, decoration: BoxDecoration(shape: BoxShape.circle, border: Border.all(color: kAzure10)))),
            Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              const Row(children: [
                Sv('k549bff', size: 12, color: kAzure),
                SizedBox(width: 6),
                Label('TOP PICK FOR YOU', size: 11, ls: 0.14, color: kAzure)
              ]),
              const SizedBox(height: 12),
              Row(children: [
                docAvatar(d.initials, size: 72, radius: 22, font: 21, dot: 16, gradient: d.avatar, online: d.online),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Row(children: [
                      Flexible(child: T(d.name, size: 18, w: 800, ls: -0.01, ellipsis: true)),
                      const SizedBox(width: 5),
                      const Sv('k9a015e', size: 16, color: kAzure)
                    ]),
                    T(d.line, size: 13, color: kSub, ellipsis: true),
                    const SizedBox(height: 6),
                    Row(children: [
                      const Sv('k5f2444', size: 13, color: kStar),
                      const SizedBox(width: 6),
                      T(d.ratingText, size: 13, w: 700),
                      T(' (${d.ratingCountText})', size: 13, color: kMuted),
                      const T(' · ', size: 13, color: kDash),
                      if (d.online) ...[const _LiveDot(), const SizedBox(width: 5)],
                      Flexible(child: T(d.availability, size: 13, w: 700, color: d.online ? kGreen : kSub, maxLines: 1, ellipsis: true)),
                    ]),
                  ]),
                ),
              ]),
              const SizedBox(height: 16),
              Row(children: [
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Row(children: [
                      T(rupees(d.fee), size: 20, w: 700, ls: -0.02),
                      if (d.mrp != null) ...[
                        const SizedBox(width: 6),
                        T(rupees(d.mrp), size: 13, color: kFaint, decoration: TextDecoration.lineThrough),
                      ],
                    ]),
                    T('${d.consultsText} consults · Rx included', size: 12, color: kSub),
                  ]),
                ),
                LiquidGlass(
                  height: 46,
                  radius: 999,
                  tint: kGlassSapphire,
                  padding: const EdgeInsets.symmetric(horizontal: 18),
                  child: const Row(children: [
                    Sv('k358ada', size: 17, color: Colors.white),
                    SizedBox(width: 8),
                    T('Consult now', size: 15, w: 800, color: Colors.white)
                  ]),
                ),
              ]),
            ]),
          ]),
        ),
      );

  Widget _row(Doctor d) {
    final live = d.online;
    return Tap(
      scale: 0.98,
      onTap: () => _open(d),
      child: Card2(
        padding: const EdgeInsets.all(14),
        child: Row(children: [
          docAvatar(d.initials, size: 54, radius: 22, font: 21, dot: 16, online: live, gradient: d.avatar),
          const SizedBox(width: 14),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                Flexible(child: T(d.name, size: 15, w: 800, maxLines: 1, ellipsis: true)),
                const SizedBox(width: 4),
                const Sv('k9a015e', size: 16, color: kAzure)
              ]),
              T(d.line, size: 12, color: kSub, maxLines: 1, ellipsis: true),
              const SizedBox(height: 5),
              Row(children: [
                const Sv('k5f2444', size: 12, color: kStar),
                const SizedBox(width: 3),
                T(d.ratingText, size: 12, w: 700, color: kInk2),
                const T(' · ', size: 12, color: kDash),
                if (live) ...[
                  const _LiveDot(),
                  const SizedBox(width: 5)
                ] else ...[
                  const Sv('kc3a889', size: 13, color: kSub),
                  const SizedBox(width: 5)
                ],
                Flexible(child: T(d.availability, size: 12, w: live ? 700 : 600, color: live ? kGreen : kSub, maxLines: 1, ellipsis: true)),
              ]),
            ]),
          ),
          Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
            T(rupees(d.fee), size: 15, w: 700),
            const SizedBox(height: 8),
            Container(
              height: 32,
              padding: const EdgeInsets.symmetric(horizontal: 14),
              decoration: BoxDecoration(borderRadius: BorderRadius.circular(11), border: Border.all(color: kSapphire, width: 1.5)),
              child: Center(child: T(live ? 'Consult' : 'Book', size: 13, w: 800, color: kSapphire)),
            ),
          ]),
        ]),
      ),
    );
  }
}

class DocProfileScreen extends ConsumerStatefulWidget {
  const DocProfileScreen({super.key});

  @override
  ConsumerState<DocProfileScreen> createState() => _DocProfileScreenState();
}

class _DocProfileScreenState extends ConsumerState<DocProfileScreen> {
  bool _video = true;
  int? _forId;
  int _slot = 0;
  bool _saved = false;
  bool _booking = false;
  final _note = TextEditingController();

  /// Shown while the doctor loads: the list's copy if there is one.
  static final _placeholder = Doctor(
      id: 0,
      name: ' ',
      gender: '',
      specialty: '',
      qualification: '',
      years: 0,
      rating: 0,
      ratingCount: 0,
      fee: 0,
      online: false,
      nextSlot: _epoch,
      languages: [],
      about: '',
      registration: '');
  static final _epoch = DateTime.utc(2026);

  Future<void> _book(Doctor d, List<Member> people, List<Slot> slots) async {
    final who = _forId ?? people.firstOrNull?.id;
    if (who == null || d.id == 0) return;
    setState(() => _booking = true);
    HapticFeedback.heavyImpact();
    try {
      await bookConsult(ref,
          doctor: d,
          memberId: who,
          video: _video,
          slot: slots.isEmpty ? null : slots[_slot.clamp(0, slots.length - 1)],
          symptoms: _note.text);
      if (mounted) go(context, 'DocBooked');
    } catch (e) {
      if (mounted) toast(context, friendlyError(e));
    } finally {
      if (mounted) setState(() => _booking = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final sample = ref.watch(sampleModeProvider);
    final fromList = ref.watch(doctorsProvider).valueOrNull?.where((x) => x.id == selectedDoctorId).firstOrNull;
    final d = ref.watch(doctorProvider(selectedDoctorId)).valueOrNull ?? fromList ?? _placeholder;
    final slots = ref.watch(slotsProvider(selectedDoctorId)).valueOrNull ?? const <Slot>[];
    final family = ref.watch(familyProvider).valueOrNull ?? const <Member>[];
    final people = [...family.where((m) => m.isSelf), ...family.where((m) => !m.isSelf)].take(3).toList();
    _forId ??= (sample ? family.where((m) => m.relation == 'father').firstOrNull?.id : null) ?? people.firstOrNull?.id;
    final forName = people.where((m) => m.id == _forId).firstOrNull?.short ?? '';
    final whenLabels = [for (var i = 0; i < slots.length; i++) slots[i].label(i == 0, d.online)];
    final when = whenLabels.isEmpty ? 'Next available' : whenLabels[_slot.clamp(0, whenLabels.length - 1)];
    final price = _video ? d.fee : d.audioFee;
    final card = [sh(0, 10, 26, kInk07)];
    Widget lab(String t) => Padding(padding: const EdgeInsets.only(top: 18, bottom: 8), child: T(t, size: 13, w: 700, color: kSub));
    Widget type(bool video) {
      final on = _video == video;
      return Expanded(
        child: Tap(
          scale: 0.96,
          onTap: () => setState(() => _video = video),
          child: LiquidGlass(height: 58, radius: 16, tint: on ? const Color(0xD9E3ECF8) : null, padding: const EdgeInsets.symmetric(horizontal: 12), child: Row(children: [
              Sv(video ? 'k358ada' : 'k9cd021', size: 18, color: on ? kSapphire : kInk2),
              const SizedBox(width: 10),
              Flexible(
                child: Column(mainAxisAlignment: MainAxisAlignment.center, crossAxisAlignment: CrossAxisAlignment.start, children: [
                  T(video ? 'Video call' : 'Audio call', size: 14, w: 800, color: on ? kSapphire : kInk2, ellipsis: true),
                  T('${rupees(video ? d.fee : d.audioFee)} · 15 min',
                      size: 12, w: 600, color: (on ? kSapphire : kInk2).withValues(alpha: 0.75), ellipsis: true),
                ]),
              ),
            ])),
        ),
      );
    }

    Widget person(Member m) {
      final on = _forId == m.id;
      return Expanded(
        child: Tap(
          scale: 0.95,
          onTap: () => setState(() => _forId = m.id),
          child: LiquidGlass(height: 46, radius: 14, tint: on ? const Color(0xD9E3ECF8) : null, child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
              personAvatar(m.name, size: 30, fontSize: 11),
              const SizedBox(width: 8),
              Flexible(child: T(m.short, size: 14, w: 700, color: on ? kInk : kInk2, ellipsis: true)),
            ])),
        ),
      );
    }

    Widget bar(String n, double v, String p, bool top) => Padding(
          padding: const EdgeInsets.only(bottom: 5),
          child: Row(children: [
            SizedBox(width: 8, child: T(n, size: 11, color: kSub)),
            const SizedBox(width: 8),
            Expanded(
              child: ClipRRect(
                borderRadius: BorderRadius.circular(3),
                child: Container(
                  height: 6,
                  color: kLine,
                  alignment: Alignment.centerLeft,
                  child: FractionallySizedBox(widthFactor: v, child: Container(color: top ? kSapphire : kFaint)),
                ),
              ),
            ),
            const SizedBox(width: 8),
            SizedBox(width: 28, child: T(p, size: 11, color: kSub, align: TextAlign.right)),
          ]),
        );
    Widget stars(double s) => Row(mainAxisSize: MainAxisSize.min, children: [
          for (var k = 0; k < 5; k++) Padding(padding: const EdgeInsets.only(right: 2), child: Sv('k5f2444', size: s, color: kStar))
        ]);
    Widget review(String n, String when, String t) => Container(
          width: 250,
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(18), border: Border.all(color: kBorderSoft)),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [T(n, size: 14, w: 700), const Spacer(), T(when, size: 12, color: kMuted)]),
            const SizedBox(height: 4),
            stars(12),
            const SizedBox(height: 8),
            T(t, size: 13, lh: 1.5, color: kInk2),
          ]),
        );
    Widget incl(String i, String t) => Padding(
          padding: const EdgeInsets.only(top: 10),
          child: Row(children: [
            IconTile(i, size: 30, iconSize: 16, tone: Tone.white, radius: 10),
            const SizedBox(width: 10),
            Expanded(child: T(t, size: 14, color: kInk2)),
          ]),
        );

    return GestureDetector(
      onTap: () => FocusScope.of(context).unfocus(),
      child: NScreen(
        underStatusBar: true,
        darkTop: true,
        bottom: SheetBar(
          child: Row(children: [
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                T('${_video ? 'Video' : 'Audio'} · ${when.split(' · ').first} · for $forName',
                    size: 12, w: 700, color: kSub, maxLines: 1, ellipsis: true),
                T(rupees(price), size: 20, w: 800, ls: -0.02),
              ]),
            ),
            const SizedBox(width: 14),
            SizedBox(
              width: 190,
              child: PrimaryButton(d.online && _slot == 0 ? 'Pay and start' : 'Pay and book',
                  trailingArrow: true, loading: _booking, onTap: () => _book(d, people, slots)),
            ),
          ]),
        ),
        slivers: [
          SliverToBoxAdapter(
            child: DarkHero(
              child: Stack(clipBehavior: Clip.none, children: [
                Positioned(
                  left: 0,
                  right: 0,
                  top: 12,
                  child: Center(
                      child: Container(
                          width: 260, height: 260, decoration: BoxDecoration(shape: BoxShape.circle, border: Border.all(color: kTeal14)))),
                ),
                Positioned(
                  left: 0,
                  right: 0,
                  top: 52,
                  child: Center(
                      child: Container(
                          width: 180,
                          height: 180,
                          decoration: const BoxDecoration(shape: BoxShape.circle, gradient: RadialGradient(colors: [kHalo25, kHalo00])))),
                ),
                Column(children: [
                  Row(children: [
                    GlassSquare('k09c17d', onTap: () => back(context)),
                    const Spacer(),
                    Tap(
                      scale: 0.9,
                      label: _saved ? 'Remove from your doctors' : 'Save to your doctors',
                      onTap: () {
                        HapticFeedback.mediumImpact();
                        setState(() => _saved = !_saved);
                        toast(context, _saved ? 'Saved to your doctors' : 'Removed from your doctors');
                      },
                      child: Container(
                        width: 44,
                        height: 44,
                        decoration:
                            BoxDecoration(color: kWhite10, borderRadius: BorderRadius.circular(14), border: Border.all(color: kWhite16)),
                        child: Center(
                            child: AnimatedScale(
                                scale: _saved ? 1.15 : 1,
                                duration: const Duration(milliseconds: 200),
                                curve: Curves.easeOutBack,
                                child: Sv('ke5ee97', size: 19, color: _saved ? const Color(0xFFFF8A8A) : kWhite35))),
                      ),
                    ),
                  ]),
                  Transform.translate(
                    offset: const Offset(0, -6),
                    child: Column(children: [
                      SizedBox(
                        width: 96,
                        height: 96,
                        child: Stack(clipBehavior: Clip.none, children: [
                          Container(
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(32),
                              gradient: const LinearGradient(
                                  begin: Alignment(-0.5, -1), end: Alignment(0.5, 1), colors: [kPaper, Color(0xFFB9CBE6)]),
                              boxShadow: [sh(0, 16, 34, kShade40)],
                            ),
                            child: Center(child: T(d.initials, size: 32, w: 800, color: kSapphire)),
                          ),
                          if (d.online)
                            Positioned(
                              right: -4,
                              bottom: -4,
                              child: Container(
                                  width: 22,
                                  height: 22,
                                  decoration:
                                      BoxDecoration(shape: BoxShape.circle, color: kLive, border: Border.all(color: kNavyMid, width: 4))),
                            ),
                        ]),
                      ),
                      const SizedBox(height: 14),
                      Row(mainAxisSize: MainAxisSize.min, children: [
                        Flexible(child: T(d.name, size: 23, w: 800, ls: -0.02, color: Colors.white, ellipsis: true)),
                        const SizedBox(width: 6),
                        const Sv('k696eb0', size: 18, color: kMint),
                      ]),
                      const SizedBox(height: 3),
                      T([d.qualification, if (d.registration.isNotEmpty) 'Reg. ${d.registration}'].join(' · '),
                          size: 13, color: kOnDark, align: TextAlign.center),
                      const SizedBox(height: 10),
                      Container(
                        height: 28,
                        padding: const EdgeInsets.symmetric(horizontal: 12),
                        decoration:
                            BoxDecoration(color: kMint14, borderRadius: BorderRadius.circular(999), border: Border.all(color: kMint30)),
                        child: Row(mainAxisSize: MainAxisSize.min, children: [
                          if (d.online) ...[const _LiveDot(), const SizedBox(width: 6)],
                          T(d.online ? 'Online now · joins in ~4 min' : d.availability, size: 12, w: 800, color: kMintText)
                        ]),
                      ),
                    ]),
                  ),
                  const SizedBox(height: 12),
                  GlassStrip(radius: 18, [
                    GlassStat('${d.years} yrs', 'Experience', size: 16),
                    GlassStat(d.ratingText, '${d.ratingCountText} reviews', size: 16, star: true),
                    GlassStat(d.consultsText, 'Consults', size: 16),
                    GlassStat('${(d.rating * 20).round()}%', 'Recommend', size: 16),
                  ]),
                ]),
              ]),
            ),
          ),
          box(
            Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              const Padding(padding: EdgeInsets.fromLTRB(2, 0, 2, 12), child: T('About', size: 17, w: 800, ls: -0.01)),
              T(d.about.isEmpty ? '${d.specialty} doctor with ${d.years} years of experience.' : d.about, size: 14, lh: 1.6, color: kInk2),
              const SizedBox(height: 12),
              Wrap(spacing: 6, runSpacing: 6, children: [
                for (final t in const ['Fever', 'Infections', 'Blood pressure', 'Diabetes', 'Thyroid', 'Cold and cough'])
                  Container(
                    height: 30,
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                    decoration:
                        BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(999), border: Border.all(color: kBorder)),
                    child: Row(mainAxisSize: MainAxisSize.min, children: [T(t, size: 13, w: 600, color: kInk2)]),
                  ),
              ]),
              const SizedBox(height: 12),
              Row(children: [Sv('k00a642', size: 15, color: kSub), SizedBox(width: 8), T(d.languages.join(', '), size: 13, color: kSub)]),
              const SizedBox(height: 26),
              Card2(
                radius: 24,
                padding: const EdgeInsets.all(18),
                shadow: card,
                child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  const T('Book a consult', size: 18, w: 800, ls: -0.01),
                  const SizedBox(height: 16),
                  const T('Consult type', size: 13, w: 700, color: kSub),
                  const SizedBox(height: 8),
                  Row(children: [type(true), const SizedBox(width: 8), type(false)]),
                  lab('For'),
                  Row(children: [
                    if (people.isNotEmpty) person(people[0]),
                    const SizedBox(width: 8),
                    if (people.length > 1) person(people[1]),
                    const SizedBox(width: 8),
                    if (people.length > 2) person(people[2])
                  ]),
                  lab('When'),
                  Tap(
                    scale: 0.98,
                    onTap: () async {
                      if (whenLabels.isEmpty) return;
                      final v = await pickOne(context, 'Consult time', whenLabels, current: when);
                      if (v != null) setState(() => _slot = whenLabels.indexOf(v));
                    },
                    child: Container(
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(borderRadius: BorderRadius.circular(16), border: Border.all(color: kBorder, width: 1.5)),
                      child: Row(children: [
                        IconTile('k7ce74b', radius: 13),
                        const SizedBox(width: 12),
                        Expanded(
                            child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [const T('Consult time', size: 12, w: 700, color: kSub), T(when, size: 15, w: 800)])),
                        const T('Change', size: 14, w: 800, color: kSapphire),
                      ]),
                    ),
                  ),
                  lab('What’s bothering $forName? Optional'),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                    decoration:
                        BoxDecoration(color: kBgSoft, borderRadius: BorderRadius.circular(14), border: Border.all(color: kChipLine)),
                    child: Material(
                      type: MaterialType.transparency,
                      child: TextField(
                        scrollPadding: kFieldScrollPadding,
                        controller: _note,
                        minLines: 3,
                        maxLines: 5,
                        cursorColor: kSapphire,
                        style: ts(size: 14),
                        decoration: InputDecoration.collapsed(
                            hintText: tr('For example: BP high this week, mild headache in the mornings'),
                            hintStyle: ts(size: 14, color: kMuted)),
                      ),
                    ),
                  ),
                ]),
              ),
              // Live: the doctor's own rating only; the breakdown and the
              // reviews below are sample content until the server sends them.
              if (sample || d.ratingCount > 0) ...[
              const SizedBox(height: 26),
              Padding(
                padding: EdgeInsets.fromLTRB(2, 0, 2, 12),
                child: Row(crossAxisAlignment: CrossAxisAlignment.baseline, textBaseline: TextBaseline.alphabetic, children: [
                  T(sample ? 'Reviews' : 'Rating', size: 17, w: 800, ls: -0.01),
                  Spacer(),
                  T('${d.ratingCountText} ratings', size: 13, color: kSub),
                ]),
              ),
              Container(
                padding: const EdgeInsets.all(16),
                decoration:
                    BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(20), border: Border.all(color: kBorderSoft)),
                child: Row(children: [
                  Column(children: [T(d.ratingText, size: 40, w: 800, ls: -0.04, lh: 1), const SizedBox(height: 6), stars(12)]),
                  const SizedBox(width: 18),
                  if (sample)
                    Expanded(
                      child: Column(children: [
                        bar('5', 0.86, '86%', true),
                        bar('4', 0.10, '10%', false),
                        bar('3', 0.03, '3%', false),
                        bar('2', 0.01, '1%', false),
                        bar('1', 0, '0%', false),
                      ]),
                    )
                  else
                    Expanded(child: T('${tr('From')} ${d.ratingCountText} ${tr('ratings')}', size: 14, color: kBody)),
                ]),
              ),
              ],
            ]),
            t: 22,
          ),
          if (sample)
          SliverToBoxAdapter(
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              physics: const BouncingScrollPhysics(),
              padding: const EdgeInsets.fromLTRB(20, 12, 20, 4),
              child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                review(
                    'Neha S.', '2 days ago', 'Explained Papa’s BP readings so calmly and changed one tablet. Felt like a family doctor.'),
                const SizedBox(width: 10),
                review('Imran K.', '1 week ago', 'On time, never rushed, and the prescription reached my phone before the call ended.'),
                const SizedBox(width: 10),
                review('Lakshmi R.', '2 weeks ago', 'Clear advice for my mother’s sugar levels. Follow-up chat was very helpful.'),
              ]),
            ),
          ),
          box(
            VStack(gap: 26, [
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(color: kTealLine),
                  gradient: const LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [kTealTint, kPaper]),
                ),
                child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  const T('Every consult includes', size: 15, w: 800),
                  const SizedBox(height: 2),
                  incl('k0c8266', 'Digital prescription, valid at any pharmacy'),
                  if (sample) incl('k57d4c8', 'Free follow-up chat for 7 days'),
                  incl('k329e15', 'Private and secure, shared only with your consent'),
                ]),
              ),
              if (sample || d.registration.isNotEmpty || d.qualification.isNotEmpty)
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                decoration:
                    BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(18), border: Border.all(color: kBorderSoft)),
                child: Row(children: [
                  const Sv('k186448', size: 20, color: kSapphire),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Rt([
                      const R('Registration verified ', w: 700, color: kInk),
                      R(sample
                          ? 'with Karnataka Medical Council · MBBS, Bangalore Medical College'
                          : [if (d.registration.isNotEmpty) '${tr('No.')} ${d.registration}', if (d.qualification.isNotEmpty) d.qualification]
                              .join(' · '))
                    ], size: 13, lh: 1.45, color: kBody),
                  ),
                ]),
              ),
            ]),
            t: 22,
            b: 20,
          ),
        ],
      ),
    );
  }
}

class DocBookedScreen extends ConsumerWidget {
  const DocBookedScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final sample = ref.watch(sampleModeProvider);
    final family = ref.watch(familyProvider).valueOrNull ?? const <Member>[];
    // Opened without a booking (a preview): show the selected doctor for Papa.
    final picked = ref.watch(doctorsProvider).valueOrNull?.where((x) => x.id == selectedDoctorId).firstOrNull;
    final c = lastConsult ??
        <String, dynamic>{
          'fee': picked?.fee,
          'mode': 'video',
          'patient': {'name': family.where((m) => m.relation == 'father').firstOrNull?.name ?? ''},
        };
    final doc = c['doctor'] is Map ? Doctor.fromJson(Map<String, dynamic>.from(c['doctor'] as Map)) : picked;
    final patient = c['patient'] is Map ? '${(c['patient'] as Map)['name']}' : '';
    final who = family.where((m) => m.name == patient).firstOrNull?.short ?? patient.split(' ').first;
    final whose = who == 'You' ? 'Your' : (who.isEmpty ? 'Their' : '$who’s');
    final at = DateTime.tryParse('${c['startAt']}')?.toLocal();
    final soon = at == null || at.difference(DateTime.now()).inMinutes <= 15;
    final whenText = soon ? 'Now' : Slot('', at).label(false, false);
    final video = c['mode'] != 'audio';
    Widget tip(String i, String t) => Padding(
          padding: const EdgeInsets.only(top: 8),
          child:
              Row(children: [Sv(i, size: 16, color: kSapphire), const SizedBox(width: 10), Expanded(child: T(t, size: 14, color: kInk2))]),
        );
    return SuccessScene(
      title: 'Consult booked',
      subtitle: T(sample ? '${rupees(c['fee'] ?? doc?.fee ?? 0)} paid · a receipt is in your email' : '${rupees(c['fee'] ?? doc?.fee ?? 0)} ${tr('paid')}',
          size: 14, color: kBody),
      onClose: () => Navigator.of(context, rootNavigator: true).popUntil((r) => r.isFirst),
      sheet: VStack(gap: 14, [
        Card2(
          child: Row(children: [
            docAvatar(doc?.initials ?? '', gradient: doc?.avatar ?? _avatarGrad, online: doc?.online ?? false),
            const SizedBox(width: 14),
            Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              T(doc?.name ?? 'Your doctor', size: 15, w: 800, ellipsis: true),
              T('${video ? 'Video' : 'Audio'} consult for ${who == 'You' ? 'you' : who}', size: 13, color: kSub),
            ])),
            Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [const T('WHEN', size: 12, w: 700, color: kSub), T(whenText, size: 15, w: 800)]),
          ]),
        ),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
          decoration: BoxDecoration(color: kBlueTint, borderRadius: BorderRadius.circular(18)),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            const Label('BEFORE YOUR CALL'),
            tip('k5c7171', '$whose records are shared with the doctor'),
            tip('k56eb1e', 'Keep recent BP and sugar readings handy'),
            tip('k6717bf', 'Find a quiet spot with good internet'),
          ]),
        ),
        if (soon)
          PrimaryButton('Join call', icon: const Sv('ka53659', size: 19, color: Colors.white), onTap: () => replace(context, 'DocCall'))
        else
          PrimaryButton('Done', onTap: () => Navigator.of(context, rootNavigator: true).popUntil((r) => r.isFirst)),
        if (sample)
          SizedBox(height: 48, child: Center(child: LinkButton('Add to calendar', onTap: () => toast(context, 'Added to your calendar')))),
      ]),
    );
  }
}

class DocCallScreen extends StatefulWidget {
  const DocCallScreen({super.key});

  @override
  State<DocCallScreen> createState() => _DocCallScreenState();
}

class _DocCallScreenState extends State<DocCallScreen> with SingleTickerProviderStateMixin {
  int _secs = 412;
  Timer? _t;
  bool _mic = true;
  bool _cam = true;
  Offset _pip = const Offset(0, 0);
  late final AnimationController _ring = AnimationController(vsync: this, duration: const Duration(milliseconds: 2400));

  @override
  void initState() {
    super.initState();
    if (!motionOff) {
      _ring.repeat();
      _t = Timer.periodic(const Duration(seconds: 1), (_) => mounted ? setState(() => _secs++) : null);
    }
  }

  @override
  void dispose() {
    _t?.cancel();
    _ring.dispose();
    super.dispose();
  }

  Future<void> _end() async {
    final ok = await confirm(context, 'End consult?', 'Dr. Verma will send the prescription to you right away.',
        ok: 'End call', destructive: true);
    if (!ok || !mounted) return;
    HapticFeedback.heavyImpact();
    replace(context, 'DocSummary');
  }

  @override
  Widget build(BuildContext context) {
    // The call screen is sample content: the app has no video SDK yet.
    if (!ProviderScope.containerOf(context, listen: false).read(sampleModeProvider)) return const _LiveCallUnavailable();
    final c = lastConsult ?? const <String, dynamic>{};
    final doc = c['doctor'] is Map ? Doctor.fromJson(Map<String, dynamic>.from(c['doctor'] as Map)) : null;
    final patient = c['patient'] is Map ? '${(c['patient'] as Map)['name']}'.split(' ').first : 'Papa';
    final top = MediaQuery.paddingOf(context).top;
    final bottom = MediaQuery.paddingOf(context).bottom;
    final w = MediaQuery.sizeOf(context).width;
    Widget btn(String icon, bool on, VoidCallback onTap, {String? label}) => Semantics(
          label: trn(label),
          button: true,
          child: Tap(
            scale: 0.9,
            onTap: onTap,
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 180),
              width: 56,
              height: 56,
              decoration: BoxDecoration(shape: BoxShape.circle, color: on ? kWhite12 : Colors.white),
              child: Center(child: Sv(icon, size: 22, color: on ? Colors.white : kInk)),
            ),
          ),
        );
    return scene(dark: true, bg: kNavyInk, canPop: false, children: [
      const Positioned.fill(
        child: DecoratedBox(
          decoration: BoxDecoration(
            gradient: LinearGradient(
                begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [kNavyDeep, kNavy, kNavyInk], stops: [0, 0.55, 1]),
          ),
        ),
      ),
      const Positioned.fill(
        child: DecoratedBox(
          decoration:
              BoxDecoration(gradient: RadialGradient(center: Alignment(0, -0.24), radius: 0.75, colors: [kGlow, kGlow00], stops: [0, 0.7])),
        ),
      ),
      Positioned(
        top: top + 170 - 47,
        left: 0,
        right: 0,
        child: Center(
          child: SizedBox(
            width: 220,
            height: 220,
            child: Stack(alignment: Alignment.center, children: [
              for (final d in const [0.0, 0.5])
                AnimatedBuilder(
                  animation: _ring,
                  builder: (_, __) {
                    final v = motionOff ? d : (_ring.value + d) % 1;
                    return Transform.scale(
                      scale: 0.75 + 0.35 * v,
                      child: Opacity(
                        opacity: (1 - v).clamp(0, 1),
                        child: Container(decoration: BoxDecoration(shape: BoxShape.circle, border: Border.all(color: kTeal40))),
                      ),
                    );
                  },
                ),
              Container(
                width: 140,
                height: 140,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: const LinearGradient(begin: Alignment(-0.5, -1), end: Alignment(0.5, 1), colors: [kPaper, kTeal]),
                  boxShadow: [sh(0, 20, 50, kBlack35)],
                ),
                child: Center(child: T(doc?.initials ?? 'RV', size: 46, w: 800, color: kSapphire)),
              ),
            ]),
          ),
        ),
      ),
      Positioned(
        top: top + 410 - 47,
        left: 0,
        right: 0,
        child: Column(children: [
          T(doc?.name ?? 'Dr. Rohan Verma', size: 22, w: 800, color: Colors.white, ellipsis: true),
          SizedBox(height: 4),
          T('${doc?.specialty ?? 'General physician'} · consult for ${patient == 'Ananya' ? 'you' : patient}', size: 14, color: kOnDark),
        ]),
      ),
      Positioned(
        top: top + 18 - 47 + 47,
        left: 20,
        right: 20,
        child: Row(children: [
          Container(
            height: 32,
            padding: const EdgeInsets.symmetric(horizontal: 12),
            decoration: BoxDecoration(color: kWhite10, borderRadius: BorderRadius.circular(999)),
            child: const Row(children: [
              Sv('kbde340', size: 14, color: Colors.white),
              SizedBox(width: 6),
              T('Private and encrypted', size: 13, w: 700, color: Colors.white)
            ]),
          ),
          const Spacer(),
          Container(
            height: 32,
            padding: const EdgeInsets.symmetric(horizontal: 12),
            decoration: BoxDecoration(color: const Color(0xD9A23B3B), borderRadius: BorderRadius.circular(999)),
            child: Row(children: [
              const _LiveDot(),
              const SizedBox(width: 6),
              T('${_secs ~/ 60}:${(_secs % 60).toString().padLeft(2, '0')}', size: 13, w: 800, color: Colors.white),
            ]),
          ),
        ]),
      ),
      // draggable self view
      Positioned(
        top: top + 76 - 47 + 47 + _pip.dy,
        left: w - 20 - 96 + _pip.dx,
        child: GestureDetector(
          onPanUpdate: (d) => setState(() => _pip += d.delta),
          onPanEnd: (_) {
            HapticFeedback.selectionClick();
            final x = (w - 20 - 96 + _pip.dx) < w / 2 - 48 ? -(w - 40 - 96) : 0.0;
            setState(() => _pip = Offset(x, _pip.dy.clamp(0, 420)));
          },
          child: Container(
            width: 96,
            height: 132,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: kWhite40, width: 2),
              gradient:
                  const LinearGradient(begin: Alignment(-0.3, -1), end: Alignment(0.3, 1), colors: [Color(0xFF3A4C66), Color(0xFF1C2B40)]),
              boxShadow: [sh(0, 10, 24, kBlack35)],
            ),
            child: Center(
              child: _cam
                  ? Container(
                      width: 52,
                      height: 52,
                      decoration: const BoxDecoration(shape: BoxShape.circle, color: kSky),
                      child: const Center(child: T('RS', size: 17, w: 800, color: kSapphire)))
                  : const Sv('k358ada', size: 22, color: kWhite50),
            ),
          ),
        ),
      ),
      Positioned(
        left: 20,
        right: 20,
        bottom: bottom > 0 ? bottom + 2 : 36,
        child: ClipRRect(
          borderRadius: BorderRadius.circular(28),
          child: BackdropFilter(
            filter: ImageFilter.blur(sigmaX: 20, sigmaY: 20),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
              decoration: BoxDecoration(color: kWhite08, borderRadius: BorderRadius.circular(28), border: Border.all(color: kWhite12)),
              child: Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
                btn('k2470a7', _mic, () => setState(() => _mic = !_mic), label: 'Microphone'),
                btn('k358ada', _cam, () => setState(() => _cam = !_cam), label: 'Camera'),
                btn('k1d90f3', true, () => toast(context, 'Chat opens after the call'), label: 'Chat'),
                Semantics(
                  label: tr('End call'),
                  button: true,
                  child: Tap(
                    scale: 0.9,
                    onTap: _end,
                    child: Container(
                      width: 64,
                      height: 64,
                      decoration: BoxDecoration(
                          shape: BoxShape.circle, color: const Color(0xFFC0392B), boxShadow: [sh(0, 10, 24, const Color(0x73C0392B))]),
                      child: const Center(child: Sv('k09098d', size: 26, color: Colors.white)),
                    ),
                  ),
                ),
              ]),
            ),
          ),
        ),
      ),
    ]);
  }
}

class DocSummaryScreen extends StatelessWidget {
  const DocSummaryScreen({super.key});

  @override
  Widget build(BuildContext context) {
    // Live: the doctor's real notes (`GET /consultations/{id}/summary`).
    if (!ProviderScope.containerOf(context, listen: false).read(sampleModeProvider)) return const _LiveConsultNotes();
    const shareText0 =
        'Consult with Dr. Rohan Verma for Papa (27 Nov 2026)\nDiagnosis: High blood pressure; Type 2 diabetes, stable\nRx: Telmisartan 40 mg 1-0-0, Metformin 500 mg 1-0-1, Atorvastatin 10 mg 0-0-1 (30 days)\nTests: HbA1c, Lipid profile';
    Widget vital(String l, String v, String u, Color dot) => Container(
          constraints: const BoxConstraints(minWidth: 86),
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          decoration: BoxDecoration(color: kWhite08, borderRadius: BorderRadius.circular(14), border: Border.all(color: kWhite12)),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              Container(width: 6, height: 6, decoration: BoxDecoration(shape: BoxShape.circle, color: dot)),
              const SizedBox(width: 5),
              T(l, size: 11, color: kOnDark)
            ]),
            const SizedBox(height: 2),
            Rt([R(v), R(' $u', size: 11, w: 600, color: kSlate)], size: 17, w: 800, color: Colors.white),
          ]),
        );
    Widget advice(String t) => Padding(
          padding: const EdgeInsets.only(top: 10),
          child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Container(
              margin: const EdgeInsets.only(top: 1),
              width: 20,
              height: 20,
              decoration: const BoxDecoration(shape: BoxShape.circle, color: kGreenTint),
              child: const Center(child: Sv('k053982', size: 11, color: kGreen)),
            ),
            const SizedBox(width: 10),
            Expanded(child: T(t, size: 14, lh: 1.45, color: kInk2)),
          ]),
        );
    Widget slot(bool on, String icon, String l) => Expanded(
          child: Column(children: [
            on
                ? Container(
                    height: 22,
                    decoration: BoxDecoration(color: kSapphire, borderRadius: BorderRadius.circular(7)),
                    child: Center(child: Sv(icon, size: 12, color: Colors.white)),
                  )
                : Dashed(
                    radius: 7,
                    stroke: 1,
                    dash: 3,
                    gap: 3,
                    color: kBorderStrong,
                    child: SizedBox(height: 22, child: Center(child: Sv(icon, size: 12, color: const Color(0xFFB5C1D1)))),
                  ),
            const SizedBox(height: 3),
            T(l, size: 10, w: 700, color: on ? kInk2 : kHint),
          ]),
        );
    Widget med(String n, String code, String when, {bool line = true}) => Container(
          padding: const EdgeInsets.symmetric(vertical: 12),
          decoration: BoxDecoration(border: line ? const Border(top: BorderSide(color: kChipLine)) : null),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Row(crossAxisAlignment: CrossAxisAlignment.baseline, textBaseline: TextBaseline.alphabetic, children: [
              Expanded(child: Rt([R(n, w: 700), const R('  Tablet', size: 12, color: kMuted)], size: 15)),
              const T('30 days', size: 12, w: 700, color: kSub),
            ]),
            const SizedBox(height: 8),
            Row(children: [
              SizedBox(
                width: 150,
                child: Row(children: [
                  slot(code[0] == '1', 'kdcbc9c', 'Morning'),
                  const SizedBox(width: 4),
                  slot(code[2] == '1', 'kdcbc9c', 'Afternoon'),
                  const SizedBox(width: 4),
                  slot(code[4] == '1', 'kac330d', 'Night'),
                ]),
              ),
              const Spacer(),
              T(when, size: 12, color: kBody, align: TextAlign.right),
            ]),
          ]),
        );
    return NScreen(
      underStatusBar: true,
      darkTop: true,
      bottom: SheetBar(
        child: Row(children: [
          const Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [T('3 medicines', size: 12, w: 700, color: kSub), T('₹486', size: 20, w: 800, ls: -0.02)]),
          const SizedBox(width: 14),
          Expanded(
              child: PrimaryButton('Order medicines',
                  icon: const Sv('k1fe728', size: 19, color: Colors.white), onTap: () => go(context, 'RxCart'))),
        ]),
      ),
      slivers: [
        SliverToBoxAdapter(
          child: DarkHero(
            radius: 28,
            padding: const EdgeInsets.fromLTRB(20, 18, 20, 20),
            rings: const [(-70, -60, 230, 41)],
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Row(children: [
                GlassSquare('k09c17d', onTap: () => Navigator.of(context, rootNavigator: true).popUntil((r) => r.isFirst)),
                const SizedBox(width: 12),
                const Expanded(child: T('Consult summary', size: 17, w: 800, color: Colors.white)),
                Builder(builder: (c) => GlassSquare('k74686c', size: 18, onTap: () => shareText(c, shareText0))),
              ]),
              const SizedBox(height: 18),
              Row(children: [
                Container(
                  width: 56,
                  height: 56,
                  decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(19),
                      gradient:
                          const LinearGradient(begin: Alignment(-0.5, -1), end: Alignment(0.5, 1), colors: [kPaper, Color(0xFFB9CBE6)])),
                  child: const Center(child: T('RV', size: 19, w: 800, color: kSapphire)),
                ),
                const SizedBox(width: 14),
                const Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  T('Dr. Rohan Verma', size: 17, w: 800, color: Colors.white),
                  T('Video call · 11 min · Today, 6:41 PM', size: 13, color: kOnDark)
                ])),
              ]),
              const SizedBox(height: 14),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                decoration: BoxDecoration(color: kWhite08, borderRadius: BorderRadius.circular(14), border: Border.all(color: kWhite12)),
                child: Row(children: [
                  personAvatar('Rajesh Sharma', size: 26, fontSize: 8),
                  const SizedBox(width: 8),
                  const Expanded(child: Rt([R('Papa', w: 700, color: Colors.white), R(' · Rajesh Sharma, 62')], size: 13, color: kOnDark)),
                  const Pill('Rx issued', bg: kMint16, fg: kMintText, w: 800, h: 26, icon: Sv('k4bdee8', size: 12, color: kMintText)),
                ]),
              ),
              const SizedBox(height: 14),
              const Label('VITALS SHARED IN THE CALL', size: 11, ls: 0.14, color: kTeal),
              const SizedBox(height: 8),
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                clipBehavior: Clip.none,
                physics: const BouncingScrollPhysics(),
                child: Row(children: [
                  vital('BP', '148/92', 'mmHg', const Color(0xFFE9A15C)),
                  const SizedBox(width: 8),
                  vital('Fasting sugar', '138', 'mg/dL', const Color(0xFFE9A15C)),
                  const SizedBox(width: 8),
                  vital('Pulse', '78', 'bpm', kMint),
                  const SizedBox(width: 8),
                  vital('Weight', '74', 'kg', kMint),
                ]),
              ),
            ]),
          ),
        ),
        box(
          VStack(gap: 18, [
            Card2(
              padding: const EdgeInsets.all(18),
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                const Label('DIAGNOSIS'),
                const SizedBox(height: 10),
                const Wrap(spacing: 6, runSpacing: 6, children: [
                  Pill('High blood pressure', bg: kAmberTint, fg: kAmber, size: 13, w: 800, h: 30, padX: 12),
                  Pill('Type 2 diabetes · stable', size: 13, w: 800, h: 30, padX: 12),
                ]),
                const SizedBox(height: 12),
                const T(
                    'BP is a little high this week. Sugar is close to target. No change in medicines for now; the doctor wants to see a week of morning BP readings.',
                    size: 14,
                    lh: 1.6,
                    color: kInk2),
                const SizedBox(height: 16),
                const Label('ADVICE'),
                advice('Less salt: no pickles or papad for now'),
                advice('Walk 30 minutes every evening'),
                advice('Check BP every morning for a week'),
                advice('Recheck HbA1c and lipids in 3 months'),
              ]),
            ),
            Container(
              clipBehavior: Clip.antiAlias,
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(20),
                border: Border.all(color: kBorderSoft),
                boxShadow: [sh(0, 16, 36, kInk10)],
              ),
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                Container(
                    height: 6,
                    decoration: const BoxDecoration(gradient: LinearGradient(colors: [kSapphire, kAzure, kTeal], stops: [0, 0.6, 1]))),
                const Padding(
                  padding: EdgeInsets.fromLTRB(18, 16, 18, 0),
                  child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Expanded(
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        T('Dr. Rohan Verma', size: 16, w: 800),
                        T('MBBS, MD (General Medicine)\nReg. KMC 61204 · SarvaMed Online Clinic', size: 12, lh: 1.45, color: kSub),
                      ]),
                    ),
                    Column(
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: [T('27 Nov 2026', size: 12, w: 700), T('Rx #20418', size: 12, color: kSub)]),
                  ]),
                ),
                Container(
                  margin: const EdgeInsets.fromLTRB(18, 14, 18, 0),
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                  decoration: BoxDecoration(color: kBgSoft, borderRadius: BorderRadius.circular(12)),
                  child: const Row(children: [
                    Rt([R('Patient  ', color: kMuted), R('Rajesh Sharma', w: 700)], size: 13),
                    Spacer(),
                    T('62 · Male', size: 13, color: kBody),
                  ]),
                ),
                const Padding(
                  padding: EdgeInsets.fromLTRB(18, 12, 18, 0),
                  child: Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
                    Text('℞',
                        style: TextStyle(fontFamily: 'Georgia', fontSize: 34, height: 1, fontWeight: FontWeight.w700, color: kSapphire)),
                    SizedBox(width: 8),
                    Padding(padding: EdgeInsets.only(bottom: 4), child: T('3 medicines', size: 12, w: 700, color: kMuted)),
                  ]),
                ),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 18),
                  child: Column(children: [
                    med('1. Telmisartan 40 mg', '1-0-0', 'After breakfast', line: false),
                    med('2. Metformin 500 mg', '1-0-1', 'After meals'),
                    med('3. Atorvastatin 10 mg', '0-0-1', 'At night'),
                  ]),
                ),
                Container(
                  margin: const EdgeInsets.fromLTRB(18, 4, 18, 0),
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(color: kBlueTint, borderRadius: BorderRadius.circular(14)),
                  child: Row(children: [
                    const Sv('k677ecd', size: 18, color: kSapphire),
                    const SizedBox(width: 10),
                    const Expanded(
                        child: Rt([R('Tests advised: '), R('HbA1c, Lipid profile', w: 700, color: kInk)], size: 13, color: kInk2)),
                    Tap(
                      scale: 0.94,
                      onTap: () => go(context, 'LabTest'),
                      child: Container(
                        height: 32,
                        padding: const EdgeInsets.symmetric(horizontal: 12),
                        decoration:
                            BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(10), boxShadow: [sh(0, 2, 6, kInk08)]),
                        child: const Center(child: T('Book at home', size: 13, w: 800, color: kSapphire)),
                      ),
                    ),
                  ]),
                ),
                Container(
                  margin: const EdgeInsets.only(top: 14),
                  padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
                  decoration: const BoxDecoration(border: Border(top: BorderSide(color: kChipLine))),
                  child: const Row(children: [
                    Sv('k519f6c', size: 64),
                    SizedBox(width: 14),
                    Expanded(
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Text('R. Verma', style: TextStyle(fontFamily: 'Caveat', fontSize: 26, height: 1, color: kSapphire)),
                        SizedBox(height: 4),
                        T('Digitally signed · valid till 27 May 2027\nScan to verify at any pharmacy', size: 11, lh: 1.45, color: kSub),
                      ]),
                    ),
                  ]),
                ),
                Container(
                  decoration: const BoxDecoration(border: Border(top: BorderSide(color: kLine))),
                  child: Row(children: [
                    Expanded(
                      child: Tap(
                        onTap: () => toast(context, 'Prescription saved to Files'),
                        child: const SizedBox(
                            height: 50,
                            child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                              Sv('k730a9c', size: 17, color: kSapphire),
                              SizedBox(width: 8),
                              T('Download PDF', size: 14, w: 700, color: kSapphire)
                            ])),
                      ),
                    ),
                    Container(width: 1, height: 50, color: kLine),
                    Expanded(
                      child: Builder(
                        builder: (c) => Tap(
                          onTap: () => shareText(c, shareText0),
                          child: const SizedBox(
                              height: 50,
                              child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                                Sv('k73c2d1', size: 16, color: kSapphire),
                                SizedBox(width: 8),
                                T('Share', size: 14, w: 700, color: kSapphire)
                              ])),
                        ),
                      ),
                    ),
                  ]),
                ),
              ]),
            ),
            Tap(
              scale: 0.98,
              onTap: () => go(context, 'Help'),
              child: Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(color: kTealLine),
                  gradient: const LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [kTealTint, kPaper]),
                ),
                child: Row(children: [
                  Container(
                    width: 46,
                    height: 46,
                    decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(15), boxShadow: softShadow),
                    child: const Center(child: Sv('k1d90f3', size: 21, color: kSapphire)),
                  ),
                  const SizedBox(width: 14),
                  const Expanded(
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    T('Free follow-up until 4 Dec', size: 15, w: 800),
                    T('Send BP readings or questions to Dr. Verma', size: 13, color: kBody)
                  ])),
                  const Sv('kea52fa', size: 18, color: kSub),
                ]),
              ),
            ),
            const Padding(
              padding: EdgeInsets.symmetric(horizontal: 4),
              child: Row(children: [
                Sv('k376b3f', size: 15, color: kSub),
                SizedBox(width: 8),
                T('Saved to Papa’s records automatically', size: 13, color: kSub)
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

/// Live: video calls need the video SDK, which the app doesn't have yet.
/// Says so plainly instead of showing the sample call.
class _LiveCallUnavailable extends ConsumerWidget {
  const _LiveCallUnavailable();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return NScreen(
      headerHeight: 84,
      header: const TopBar(title: 'Video consult', titleSize: 19),
      slivers: [
        box(
          Card2(
            key: const ValueKey('call-unavailable'),
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              const T('Video calls aren’t ready in the app yet', size: 16, w: 800),
              const SizedBox(height: 4),
              const T('Your consult stays booked. If it’s due now, contact support and we’ll connect you with the doctor.',
                  size: 14, lh: 1.45, color: kSub),
              const SizedBox(height: 14),
              SecondaryButton('Contact support', onTap: () async {
                final next = await resolveAppLink(context, ref, type: 'call_support');
                if (next != null && context.mounted) go(context, next);
              }),
            ]),
          ),
          t: 4,
        ),
      ],
    );
  }
}

/// Live: the notes of the consult just finished ([lastConsult]), or a
/// plain empty state when there is none to show.
class _LiveConsultNotes extends ConsumerWidget {
  const _LiveConsultNotes();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = lastConsult;
    final id = c == null ? null : '${c['id'] ?? ''}';
    final summary = id == null || id.isEmpty ? null : ref.watch(consultSummaryProvider(id));
    final doc = c?['doctor'] is Map ? Doctor.fromJson(Map<String, dynamic>.from(c!['doctor'] as Map)) : null;
    return NScreen(
      headerHeight: 84,
      header: TopBar(title: 'Consult notes', titleSize: 19, sub: doc?.name),
      onRefresh: id == null || id.isEmpty ? null : () async => ref.invalidate(consultSummaryProvider(id)),
      slivers: [
        box(
          summary == null
              ? const Card2(
                  key: ValueKey('notes-empty'),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                    T('No notes yet', size: 16, w: 800),
                    SizedBox(height: 4),
                    T('The doctor’s notes and prescription show here after your consult. You’ll also find them in Records.',
                        size: 14, lh: 1.45, color: kSub),
                  ]),
                )
              : summary.hasError
                  ? LoadError(summary.error, onRetry: () => ref.invalidate(consultSummaryProvider(id!)))
                  : summary.hasValue
                      ? consultNotesCard(summary.requireValue)
                      : const SkeletonCard(lines: 4),
          t: 4,
          b: 20,
        ),
      ],
    );
  }
}
