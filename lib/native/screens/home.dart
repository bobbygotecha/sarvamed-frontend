
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/i18n.dart';
import '../../core/live_config.dart';
import '../../core/providers.dart';
import '../data/addresses.dart';
import '../kit/glass_header.dart';
import '../data/cabinet.dart';
import 'cabinet.dart' show expiryText;
import 'insights_card.dart';
import 'reorder_card.dart';
import 'today_card.dart';
import 'address_sheet.dart';
import '../data/doses.dart';
import '../data/family.dart';
import '../data/lab_results.dart' show homeFlagsProvider;
import '../data/meds.dart';
import '../data/order.dart';
import '../data/orders.dart';
import '../kit/kit.dart';
import '../nav.dart';
import 'consent_sheet.dart';

// Flat navy at the top (the status bar and the pinned search sit on the
// same colour), lightening below the search.
const _heroGradient = LinearGradient(
  begin: Alignment.topCenter,
  end: Alignment.bottomCenter,
  colors: [kNavyDeep, kNavyDeep, kNavy, kNavyMid],
  stops: [0, 0.42, 0.7, 1],
);

class HomeScreen extends ConsumerStatefulWidget {
  const HomeScreen({super.key});

  @override
  ConsumerState<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends ConsumerState<HomeScreen> {
  final PageController _pages = PageController();
  int _page = 0;

  // scrolled past the dark hero: the glass bar's buttons turn light
  bool _pastHero = false;


  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) checkConsent(context, ref);
    });
  }

  @override
  void dispose() {
    _pages.dispose();
    super.dispose();
  }

  /// Pull to refresh: asks the server again for everything Home shows.
  Future<void> _refresh() async {
    HapticFeedback.selectionClick();
    final pin = ref.read(addressesProvider).valueOrNull?.firstOrNull?.pincode;
    ref
      ..invalidate(meProvider)
      ..invalidate(familyProvider)
      ..invalidate(ordersProvider)
      ..invalidate(dosesProvider)
      ..invalidate(addressesProvider)
      ..invalidate(scheduledMedsProvider)
      ..invalidate(homeFlagsProvider);
    if (pin != null && pin.length == 6) ref.invalidate(serviceabilityProvider(pin));
    Future<void> ok(Future<Object?> f) => f.then<void>((_) {}, onError: (_) {});
    await Future.wait([
      ok(ref.read(meProvider.future)),
      ok(ref.read(familyProvider.future)),
      ok(ref.read(ordersProvider.future)),
      ok(ref.read(dosesProvider.future)),
      ok(ref.read(addressesProvider.future)),
      ok(ref.read(scheduledMedsProvider.future)),
      ok(ref.read(liveConfigProvider.notifier).refresh()),
      ok(ref.read(cabinetProvider.notifier).refresh()),
    ]);
  }

  @override
  Widget build(BuildContext context) {
    final live = ref.watch(liveConfigProvider);
    return NotificationListener<ScrollUpdateNotification>(
      onNotification: (n) {
        if (n.depth == 0 && n.metrics.axis == Axis.vertical) {
          final past = n.metrics.pixels > 130;
          if (past != _pastHero) setState(() => _pastHero = past);
        }
        return false;
      },
      child: Stack(
      children: [
        NScreen(
          bg: kBg,
          topBg: kNavyDeep,
          darkTop: true,
          underStatusBar: true,
          extraBottom: 96,
          onRefresh: _refresh,
          slivers: [
            SliverToBoxAdapter(child: _hero(context)),
            box(
              VStack(gap: 24, [
                FadeIn(child: _tiles(context)),
                if (live.on(Feature.doseReminders)) ...[
                  FadeIn(delay: const Duration(milliseconds: 50), child: _greeting(context)),
                  const FadeIn(delay: Duration(milliseconds: 70), child: TodayCard()),
                ],
                if (live.on(Feature.reorder)) const FadeIn(delay: Duration(milliseconds: 80), child: ReorderCard()),
                if (live.on(Feature.medicineCabinet) && _expiring() != null)
                  FadeIn(delay: const Duration(milliseconds: 80), child: _expiryCard(context, _expiring()!)),
                FadeIn(delay: const Duration(milliseconds: 100), child: _setup(context)),
                // Sample: the design's invitation. Live: the family's real flags, or nothing.
                if (ref.watch(sampleModeProvider) && live.on(Feature.prescriptionUpload))
                  FadeIn(delay: const Duration(milliseconds: 150), child: _insights(context)),
                if (!ref.watch(sampleModeProvider) && live.on(Feature.healthInsights))
                  const FadeIn(delay: Duration(milliseconds: 150), child: HomeInsightsCard()),
                if (live.on(Feature.refills)) FadeIn(delay: const Duration(milliseconds: 200), child: _refill(context)),
                if (live.on(Feature.family)) FadeIn(delay: const Duration(milliseconds: 200), child: _family(context)),
              ]),
              t: 22,
            ),
          ],
        ),
      ],
    ),
    );
  }

  // --- hero ------------------------------------------------------------------

  static String _initial(String? initials) => (initials == null || initials.isEmpty) ? 'A' : initials.substring(0, 1);

  Widget _hero(BuildContext context) {
    final live = ref.watch(liveConfigProvider);
    final slides = [Feature.prescriptionUpload, Feature.family, Feature.doseReminders].where(live.on).length;
    final list = ref.watch(addressesProvider).valueOrNull ?? const <Address>[];
    final addr = list.where((a) => a.isDefault).firstOrNull ?? list.firstOrNull;
    final served = addr == null || ref.watch(sampleModeProvider) || addr.pincode.length != 6
        ? null
        : ref.watch(serviceabilityProvider(addr.pincode)).valueOrNull?.ok;
    return Stack(
      clipBehavior: Clip.none,
      children: [
        // pulling down past the top shows more of the hero, not a white gap
        Positioned(left: 0, right: 0, top: -600, height: 640, child: const ColoredBox(color: kNavyDeep)),
        Layered(
          padding: EdgeInsets.only(top: 18 + MediaQuery.paddingOf(context).top, bottom: 18),
          base: const BoxDecoration(
            borderRadius: BorderRadius.vertical(bottom: Radius.circular(28)),
            gradient: _heroGradient,
          ),
          overlay: const BoxDecoration(
            borderRadius: BorderRadius.vertical(bottom: Radius.circular(28)),
            gradient: RadialGradient(
              center: Alignment(0.75, 0.65),
              radius: 0.5,
              colors: [kCobalt33, kCobalt00],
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
                      onTap: () => showAddressSheet(context),
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        HStack(gap: 6, [
                          const Sv('k27c9c7', size: 20, color: Colors.white),
                          Flexible(
                              child: T(addr?.title ?? 'Add address', size: 22, w: 800, ls: -0.02, color: Colors.white, ellipsis: true)),
                          const Sv('kb032d9', size: 16, color: Colors.white),
                        ]),
                        const SizedBox(height: 2),
                        if (served == false)
                          const T('We don’t deliver here yet', size: 14, w: 700, color: Color(0xFFFFC56B), ellipsis: true)
                        else
                          T(addr == null ? 'Where should we deliver?' : '${addr.line}, ${addr.city}',
                              size: 14, color: kOnDark, ellipsis: true),
                      ]),
                    ),
                  ),
                  if (glassHeaderOn) ...[
                    // iOS 26: the bell and the avatar are in the native glass
                    // bar, which morphs into the next page's buttons
                    SizedBox(
                      width: 44 + 12 + 46,
                      height: 46,
                      child: GlassHeaderItems(
                      trailing: [
                        HeaderButton(
                            id: 'bell', icon: 'kaac9a5', label: tr('Notifications'), badge: true, onTap: () => go(context, 'Notifications')),
                        HeaderButton(
                            id: 'me',
                            text: _initial(ref.watch(meProvider).valueOrNull?.initials),
                            label: tr('Account'),
                            onTap: () => go(context, 'Account')),
                      ],
                        centerY: 18 + 23,
                        dark: !_pastHero,
                        scrolls: true,
                      ),
                    ),
                  ] else ...[
                  Tap(
                    scale: 0.9,
                    label: 'Notifications',
                    onTap: () => go(context, 'Notifications'),
                    child: Container(
                      width: 44,
                      height: 44,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: kWhite06,
                        border: Border.all(color: kWhite14),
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
                              border: Border.all(color: kNavy, width: 2),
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
                        border: Border.all(color: kTeal, width: 2),
                        gradient: const LinearGradient(
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                          colors: [kPaper, kSky],
                        ),
                      ),
                      alignment: Alignment.center,
                      child: const T('A', size: 17, w: 800, color: kSapphire),
                    ),
                  ),
                  ],
                ]),
              ),
              const SizedBox(height: 16),
              SizedBox(
                height: 238,
                child: PageView(
                  clipBehavior: Clip.none,
                  controller: _pages,
                  onPageChanged: (p) {
                    HapticFeedback.selectionClick();
                    setState(() => _page = p);
                  },
                  children: [
                    if (live.on(Feature.prescriptionUpload)) _slide(
                      art: '0f1636888968f5598bd34f1d4a8e7a8d.webp',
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
                    if (live.on(Feature.family)) _slide(
                      art: '1ec47475548323b75d27266c4e35b9b1.webp',
                      kicker: 'ONE PLAN FOR THE FAMILY',
                      title: 'Care for your whole family',
                      a: ('ADD UP TO', '6 MEMBERS'),
                      b: ('REMINDERS', 'FOR EACH'),
                      cta: 'Add family',
                      onTap: () => go(context, 'AddMember'),
                    ),
                    if (live.on(Feature.doseReminders)) _slide(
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
              const SizedBox(height: 2),
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  for (var i = 0; i < slides; i++)
                    AnimatedContainer(
                      duration: const Duration(milliseconds: 260),
                      curve: Curves.easeOutCubic,
                      margin: const EdgeInsets.symmetric(horizontal: 3),
                      width: i == _page ? 18 : 6,
                      height: 6,
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(3),
                        color: i == _page ? Colors.white : kWhite35,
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

  /// One banner, straight on the navy hero (no card): a widely spaced
  /// kicker, a large light title, two facts split by a hairline, a dark
  /// glass button, and the picture large on the right.
  Widget _slide({
    required String art,
    double artRight = 0,
    double artTop = 0,
    double artW = 0,
    double artH = 0,
    required String kicker,
    required String title,
    required (String, String) a,
    required (String, String) b,
    required String cta,
    required VoidCallback onTap,
  }) {
    Widget stat((String, String) s) => Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
          T(s.$1, size: 12.5, ls: 0.02, color: kWhite70),
          const SizedBox(height: 2),
          T(s.$2, size: 17, w: 800, ls: -0.01, color: Colors.white),
        ]);
    return Stack(clipBehavior: Clip.none, children: [
      Positioned(
        right: 6,
        top: 34,
        child: Bob(dy: 6, ms: 6000, rotate: 0, child: img(art, w: 158, h: 186)),
      ),
      Padding(
        padding: const EdgeInsets.fromLTRB(20, 14, 20, 6),
        child: TextCap(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            // Wide letter spacing breaks Hindi script apart, so only for Latin.
            T(kicker, size: 11, w: 500, ls: appLang.value == 'en' ? 0.26 : 0, color: kWhite70, maxLines: 1, ellipsis: true),
            const SizedBox(height: 8),
            SizedBox(width: 222, child: T(title, size: 27, ls: -0.025, lh: 1.12, color: Colors.white, maxLines: 2, ellipsis: true)),
            const SizedBox(height: 16),
            IntrinsicHeight(
              child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                stat(a),
                Container(width: 1, margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 2), color: kWhite18),
                stat(b),
              ]),
            ),
            const Spacer(),
            Tap(
              onTap: onTap,
              scale: 0.95,
              child: LiquidGlass(
                height: 44,
                dark: true,
                padding: const EdgeInsets.fromLTRB(20, 0, 16, 0),
                child: Row(mainAxisSize: MainAxisSize.min, children: [
                  T(cta, size: 16, w: 600, color: Colors.white),
                  const SizedBox(width: 6),
                  const Sv('ka012b3', size: 14, color: Colors.white),
                ]),
              ),
            ),
          ]),
        ),
      ),
    ]);
  }

  // --- body ------------------------------------------------------------------

  Widget _tiles(BuildContext context) {
    Widget tile(String icon, String label, String to, {bool primary = false}) => Expanded(
          child: Builder(
            // the page grows out of the card (iOS zoom transition)
            builder: (card) => Tap(
            scale: 0.95,
            // Medicines opens the same search as the footer's bar (under the
            // glass footer); the other tiles grow out of their card.
            onTap: () => to == 'Search' ? openMedicineSearch(context) : zoomTo(card, to, color: primary ? kSapphire : Colors.white),
            child: Container(
              height: 88,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(20),
                color: primary ? null : Colors.white,
                gradient: primary
                    ? const LinearGradient(
                        begin: Alignment(-0.35, -1),
                        end: Alignment(0.35, 1),
                        colors: [kAzure, kSapphire],
                      )
                    : null,
                boxShadow: [
                  primary ? sh(0, 12, 22, kSapphire28) : sh(0, 6, 16, kInk06),
                ],
              ),
              // Large text: the tile keeps its shape and its words shrink to fit.
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 4),
                  child: Column(mainAxisSize: MainAxisSize.min, children: [
                    Sv(icon, size: 24, color: primary ? Colors.white : kSapphire),
                    const SizedBox(height: 8),
                    T(label, size: 13, w: 700, color: primary ? Colors.white : kInk, maxLines: 1),
                  ]),
                ),
              ),
            ),
          ),
          ),
        );
    final live = ref.watch(liveConfigProvider);
    return HStack(gap: 12, [
      tile('k24a4fc', 'Medicines', live.on(Feature.medicineSearch) ? 'Search' : 'RxUpload', primary: true),
      if (live.on(Feature.doctorConsults)) tile('k7f8ecb', 'Doctor', 'DocHome'),
      if (live.on(Feature.labTests)) tile('k7976be', 'Lab tests', 'LabHome'),
      tile('k64e4ba', 'More', 'MoreServices'),
    ]);
  }

  String _hello() {
    final h = clock().hour;
    final part = h < 12 ? 'GOOD MORNING' : (h < 17 ? 'GOOD AFTERNOON' : 'GOOD EVENING');
    final name = ref.watch(meProvider).valueOrNull?.name.split(' ').first;
    return name == null || name.isEmpty ? part : '$part, ${name.toUpperCase()}';
  }

  /// Swara's one-line nudge: who still has doses today, and when she'll remind them.
  String _nudge() {
    final doses = ref.watch(dosesProvider).valueOrNull ?? const <Dose>[];
    final family = ref.watch(familyProvider).valueOrNull ?? const <Member>[];
    for (final m in [...family.where((m) => !m.isSelf), ...family.where((m) => m.isSelf)]) {
      final left = [
        for (final d in doses)
          if (d.memberId == m.id && !d.done) d
      ];
      if (left.isEmpty) continue;
      final who = m.isSelf ? 'You have' : '${m.short} has';
      final them = m.isSelf ? 'you' : (m.gender == 'female' ? 'her' : (m.gender == 'male' ? 'him' : 'them'));
      final at = left.first.at;
      final when = at.minute == 0 ? '${at.hour % 12 == 0 ? 12 : at.hour % 12} ${at.hour < 12 ? 'AM' : 'PM'}' : left.first.time;
      return '$who ${left.length} ${left.length == 1 ? 'dose' : 'doses'} left today. I’ll remind $them at $when.';
    }
    return doses.isEmpty ? 'Ask me anything about your family’s medicines.' : 'Everyone’s doses are done for today.';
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
              colors: [kBlueWash, kPaper],
              stops: [0, 0.7],
            ),
            border: Border.all(color: kSky),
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
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    T(_hello(), size: 11, w: 800, ls: 0.08, color: kTealText, maxLines: 1),
                    const SizedBox(height: 3),
                    T(_nudge(), size: 14, w: 700, lh: 1.35),
                  ]),
                ),
                const Sv('k7d348b', size: 18),
              ]),
            ),
          ]),
        ),
      );

  /// The medicine at home that needs attention first: expired, then soonest.
  CabinetItem? _expiring() => ref.watch(cabinetProvider).where((i) => i.expired || i.soon).firstOrNull;

  Widget _expiryCard(BuildContext context, CabinetItem i) {
    final whose = i.who == 'You' ? 'Your' : '${i.who}’s';
    final others = ref.read(cabinetProvider).where((x) => (x.expired || x.soon) && x.id != i.id).length;
    return Tap(
      scale: 0.98,
      onTap: () => go(context, 'Cabinet'),
      child: Container(
        padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
        decoration: BoxDecoration(
          color: i.expired ? kRedTint : kAmberSoft,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: i.expired ? const Color(0xFFF2CFCC) : kAmberLine),
        ),
        child: Row(children: [
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(12)),
            child: Center(
              child: i.expired
                  ? const Icon(CupertinoIcons.exclamationmark_octagon_fill, size: 19, color: kRed)
                  : const Sv('k24a4fc', size: 18, color: kAmber),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              T('$whose ${i.name} ${i.expired ? 'has expired' : expiryText(i).replaceFirst('Expires', 'expires')}',
                  size: 14.5, w: 800, lh: 1.3, maxLines: 2, ellipsis: true),
              T(others > 0 ? '+ $others more in your medicine cabinet' : (i.expired ? 'Don’t take it. Tap for safe disposal.' : 'Use it up first or reorder in time.'),
                  size: 12.5, color: kSub),
            ]),
          ),
          const Icon(CupertinoIcons.chevron_right, size: 15, color: kMuted),
        ]),
      ),
    );
  }

  Widget _setup(BuildContext context) {
    var done = 2;
    if (!ref.watch(sampleModeProvider)) {
      final fam = ref.watch(familyProvider).valueOrNull ?? const <Member>[];
      final addr = ref.watch(addressesProvider).valueOrNull ?? const <Address>[];
      final meds = ref.watch(scheduledMedsProvider).valueOrNull ?? const <ScheduledMed>[];
      final self = fam.where((m) => m.isSelf).firstOrNull;
      done = [
        self != null,
        fam.length > 1,
        addr.isNotEmpty,
        meds.isNotEmpty,
      ].where((e) => e).length;
      if (done >= 4) return const SizedBox.shrink();
    }
    return _setupCard(context, done);
  }

  Widget _setupCard(BuildContext context, int done) => Tap(
        scale: 0.98,
        onTap: () => go(context, 'Setup'),
        child: Card2(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
          child: HStack(gap: 14, [
            SizedBox(
              width: 44,
              height: 44,
              child: Stack(children: [
                const Sv('k063991', size: 44),
                Center(child: T('$done/4', size: 13, w: 800)),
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
        child: Layered(
          clipBehavior: Clip.antiAlias,
          base: BoxDecoration(
            borderRadius: BorderRadius.circular(22),
            gradient: const LinearGradient(
              begin: Alignment(-0.5, -1),
              end: Alignment(0.5, 1),
              colors: [kSapphire, kNavy],
            ),
            boxShadow: [sh(0, 14, 30, kInk22)],
          ),
          overlay: BoxDecoration(
            borderRadius: BorderRadius.circular(22),
            gradient: const RadialGradient(
              center: Alignment(1, -1),
              radius: 1.1,
              colors: [kAzure60, kAzure00],
            ),
          ),
          child: Stack(children: [
            Positioned(
              right: -30,
              bottom: -40,
              child: Container(
                width: 140,
                height: 140,
                decoration: BoxDecoration(shape: BoxShape.circle, border: Border.all(color: kTeal20)),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(18, 18, 12, 18),
              child: HStack(gap: 8, [
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    HStack(gap: 6, const [
                      Sv('k57ca2c', size: 13),
                      Label('NEW · INSIGHTS', size: 11, ls: 0.16, color: kTeal),
                    ]),
                    const SizedBox(height: 6),
                    const T('Confused by a lab report?', size: 18, w: 700, lh: 1.25, ls: -0.01, color: Colors.white),
                    const SizedBox(height: 4),
                    const T('Upload it and get a clear explanation in 30 seconds', size: 13, lh: 1.4, color: kOnDark),
                    const SizedBox(height: 12),
                    Container(
                      height: 36,
                      padding: const EdgeInsets.symmetric(horizontal: 14),
                      decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(999)),
                      child: Row(mainAxisSize: MainAxisSize.min, children: const [
                        Flexible(child: T('Analyse a report', size: 14, w: 700, color: kSapphire, ellipsis: true)),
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
        const SizedBox(width: 8),
        Flexible(
          child: Tap(
          scale: 0.94,
          onTap: () => go(context, to),
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            Flexible(child: T(action, size: 14, w: 700, color: kSapphire, ellipsis: true)),
            const SizedBox(width: 2),
            const Sv('k039a88', size: 16, color: kSapphire),
          ]),
        ),
        ),
      ]);

  Widget _refill(BuildContext context) {
    if (!ref.watch(sampleModeProvider)) {
      final low = (ref.watch(scheduledMedsProvider).valueOrNull ?? const <ScheduledMed>[]).where((m) => m.low).firstOrNull;
      if (low == null) return const SizedBox.shrink();
      return VStack(gap: 12, [
        _sectionHead(context, 'Upcoming refill', 'View all', 'Refill'),
        Card2(
          padding: const EdgeInsets.all(14),
          child: HStack(gap: 14, [
            IconTile('k24a4fc', size: 50, iconSize: 23, radius: 16),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                T(low.name, size: 15, w: 700, ellipsis: true),
                const SizedBox(height: 2),
                Rt([
                  R('${tr('For')} ${low.who} · '),
                  R(low.left == 1 ? tr('1 left') : '${low.left} ${tr('left')}', w: 700, color: kAmber),
                ], size: 13, color: kBody),
              ]),
            ),
            Tap(
              scale: 0.94,
              onTap: () => go(context, 'Refill'),
              child: Container(
                height: 38,
                padding: const EdgeInsets.symmetric(horizontal: 16),
                decoration: BoxDecoration(color: kBlueTint, borderRadius: BorderRadius.circular(999)),
                alignment: Alignment.center,
                child: const T('Refill', size: 14, w: 700, color: kSapphire),
              ),
            ),
          ]),
        ),
      ]);
    }
    return _sampleRefill(context);
  }

  Widget _sampleRefill(BuildContext context) => VStack(gap: 12, [
        _sectionHead(context, 'Upcoming refill', 'View all', 'Orders'),
        Card2(
          padding: const EdgeInsets.all(14),
          child: HStack(gap: 14, [
            IconTile('k24a4fc', size: 50, iconSize: 23, radius: 16),
            const Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                T('Telmisartan 40 mg', size: 15, w: 700, ellipsis: true),
                SizedBox(height: 2),
                Rt([R('For Papa · '), R('refill in 3 days', w: 700, color: kAmber)], size: 13, color: kBody),
              ]),
            ),
            Tap(
              scale: 0.94,
              onTap: () => go(context, 'Refill'),
              child: Container(
                height: 38,
                padding: const EdgeInsets.symmetric(horizontal: 16),
                decoration: BoxDecoration(color: kBlueTint, borderRadius: BorderRadius.circular(999)),
                alignment: Alignment.center,
                child: const T('Refill', size: 14, w: 700, color: kSapphire),
              ),
            ),
          ]),
        ),
      ]);

  Widget _family(BuildContext context) {
    final live = !ref.watch(sampleModeProvider);
    final people = live ? (ref.watch(familyProvider).valueOrNull ?? const <Member>[]) : const <Member>[];
    Widget member(String initials, String name, String status,
            {Color statusColor = kSub, Gradient? g, Color bg = kSky, Color fg = kSapphire, int? id}) =>
        Expanded(
          child: Tap(
            scale: 0.94,
            onTap: () {
              if (id != null) profileMemberId = id;
              go(context, 'MemberProfile');
            },
            child: Column(children: [
              Container(
                width: 56,
                height: 56,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: g == null ? bg : null,
                  gradient: g,
                  border: Border.all(color: Colors.white, width: 3),
                  boxShadow: [sh(0, 6, 14, kInk10)],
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
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          if (live)
            for (final m in people.take(3))
              member(
                  m.name.trim().split(RegExp(r'\s+')).where((e) => e.isNotEmpty).take(2).map((e) => e[0].toUpperCase()).join(),
                  m.short,
                  m.age == null ? '' : '${m.age} ${tr('years')}',
                  id: m.id,
                  g: m.isSelf ? const LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [kAzure, kSapphire]) : null,
                  fg: m.isSelf ? Colors.white : kSapphire)
          else ...[
          member('AS', 'You', 'All good',
              g: const LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [kAzure, kSapphire]), fg: Colors.white),
          member('RS', 'Papa', 'Refill due', statusColor: kAmber),
          member('SS', 'Maa', 'Physio Thu', bg: kTealPale, fg: kInk),
          ],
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
                    border: Border.all(color: kHint, width: 1.5),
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
}
