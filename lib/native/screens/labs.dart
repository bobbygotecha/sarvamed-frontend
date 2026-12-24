import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../core/data/api_exception.dart';
import '../../core/providers.dart';
import '../data/addresses.dart';
import '../data/family.dart';
import '../data/format.dart';
import '../data/labs.dart';

import '../kit/hero.dart';
import '../kit/kit.dart';
import '../kit/scenes.dart';
import '../nav.dart';

Widget _tick(String t) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [const Sv('ka48c6f', size: 13, color: kOnDarkHi), const SizedBox(width: 6), T(t, size: 13, color: kOnDarkHi)]);

class LabHomeScreen extends ConsumerStatefulWidget {
  const LabHomeScreen({super.key});

  @override
  ConsumerState<LabHomeScreen> createState() => _LabHomeScreenState();
}

class _LabHomeScreenState extends ConsumerState<LabHomeScreen> {
  final Set<int> _cart = {};

  void _open(List<int> ids) {
    if (ids.isEmpty) return;
    labSelection = ids;
    go(context, 'LabTest');
  }

  @override
  Widget build(BuildContext context) {
    const card = cardShadow;
    final sample = ref.watch(sampleModeProvider);
    final catalogAsync = ref.watch(labCatalogProvider);
    final catalog = catalogAsync.valueOrNull ?? const <LabItem>[];
    // Live and loaded with nothing in it: say so instead of waiting forever.
    final none = !sample && catalogAsync.hasValue && catalog.isEmpty;
    final tests = catalog.where((t) => !t.package).toList();
    final packages = catalog.where((t) => t.package).toList();
    LabItem? pack(String word) => packages.where((p) => p.name.toLowerCase().contains(word)).firstOrNull;
    final advised = packages.where((p) => (p.tag ?? '').startsWith('Advised')).firstOrNull;
    final total = tests.where((t) => _cart.contains(t.id)).fold<double>(0, (a, t) => a + t.price);
    Widget concern(String i, String l) => Tap(
          scale: 0.92,
          onTap: () {
            final p =
                pack(switch (l) { 'Diabetes' => 'diabetes', 'Heart' => 'heart', 'Vitamins' || 'Bones' => 'vitamin', _ => 'full body' });
            _open([if (p != null) p.id]);
          },
          child: Column(children: [
            Container(
              width: 68,
              height: 68,
              decoration: const BoxDecoration(
                  shape: BoxShape.circle, gradient: RadialGradient(center: Alignment(0, -0.3), colors: [Colors.white, kFieldLine])),
              child: Center(child: img(i, w: 46, h: 46)),
            ),
            const SizedBox(height: 8),
            T(l, size: 13, w: 600, color: kInk2, maxLines: 1),
          ]),
        );
    Widget pkg(LabItem p, Color c0) => Tap(
          scale: 0.97,
          onTap: () => _open([p.id]),
          child: Container(
            width: 236,
            clipBehavior: Clip.antiAlias,
            decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(22),
                border: Border.all(color: kLine),
                boxShadow: [sh(0, 10, 24, kInk08)]),
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Container(
                padding: const EdgeInsets.fromLTRB(16, 14, 16, 12),
                decoration:
                    BoxDecoration(gradient: LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [c0, kNavy])),
                child: Stack(clipBehavior: Clip.none, children: [
                  Positioned(
                      right: -40,
                      top: -38,
                      child: Container(
                          width: 90, height: 90, decoration: BoxDecoration(shape: BoxShape.circle, border: Border.all(color: kWhite18)))),
                  Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Row(children: [
                      T('${p.count} tests', size: 12, w: 800, color: kTeal),
                      const Spacer(),
                      if (p.tag != null) Pill(p.tag!, bg: kWhite16, fg: Colors.white, size: 11, w: 800, h: 22, padX: 8),
                    ]),
                    const SizedBox(height: 6),
                    T(p.name, size: 17, w: 800, ls: -0.01, color: Colors.white),
                  ]),
                ]),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 14),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  T(p.summary, size: 13, color: kSub, ellipsis: true),
                  const SizedBox(height: 10),
                  TextCap(
                      child: Row(crossAxisAlignment: CrossAxisAlignment.baseline, textBaseline: TextBaseline.alphabetic, children: [
                    T(rupees(p.price), size: 18, w: 700),
                    if (p.off > 0) ...[
                      const SizedBox(width: 6),
                      T(rupees(p.mrp), size: 12, color: kFaint, decoration: TextDecoration.lineThrough),
                      const SizedBox(width: 6),
                      T('${p.off}% off', size: 12, w: 800, color: kGreen),
                    ],
                    const Spacer(),
                    const Sv('k92cdba', size: 16, color: kSapphire),
                  ])),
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
                  T(rupees(total), size: 20, w: 800, ls: -0.02),
                ]),
                const SizedBox(width: 14),
                Expanded(child: PrimaryButton('Book home collection', onTap: () => _open(_cart.toList()))),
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
                    decoration:
                        BoxDecoration(color: kWhite10, borderRadius: BorderRadius.circular(999), border: Border.all(color: kWhite16)),
                    child: const Row(children: [
                      Sv('k0196e1', size: 15, color: Colors.white),
                      SizedBox(width: 6),
                      T('My reports', size: 13, w: 700, color: Colors.white)
                    ]),
                  ),
                ),
              ]),
              const SizedBox(height: 8),
              Row(children: [
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Label(sample ? 'NABL CERTIFIED LABS' : 'LAB TESTS', size: 11, ls: 0.16, color: kTeal),
                    const SizedBox(height: 8),
                    T(sample ? 'Tests at home,\nreports in 24 h' : 'Tests at home,\nreports in the app',
                        size: 27, w: 800, lh: 1.12, ls: -0.03, color: Colors.white),
                    const SizedBox(height: 12),
                    _tick(sample ? 'Free home collection' : 'Sample collected at home'),
                    const SizedBox(height: 6),
                    _tick(sample ? 'Slots from 6 AM' : 'Pick a time that suits you'),
                    const SizedBox(height: 6),
                    _tick(sample ? 'Up to 60% off' : 'Reports saved to Records'),
                  ]),
                ),
                Bob(
                    dy: 8,
                    ms: 5000,
                    rotate: 0,
                    child: Padding(
                        padding: const EdgeInsets.only(right: 4), child: img('84191ce81e621071d2237e75410d9a23.webp', w: 118, h: 150))),
              ]),
              const SizedBox(height: 18),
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
                    T('Search tests, like HbA1c', size: 15, color: kOnDark)
                  ]),
                ),
              ),
            ]),
          ),
        ),
        box(
          VStack(gap: 26, [
            if (catalogAsync.hasError && !sample) LoadError(catalogAsync.error, onRetry: () => ref.invalidate(labCatalogProvider)),
            if (none)
              const Card2(
                key: ValueKey('labs-empty'),
                child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  T('No lab tests to book yet', size: 16, w: 800),
                  SizedBox(height: 4),
                  T('Tests and health packages show here as soon as a lab near you is on SarvaMed.', size: 14, lh: 1.45, color: kSub),
                ]),
              ),
            // The doctor's advice card is sample content until the server
            // sends advised tests.
            if (advised != null && sample)
              Tap(
                scale: 0.98,
                onTap: () => _open([advised.id]),
                child: Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(color: kAmberLine),
                    gradient: const LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [kAmberSoft, kPaper]),
                  ),
                  child: Row(children: [
                    personAvatar('Rajesh Sharma', size: 46, fontSize: 15),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        const T('DR. VERMA ADVISED', size: 12, w: 800, ls: 0.08, color: kAmber),
                        const SizedBox(height: 2),
                        const T('HbA1c and Lipid profile for Papa', size: 15, w: 800),
                        T('In ${advised.name} package · ${rupees(advised.price)}', size: 13, color: kBody),
                      ]),
                    ),
                    const Sv('k558ffa', size: 18, color: kSub),
                  ]),
                ),
              ),
            if (sample || packages.isNotEmpty)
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
                  concern('7879705a696870cf447ebb4e7d145a89.webp', 'Heart'),
                  concern('0eedf203c6ef66b1450c6899fe29a74c.png', 'Vitamins'),
                  concern('ac3ec0c5788f9ac6b13259bcf839a173.png', 'Bones'),
                  concern('2bc8e2da9cff43e89fb852c5c17519d4.png', 'Women'),
                  concern('837dc87e1fd00039f34830100042a665.png', 'Child'),
                  concern('6499242cdadadb34f30bf34d3aa92c69.png', 'Hair and skin'),
                ],
              ),
            ]),
            if (!none)
            Row(crossAxisAlignment: CrossAxisAlignment.baseline, textBaseline: TextBaseline.alphabetic, children: [
              const Expanded(child: T('Health packages', size: 18, w: 800, ls: -0.01)),
              LinkButton('See all', size: 14, onTap: () => _open([if (packages.isNotEmpty) packages.first.id])),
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
              for (final (k, p) in packages.indexed) ...[
                if (k > 0) const SizedBox(width: 12),
                pkg(p, const [kSapphire, kAzure, Color(0xFF2F6E6B), Color(0xFF7A5600)][k % 4]),
              ],
              if (packages.isEmpty && (sample || catalogAsync.isLoading)) const SizedBox(width: 236, height: 180, child: SkeletonCard(lines: 3)),
            ]),
          ),
        ),
        box(
          VStack(gap: 26, [
            if (sample || tests.isNotEmpty)
            Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              const Padding(padding: EdgeInsets.only(bottom: 12), child: T('Popular tests', size: 18, w: 800, ls: -0.01)),
              NGroup(inset: 14, [
                for (final t in tests)
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                    child: Row(children: [
                      Expanded(
                          child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [T(t.name, size: 15, w: 700), T(t.summary, size: 12, color: kSub, maxLines: 1, ellipsis: true)])),
                      T(rupees(t.price), size: 15, w: 700),
                      const SizedBox(width: 12),
                      Tap(
                        scale: 0.92,
                        haptic: false,
                        onTap: () {
                          HapticFeedback.selectionClick();
                          setState(() => _cart.contains(t.id) ? _cart.remove(t.id) : _cart.add(t.id));
                        },
                        child: AnimatedContainer(
                          duration: const Duration(milliseconds: 180),
                          width: 74,
                          height: 34,
                          decoration: BoxDecoration(
                            color: _cart.contains(t.id) ? kSapphire : Colors.white,
                            borderRadius: BorderRadius.circular(11),
                            border: Border.all(color: kSapphire, width: 1.5),
                          ),
                          child: Center(
                              child: T(_cart.contains(t.id) ? 'Added' : 'Add',
                                  size: 13, w: 800, color: _cart.contains(t.id) ? Colors.white : kSapphire)),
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
                const Padding(padding: EdgeInsets.fromLTRB(8, 0, 8, 14), child: Label('HOW IT WORKS')),
                Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  for (final s in [
                    ('k7ce74b', 'Book a slot', sample ? 'From 6 AM' : 'At a time you pick'),
                    ('k66423d', 'Sample at home', 'By a trained phlebotomist'),
                    ('k0c8266', 'Report in app', 'Explained simply')
                  ])
                    Expanded(
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 2),
                        child: Column(children: [
                          IconTile(s.$1, size: 42, iconSize: 19, radius: 14),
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
              child: Dashed(
                fill: Colors.white,
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                  child: Row(children: [
                    IconTile('k75fa5b'),
                    const SizedBox(width: 12),
                    const Expanded(
                        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      T('Have a doctor’s test slip?', size: 15, w: 700),
                      T('Upload it and we’ll book the right tests', size: 13, color: kSub)
                    ])),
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

class LabTestScreen extends ConsumerStatefulWidget {
  const LabTestScreen({super.key});

  @override
  ConsumerState<LabTestScreen> createState() => _LabTestScreenState();
}

class _LabTestScreenState extends ConsumerState<LabTestScreen> {
  Set<int>? _who;
  int _slot = 0;
  int? _addressId;
  bool _paying = false;

  Future<void> _pay(List<LabItem> items, List<LabSlot> slots, Address? addr) async {
    if (items.isEmpty || (_who ?? const {}).isEmpty) return;
    setState(() => _paying = true);
    HapticFeedback.heavyImpact();
    try {
      await bookLab(ref,
          testIds: [for (final i in items) i.id],
          memberIds: _who!.toList(),
          slot: slots.isEmpty ? null : slots[_slot.clamp(0, slots.length - 1)],
          addressId: addr?.id);
      if (mounted) go(context, 'LabBooked');
    } catch (e) {
      if (mounted) toast(context, friendlyError(e));
    } finally {
      if (mounted) setState(() => _paying = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final sample = ref.watch(sampleModeProvider);
    final catalog = ref.watch(labCatalogProvider).valueOrNull ?? const <LabItem>[];
    final items = [for (final id in labSelection) ...catalog.where((c) => c.id == id)];
    final single = items.length == 1 ? items.first : null;
    final family = ref.watch(familyProvider).valueOrNull ?? const <Member>[];
    final people = [...family.where((m) => m.isSelf), ...family.where((m) => !m.isSelf)].take(3).toList();
    if (_who == null && family.isNotEmpty) {
      // Sample data shows the family's father; live starts with you.
      final first = (sample ? family.where((m) => m.relation == 'father').firstOrNull : null) ?? people.first;
      _who = {first.id};
    }
    final who = _who ?? const <int>{};
    final addresses = ref.watch(addressesProvider).valueOrNull ?? const <Address>[];
    final addr =
        addresses.where((a) => a.id == _addressId).firstOrNull ?? addresses.where((a) => a.isDefault).firstOrNull ?? addresses.firstOrNull;
    final slotsAsync = ref.watch(labSlotsProvider);
    final slots = slotsAsync.valueOrNull ?? const <LabSlot>[];
    final slot = slots.isEmpty ? null : slots[_slot.clamp(0, slots.length - 1)];
    final perPerson = items.fold<double>(0, (a, i) => a + i.price);
    final mrp = items.fold<double>(0, (a, i) => a + i.mrp);
    final off = mrp <= perPerson ? 0 : ((1 - perPerson / mrp) * 100).round();
    final testCount = items.fold<int>(0, (a, i) => a + i.count);
    final groups = single != null && single.groups.isNotEmpty
        ? single.groups
        : [
            LabGroup('Tests', 'blue', [for (final i in items) (i.name, i.summary)])
          ];
    final listed = groups.fold<int>(0, (a, g) => a + g.tests.length);
    final fasting = items.where((i) => i.fasting).firstOrNull;
    final n = who.length;
    (Color, Color) tone(String t) => switch (t) {
          'amber' => (kAmberTint, kAmber),
          'teal' => (kTealTint, const Color(0xFF2F6E6B)),
          'blue' => (kBlueTint, kSapphire),
          _ => (kBg, kBody),
        };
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
                    decoration: const BoxDecoration(shape: BoxShape.circle, color: kGreenTint),
                    child: const Center(child: Sv('kb65fb9', size: 10, color: kGreen)),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                      child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [T(t.$1, size: 14, w: 700), T(t.$2, size: 12, color: kSub)])),
                ]),
              ),
          ]),
        );
    Widget person(Member m) {
      final on = who.contains(m.id);
      return Expanded(
        child: Tap(
          scale: 0.95,
          onTap: () => setState(() {
            if (on && who.length > 1) {
              _who!.remove(m.id);
            } else {
              _who!.add(m.id);
            }
          }),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 200),
            padding: const EdgeInsets.fromLTRB(6, 14, 6, 12),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: on ? kSapphire : kBorderSoft, width: 1.5),
              boxShadow: on ? [sh(0, 8, 18, kSapphire10)] : const [],
            ),
            child: Column(children: [
              SizedBox(
                width: 44,
                height: 44,
                child: Stack(clipBehavior: Clip.none, children: [
                  personAvatar(m.name, size: 44, fontSize: 14),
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
                        decoration:
                            BoxDecoration(shape: BoxShape.circle, color: kSapphire, border: Border.all(color: Colors.white, width: 2)),
                        child: const Center(child: Sv('kc03364', size: 11, color: Colors.white)),
                      ),
                    ),
                  ),
                ]),
              ),
              const SizedBox(height: 8),
              T(m.short, size: 14, w: 700, ellipsis: true),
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
            decoration:
                BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(16), border: Border.all(color: kBorder, width: 1.5)),
            child: Row(children: [
              IconTile(icon, radius: 13),
              const SizedBox(width: 12),
              Expanded(
                  child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [T(k, size: 12, w: 700, color: kSub), T(v, size: 15, w: 800, maxLines: 1, ellipsis: true)])),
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
            T('$n ${n == 1 ? 'person' : 'people'} · $testCount ${testCount == 1 ? 'test' : 'tests'}', size: 12, w: 700, color: kSub),
            T(rupees(perPerson * n), size: 20, w: 800, ls: -0.02),
          ]),
          const SizedBox(width: 14),
          Expanded(
            child: PrimaryButton('Pay ${rupees(perPerson * n)}',
                icon: const Sv('k5520fc', size: 17, color: Colors.white),
                loading: _paying,
                enabled: items.isNotEmpty && n > 0,
                onTap: () => _pay(items, slots, addr)),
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
                Expanded(child: T(single?.package ?? false ? 'Health package' : 'Lab tests', size: 15, w: 700, color: kOnDark)),
              ]),
              const SizedBox(height: 10),
              Row(children: [
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    if (single?.tag != null) ...[
                      Pill(single!.tag!,
                          bg: const Color(0x29E9A15C),
                          fg: const Color(0xFFF2C08F),
                          w: 800,
                          h: 26,
                          icon: const Sv('kbe451d', size: 12, color: Color(0xFFF2C08F))),
                      const SizedBox(height: 10),
                    ],
                    T(single?.name ?? (items.isEmpty ? ' ' : '${items.length} lab tests'),
                        size: 28, w: 800, lh: 1.1, ls: -0.03, color: Colors.white),
                    const SizedBox(height: 4),
                    T(
                        [
                          '$testCount ${testCount == 1 ? tr('test') : tr('tests')}',
                          if (sample) 'Thyrocare · NABL certified' else if (single != null && single.lab.isNotEmpty) single.lab,
                        ].join(' · '),
                        size: 13,
                        color: kOnDark),
                    const SizedBox(height: 14),
                    TextCap(
                        child: Row(crossAxisAlignment: CrossAxisAlignment.center, children: [
                      T(rupees(perPerson), size: 30, w: 700, ls: -0.03, color: Colors.white),
                      if (off > 0) ...[
                        const SizedBox(width: 8),
                        T(rupees(mrp), size: 15, color: kSlate, decoration: TextDecoration.lineThrough),
                        const SizedBox(width: 8),
                        Container(
                          height: 24,
                          padding: const EdgeInsets.symmetric(horizontal: 8),
                          decoration: BoxDecoration(color: kMint18, borderRadius: BorderRadius.circular(8)),
                          child: Center(child: T('$off% off', size: 12, w: 800, color: kMintText)),
                        ),
                      ],
                    ])),
                  ]),
                ),
                Bob(dy: 8, ms: 5000, rotate: 0, child: img('84191ce81e621071d2237e75410d9a23.webp', w: 104, h: 140)),
              ]),
              const SizedBox(height: 16),
              GlassStrip([
                for (final f in sample
                    ? const [('ke276db', 'Report in 24 h'), ('kcd1612', '1 blood sample'), ('k221b17', 'Free pickup')]
                    : [
                        ('ke276db', tr('Report in {0} h').replaceAll('{0}', '${items.isEmpty ? 24 : items.map((i) => i.reportHours).reduce((a, c) => a > c ? a : c)}')),
                        ('k221b17', 'Home collection'),
                      ])
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 4),
                    child: Column(children: [
                      Sv(f.$1, size: 16, color: Colors.white),
                      const SizedBox(height: 4),
                      T(f.$2, size: 12, w: 700, color: Colors.white, ellipsis: true),
                    ]),
                  ),
              ]),
            ]),
          ),
        ),
        box(
          VStack(gap: 18, [
            if (sample && (single?.tag ?? '').startsWith('Advised'))
              Tap(
                scale: 0.98,
                onTap: () => go(context, 'Analysis'),
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                  decoration:
                      BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(18), border: Border.all(color: kBorderSoft)),
                  child: Row(children: [
                    IconTile('k66423d', tone: Tone.amber, radius: 13),
                    const SizedBox(width: 12),
                    const Expanded(
                        child: Rt([
                      R('Why this package? ', w: 700, color: kInk),
                      R('Papa’s HbA1c was 7.4% on 14 Nov. Dr. Verma asked to recheck sugar and cholesterol.')
                    ], size: 13, lh: 1.45, color: kBody)),
                    const Sv('k619d45', size: 18, color: kMuted),
                  ]),
                ),
              ),
            if (fasting != null)
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                decoration:
                    BoxDecoration(color: kAmberSoft, borderRadius: BorderRadius.circular(18), border: Border.all(color: kAmberLine)),
                child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  const Sv('ke2f0be', size: 20, color: kAmber),
                  const SizedBox(width: 12),
                  Expanded(
                      child: Rt([
                    R(sample ? '${fasting.preparation}. ' : fasting.preparation, w: 700, color: kInk),
                    // Advice about medicines comes from the lab, not the app.
                    if (sample) const R('Water is fine. Take BP medicines as usual, but skip diabetes medicines until after the sample.')
                  ], size: 13, lh: 1.5, color: kInk2)),
                ]),
              ),
            Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              const Padding(padding: EdgeInsets.only(bottom: 10), child: T('Who’s getting tested?', size: 17, w: 800)),
              Row(children: [
                for (final (k, m) in people.indexed) ...[if (k > 0) const SizedBox(width: 10), person(m)],
              ]),
            ]),
            Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              const Padding(padding: EdgeInsets.only(bottom: 10), child: T('Home collection', size: 17, w: 800)),
              choice('k052533', addr?.title ?? 'Add an address', addr == null ? 'Where should we collect?' : addr.line, () async {
                if (addresses.isEmpty) return go(context, 'Addresses');
                final labels = [for (final a in addresses) '${a.title} · ${a.line}'];
                final v = await pickOne(context, 'Collect from', [...labels, 'Add a new address'],
                    current: addr == null ? null : '${addr.title} · ${addr.line}');
                if (v == null || !mounted) return;
                if (v == 'Add a new address') return go(context, 'Addresses');
                setState(() => _addressId = addresses[labels.indexOf(v)].id);
              }),
              const SizedBox(height: 8),
              choice('k7ce74b', 'Collection time', slot?.label ?? (slotsAsync.hasValue ? 'No times free right now' : 'Loading times…'), () async {
                if (slots.isEmpty) return;
                final labels = [for (final x in slots) x.label];
                final v = await pickOne(context, 'Collection time', labels, current: slot?.label);
                if (v != null) setState(() => _slot = labels.indexOf(v));
              }),
            ]),
            Card2(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                Padding(
                  padding: const EdgeInsets.only(top: 14),
                  child: Row(crossAxisAlignment: CrossAxisAlignment.baseline, textBaseline: TextBaseline.alphabetic, children: [
                    const T('What’s included', size: 17, w: 800),
                    const Spacer(),
                    T('$listed ${listed == 1 ? 'test' : 'tests'}', size: 13, color: kSub),
                  ]),
                ),
                for (final (k, g) in groups.indexed) group(g.name, tone(g.tone).$1, tone(g.tone).$2, g.tests, line: k > 0),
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

class LabBookedScreen extends ConsumerWidget {
  const LabBookedScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final sample = ref.watch(sampleModeProvider);
    final b = lastLabBooking ?? const <String, dynamic>{};
    final slot = b['slot'] is Map ? Map<String, dynamic>.from(b['slot'] as Map) : const <String, dynamic>{};
    DateTime? at(String k) => slot['date'] == null || slot[k] == null ? null : DateTime.tryParse('${slot['date']}T${slot[k]}:00');
    final start = at('startTime');
    final end = at('endTime');
    final when = start == null || end == null ? (sample ? 'Fri 27 Nov, 7:00 – 8:00 AM' : 'Time to be confirmed') : LabSlot('', start, end).range;
    final patients = [for (final p in (b['patients'] as List? ?? const [])) Member.fromJson(Map<String, dynamic>.from(p as Map))];
    final first = patients.firstOrNull;
    final name = first == null ? (sample ? 'Papa' : '') : (first.isSelf ? 'you' : first.short);
    final tests = [for (final t in (b['tests'] as List? ?? const [])) LabItem.fromJson(Map<String, dynamic>.from(t as Map))];
    final fasting = b.isEmpty || tests.any((t) => t.fasting);
    final prep = tests.where((t) => t.fasting && t.preparation.isNotEmpty).firstOrNull?.preparation ?? '';
    final remindAt = start == null
        ? '8 PM tonight'
        : '${start.subtract(const Duration(hours: 11)).hour % 12 == 0 ? 12 : start.subtract(const Duration(hours: 11)).hour % 12} PM tonight';
    Widget step(String t, String when, int state, {bool last = false}) => IntrinsicHeight(
          child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Column(children: [
              Container(
                width: 22,
                height: 22,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: state == 2 ? kGreen : Colors.white,
                  border: state == 2 ? null : Border.all(color: state == 1 ? kAzure : kDash, width: state == 1 ? 6 : 2),
                ),
                child: state == 2 ? const Center(child: Sv('k4ccb9c', size: 12, color: Colors.white)) : null,
              ),
              if (!last)
                Expanded(
                  child: Container(
                    width: 2,
                    constraints: const BoxConstraints(minHeight: 12),
                    margin: const EdgeInsets.symmetric(vertical: 4),
                    decoration: BoxDecoration(color: state == 2 ? kGreen : kBorder, borderRadius: BorderRadius.circular(2)),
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
    return SuccessScene(
      title: 'Test booked',
      subtitle: T('Home collection · $when', size: 14, color: kBody),
      mascot: 190,
      onClose: () => Navigator.of(context, rootNavigator: true).popUntil((r) => r.isFirst),
      sheet: VStack(gap: 14, [
        Card2(
          child: Column(children: [
            step('Booked', 'Today, ${DateFormat('h:mm a').format(DateTime.tryParse('${b['createdAt']}')?.toLocal() ?? DateTime.now())}', 2),
            step('Phlebotomist assigned', sample ? 'Tomorrow by 6 AM' : 'Before your time', 1),
            step('Sample collected', '', 0),
            step('Report ready', 'Within ${tests.isEmpty ? 24 : tests.map((t) => t.reportHours).reduce((a, c) => a > c ? a : c)} hours', 0,
                last: true),
          ]),
        ),
        if (fasting && (sample || prep.isNotEmpty))
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
            decoration: BoxDecoration(color: kAmberSoft, borderRadius: BorderRadius.circular(18)),
            child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              const Sv('k8edf6f', size: 20, color: kAmber),
              const SizedBox(width: 12),
              Expanded(
                  child: sample
                      ? Rt([R('We’ll remind $name to start fasting at '), R(remindAt, w: 700, color: kInk), const R('.')],
                          size: 13, lh: 1.5, color: kInk2)
                      : Rt([const R('Before the test: ', w: 700, color: kInk), R(prep)], size: 13, lh: 1.5, color: kInk2)),
            ]),
          ),
        if (sample) PrimaryButton('See how reports look', onTap: () => go(context, 'Analysis')),
        SizedBox(
          height: 48,
          child:
              Center(child: LinkButton('Back to Home', onTap: () => Navigator.of(context, rootNavigator: true).popUntil((r) => r.isFirst))),
        ),
      ]),
    );
  }
}
