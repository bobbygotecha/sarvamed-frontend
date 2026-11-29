import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/icons/sm_icon.dart';
import '../../core/theme/text_style.dart';
import '../../core/theme/tokens.dart';
import '../../core/widgets/coming_soon.dart';
import '../../core/widgets/pressable.dart';
import '../../core/widgets/skeleton.dart';
import '../../core/widgets/swara.dart';
import '../../core/greeting.dart';
import '../../core/providers.dart';
import 'home_data.dart';
import 'swara_sheet.dart';

const _white = Color(0xFFFFFFFF);
const _cardShadow = [BoxShadow(color: Color(0x0F10243E), blurRadius: 18, offset: Offset(0, 6))];

/// Home tab. Built to the design canvas "Home" artboard (390 wide).
class HomeScreen extends ConsumerWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final data = ref.watch(homeDataProvider);
    return ColoredBox(
      color: SmColors.background,
      child: data.when(
        loading: () => const _HomeSkeleton(),
        error: (e, _) => Center(
          child: TextButton(
            onPressed: () => ref.invalidate(homeDataProvider),
            child: const Text('Something went wrong. Tap to retry.'),
          ),
        ),
        data: (d) => _HomeBody(data: d),
      ),
    );
  }
}

class _HomeBody extends ConsumerStatefulWidget {
  const _HomeBody({required this.data});

  final HomeData data;

  @override
  ConsumerState<_HomeBody> createState() => _HomeBodyState();
}

class _HomeBodyState extends ConsumerState<_HomeBody> {
  final _pages = PageController();
  int _slide = 0;

  @override
  void dispose() {
    _pages.dispose();
    super.dispose();
  }

  void _go(String path) => context.go(path);

  @override
  Widget build(BuildContext context) {
    final d = widget.data;
    final inset = MediaQuery.viewPaddingOf(context);
    final navBottom = math.max(16.0, inset.bottom);
    final now = ref.watch(clockProvider)();
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: Stack(
        children: [
          Positioned.fill(
            child: SingleChildScrollView(
              padding: EdgeInsets.only(bottom: 30 + 70 + navBottom),
              child: Column(
                children: [
                  _Hero(
                    data: d,
                    topInset: inset.top,
                    pages: _pages,
                    slide: _slide,
                    onPage: (i) => setState(() => _slide = i),
                    onNotifications: () => showComingSoon(context, 'Notifications'),
                    onAccount: () => _go('/account'),
                    onSearch: () => showComingSoon(context, 'Search'),
                    onScan: () => showComingSoon(context, 'Prescription scan'),
                    onOffer: (i) => i == 1
                        ? _go('/family')
                        : showComingSoon(context, i == 0 ? 'Prescription upload' : 'Reminders'),
                  ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(20, 22, 20, 0),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        _Tiles(
                          onMedicines: () => showComingSoon(context, 'Medicines'),
                          onDoctor: () => showComingSoon(context, 'Doctors'),
                          onLab: () => showComingSoon(context, 'Lab tests'),
                          onMore: () => showComingSoon(context, 'More services'),
                        ),
                        const SizedBox(height: 24),
                        _SwaraCard(
                          eyebrow: '${greetingFor(now).toUpperCase()}, ${d.firstName.toUpperCase()}',
                          line: d.swaraLine,
                          onTap: () => showComingSoon(context, 'Dose tracker'),
                        ),
                        const SizedBox(height: 24),
                        _SetupCard(
                          done: d.setupDone,
                          total: d.setupTotal,
                          onTap: () => showComingSoon(context, 'Setup'),
                        ),
                        const SizedBox(height: 24),
                        _InsightsBanner(onTap: () => showComingSoon(context, 'Report analysis')),
                        if (d.refill != null) ...[
                          const SizedBox(height: 24),
                          _SectionHeader(
                            title: 'Upcoming refill',
                            action: 'View all',
                            onAction: () => _go('/orders'),
                          ),
                          const SizedBox(height: 12),
                          _RefillCard(
                            refill: d.refill!,
                            onRefill: () => showComingSoon(context, 'Refill'),
                          ),
                        ],
                        const SizedBox(height: 24),
                        _SectionHeader(
                          title: 'Your family',
                          action: 'Manage',
                          onAction: () => _go('/family'),
                        ),
                        const SizedBox(height: 14),
                        _FamilyStrip(
                          members: d.members,
                          onMember: (_) => _go('/family'),
                          onAdd: () => showComingSoon(context, 'Add family member'),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
          Positioned(
            right: 18,
            bottom: navBottom + 86,
            child: _SwaraFab(onTap: () => showSwaraSheet(context, firstName: d.firstName)),
          ),
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------- hero

/// Squashes a radial gradient vertically so it becomes an ellipse.
class _Squash extends GradientTransform {
  const _Squash(this.cx, this.cy, this.sy);

  final double cx;
  final double cy;
  final double sy;

  @override
  Matrix4? transform(Rect bounds, {TextDirection? textDirection}) {
    final x = bounds.left + bounds.width * cx;
    final y = bounds.top + bounds.height * cy;
    return Matrix4.translationValues(x, y, 0)
      ..scale(1.0, sy)
      ..translate(-x, -y);
  }
}

class _Hero extends StatelessWidget {
  const _Hero({
    required this.data,
    required this.topInset,
    required this.pages,
    required this.slide,
    required this.onPage,
    required this.onNotifications,
    required this.onAccount,
    required this.onSearch,
    required this.onScan,
    required this.onOffer,
  });

  final HomeData data;
  final double topInset;
  final PageController pages;
  final int slide;
  final ValueChanged<int> onPage;
  final VoidCallback onNotifications;
  final VoidCallback onAccount;
  final VoidCallback onSearch;
  final VoidCallback onScan;
  final ValueChanged<int> onOffer;

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: const BorderRadius.vertical(bottom: Radius.circular(28)),
      child: Stack(
        children: [
          const Positioned.fill(
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [Color(0xFF0C1D33), Color(0xFF10243E), Color(0xFF142E52)],
                  stops: [0, 0.45, 1],
                ),
              ),
            ),
          ),
          const Positioned.fill(
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: RadialGradient(
                  center: Alignment(0.7, 0.24),
                  radius: 1.2,
                  colors: [Color(0xFF24508A), Color(0x0024508A), Color(0x0024508A)],
                  stops: [0, 0.6, 1],
                  transform: _Squash(0.85, 0.62, 0.55),
                ),
              ),
            ),
          ),
          Padding(
            padding: EdgeInsets.fromLTRB(0, 18 + topInset, 0, 18),
            child: Column(
              children: [
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 20),
                  child: Row(
                    children: [
                      Expanded(
                        child: Pressable(
                          scale: 0.98,
                          semanticsLabel: 'Delivery address, Home',
                          onTap: () {},
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  const SmIcon(SmIcons.homeTitle, size: 20, color: _white),
                                  const SizedBox(width: 6),
                                  Text('Home', style: smStyle(22, FontWeight.w800, _white, ls: -0.02)),
                                  const SizedBox(width: 6),
                                  const SmIcon(SmIcons.chevronDown, size: 16, color: _white),
                                ],
                              ),
                              const SizedBox(height: 2),
                              Text(
                                data.addressLine,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: smStyle(14, FontWeight.w400, SmColors.textOnDark),
                              ),
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(width: 12),
                      _BellButton(unread: data.unread, onTap: onNotifications),
                      const SizedBox(width: 12),
                      Pressable(
                        scale: 0.96,
                        semanticsLabel: 'Account',
                        onTap: onAccount,
                        child: Container(
                          width: 46,
                          height: 46,
                          alignment: Alignment.center,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            border: Border.all(color: SmColors.platinum, width: 2),
                            gradient: const LinearGradient(
                              begin: Alignment.topLeft,
                              end: Alignment.bottomRight,
                              colors: [SmColors.pearl, Color(0xFFDCE6F0)],
                            ),
                          ),
                          child: Text(data.initial,
                              style: smStyle(17, FontWeight.w800, SmColors.sapphire)),
                        ),
                      ),
                    ],
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 18, 20, 0),
                  child: Row(
                    children: [
                      Expanded(
                        child: Pressable(
                          scale: 0.99,
                          semanticsLabel: 'Search medicines',
                          onTap: onSearch,
                          child: Container(
                            height: 52,
                            padding: const EdgeInsets.symmetric(horizontal: 18),
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(999),
                              color: const Color(0x12FFFFFF),
                              border: Border.all(color: const Color(0x1FFFFFFF)),
                            ),
                            child: Row(
                              children: [
                                const SmIcon(SmIcons.search, size: 20, color: _white),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: Text(
                                    'Search "paracetamol"',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: smStyle(16, FontWeight.w400, const Color(0xFFA9B7CB)),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Pressable(
                        scale: 0.96,
                        semanticsLabel: 'Scan a prescription',
                        onTap: onScan,
                        child: Container(
                          width: 52,
                          height: 52,
                          alignment: Alignment.center,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: const Color(0x12FFFFFF),
                            border: Border.all(color: const Color(0x1FFFFFFF)),
                          ),
                          child: const SmIcon(SmIcons.camera, size: 21, color: _white),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 10),
                SizedBox(
                  height: 216,
                  child: PageView.builder(
                    controller: pages,
                    itemCount: _offers.length,
                    onPageChanged: onPage,
                    itemBuilder: (context, i) =>
                        _OfferPage(offer: _offers[i], onTap: () => onOffer(i)),
                  ),
                ),
                const SizedBox(height: 4),
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    for (var i = 0; i < _offers.length; i++)
                      AnimatedContainer(
                        duration: const Duration(milliseconds: 250),
                        margin: EdgeInsets.only(left: i == 0 ? 0 : 6),
                        height: 6,
                        width: slide == i ? 18 : 6,
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(3),
                          color: slide == i ? _white : const Color(0x59FFFFFF),
                        ),
                      ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _BellButton extends StatelessWidget {
  const _BellButton({required this.unread, required this.onTap});

  final int unread;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Pressable(
      scale: 0.96,
      semanticsLabel: unread > 0 ? 'Notifications, $unread new' : 'Notifications',
      onTap: onTap,
      child: Container(
        width: 44,
        height: 44,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: const Color(0x0FFFFFFF),
          border: Border.all(color: const Color(0x24FFFFFF)),
        ),
        child: Stack(
          alignment: Alignment.center,
          children: [
            const SmIcon(SmIcons.bell, size: 20, color: _white),
            if (unread > 0)
              Positioned(
                top: 9,
                right: 10,
                child: Container(
                  width: 8,
                  height: 8,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: const Color(0xFFFFB86B),
                    border: Border.all(color: SmColors.midnight, width: 2),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _Offer {
  const _Offer({
    required this.eyebrow,
    required this.title,
    required this.stats,
    required this.cta,
    required this.image,
    required this.imgRight,
    required this.imgTop,
    required this.imgW,
    required this.imgH,
  });

  final String eyebrow;
  final String title;
  final List<(String, String)> stats;
  final String cta;
  final String image;
  final double imgRight;
  final double imgTop;
  final double imgW;
  final double imgH;
}

const _offers = <_Offer>[
  _Offer(
    eyebrow: 'VERIFIED IN 10 MINUTES',
    title: 'Upload your prescription',
    stats: [('FLAT', '20% OFF'), ('DELIVERY', 'SAME DAY')],
    cta: 'Upload now',
    image: 'assets/images/home/offer_rx.png',
    imgRight: -6,
    imgTop: 0,
    imgW: 180,
    imgH: 200,
  ),
  _Offer(
    eyebrow: 'ONE PLAN, WHOLE FAMILY',
    title: 'Care for everyone you love',
    stats: [('ADD UP TO', '6 MEMBERS'), ('REMINDERS', 'FOR EACH')],
    cta: 'Add family',
    image: 'assets/images/home/offer_family.png',
    imgRight: 4,
    imgTop: 6,
    imgW: 170,
    imgH: 190,
  ),
  _Offer(
    eyebrow: 'NEVER MISS A DOSE',
    title: 'Smart refill reminders',
    stats: [('ALERTS', 'ON TIME'), ('AUTO', 'REFILLS')],
    cta: 'Turn on',
    image: 'assets/images/home/offer_reminders.png',
    imgRight: 4,
    imgTop: 6,
    imgW: 170,
    imgH: 190,
  ),
];

class _OfferPage extends StatelessWidget {
  const _OfferPage({required this.offer, required this.onTap});

  final _Offer offer;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20),
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          Positioned(
            right: offer.imgRight - 20,
            top: offer.imgTop,
            width: offer.imgW,
            height: offer.imgH,
            child: IgnorePointer(
              child: Image.asset(offer.image, fit: BoxFit.contain, excludeFromSemantics: true),
            ),
          ),
          SizedBox(
            width: 226,
            height: 216,
            child: ClipRect(
              child: OverflowBox(
                alignment: Alignment.topLeft,
                minHeight: 0,
                maxHeight: double.infinity,
                child: Padding(
              padding: const EdgeInsets.only(top: 22),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(offer.eyebrow,
                      style: smStyle(11, FontWeight.w700, SmColors.platinum, ls: 0.2)),
                  const SizedBox(height: 8),
                  Text(offer.title,
                      style: smStyle(25, FontWeight.w500, _white, ls: -0.02, height: 1.12)),
                  const SizedBox(height: 14),
                  IntrinsicHeight(
                    child: Row(
                      children: [
                        Flexible(child: _Stat(label: offer.stats[0].$1, value: offer.stats[0].$2)),
                        Container(
                          width: 1,
                          margin: const EdgeInsets.symmetric(horizontal: 14),
                          color: const Color(0x2EFFFFFF),
                        ),
                        Flexible(child: _Stat(label: offer.stats[1].$1, value: offer.stats[1].$2)),
                      ],
                    ),
                  ),
                  const SizedBox(height: 18),
                  Pressable(
                    scale: 0.97,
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
                        boxShadow: const [
                          BoxShadow(color: Color(0x59040C18), blurRadius: 18, offset: Offset(0, 8)),
                        ],
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(offer.cta, style: smStyle(15, FontWeight.w700, _white)),
                          const SizedBox(width: 6),
                          const SmIcon(SmIcons.arrowSmall, size: 14, color: _white),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _Stat extends StatelessWidget {
  const _Stat({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: smStyle(12, FontWeight.w600, SmColors.textOnDark, ls: 0.04)),
        Text(value, style: smStyle(15, FontWeight.w800, _white)),
      ],
    );
  }
}

// ------------------------------------------------------------- body cards

class _Tiles extends StatelessWidget {
  const _Tiles({
    required this.onMedicines,
    required this.onDoctor,
    required this.onLab,
    required this.onMore,
  });

  final VoidCallback onMedicines;
  final VoidCallback onDoctor;
  final VoidCallback onLab;
  final VoidCallback onMore;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(child: _Tile(icon: SmIcons.medicine, label: 'Medicines', primary: true, onTap: onMedicines)),
        const SizedBox(width: 12),
        Expanded(child: _Tile(icon: SmIcons.doctor, label: 'Doctor', onTap: onDoctor)),
        const SizedBox(width: 12),
        Expanded(child: _Tile(icon: SmIcons.lab, label: 'Lab tests', onTap: onLab)),
        const SizedBox(width: 12),
        Expanded(child: _Tile(icon: SmIcons.more, label: 'More', onTap: onMore)),
      ],
    );
  }
}

class _Tile extends StatelessWidget {
  const _Tile({required this.icon, required this.label, required this.onTap, this.primary = false});

  final String icon;
  final String label;
  final bool primary;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Pressable(
      onTap: onTap,
      child: Container(
        height: 88,
        padding: const EdgeInsets.symmetric(horizontal: 4),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(20),
          color: primary ? null : _white,
          gradient: primary
              ? const LinearGradient(
                  begin: Alignment(-0.34, -0.94),
                  end: Alignment(0.34, 0.94),
                  colors: [Color(0xFF2C5A97), SmColors.sapphire],
                )
              : null,
          boxShadow: primary
              ? const [BoxShadow(color: Color(0x47193A65), blurRadius: 22, offset: Offset(0, 12))]
              : const [BoxShadow(color: Color(0x0F10243E), blurRadius: 16, offset: Offset(0, 6))],
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            SmIcon(icon, size: 24, color: primary ? _white : SmColors.sapphire),
            const SizedBox(height: 8),
            Text(label,
                style: smStyle(13, FontWeight.w700, primary ? _white : SmColors.textPrimary)),
          ],
        ),
      ),
    );
  }
}

class _SwaraCard extends StatelessWidget {
  const _SwaraCard({required this.eyebrow, required this.line, required this.onTap});

  final String eyebrow;
  final String line;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Pressable(
      scale: 0.99,
      onTap: onTap,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(22),
        child: Container(
          constraints: const BoxConstraints(minHeight: 92),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(22),
            border: Border.all(color: const Color(0xFFDCE6F3)),
            gradient: const LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [Color(0xFFEAF1FB), SmColors.pearl],
              stops: [0, 0.7],
            ),
          ),
          child: Stack(
            children: [
              const Positioned(
                left: -3,
                bottom: -23,
                width: 112,
                height: 112,
                child: Swara(size: 112, halo: false),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(110, 14, 16, 14),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(eyebrow,
                              maxLines: 1,
                              style: smStyle(11, FontWeight.w800, SmColors.careTealText, ls: 0.08)),
                          const SizedBox(height: 3),
                          Text(line,
                              style: smStyle(14, FontWeight.w700, SmColors.textPrimary, height: 1.35)),
                        ],
                      ),
                    ),
                    const SizedBox(width: 12),
                    const SmIcon(SmIcons.chevronRightGrey, size: 18),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _RingPainter extends CustomPainter {
  const _RingPainter(this.progress);

  final double progress;

  @override
  void paint(Canvas canvas, Size size) {
    final c = size.center(Offset.zero);
    const r = 18.0;
    final track = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 4.5
      ..color = SmColors.mist;
    canvas.drawCircle(c, r, track);
    final arc = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 4.5
      ..strokeCap = StrokeCap.round
      ..color = SmColors.sapphire;
    canvas.drawArc(Rect.fromCircle(center: c, radius: r), -math.pi / 2,
        2 * math.pi * progress, false, arc);
  }

  @override
  bool shouldRepaint(_RingPainter old) => old.progress != progress;
}

class _SetupCard extends StatelessWidget {
  const _SetupCard({required this.done, required this.total, required this.onTap});

  final int done;
  final int total;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Pressable(
      scale: 0.99,
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        decoration: BoxDecoration(
          color: _white,
          borderRadius: BorderRadius.circular(20),
          boxShadow: _cardShadow,
        ),
        child: Row(
          children: [
            SizedBox(
              width: 44,
              height: 44,
              child: Stack(
                alignment: Alignment.center,
                children: [
                  CustomPaint(size: const Size(44, 44), painter: _RingPainter(total == 0 ? 0 : done / total)),
                  Text('$done/$total', style: smStyle(13, FontWeight.w800, SmColors.textPrimary)),
                ],
              ),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Finish setting up', style: smStyle(15, FontWeight.w700, SmColors.textPrimary)),
                  Text('Add family and turn on reminders',
                      style: smStyle(13, FontWeight.w400, SmColors.textBody)),
                ],
              ),
            ),
            const SizedBox(width: 14),
            const SmIcon(SmIcons.chevronRightGrey, size: 18),
          ],
        ),
      ),
    );
  }
}

class _InsightsBanner extends StatelessWidget {
  const _InsightsBanner({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Pressable(
      scale: 0.99,
      onTap: onTap,
      child: Container(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(22),
          boxShadow: const [BoxShadow(color: Color(0x3810243E), blurRadius: 30, offset: Offset(0, 14))],
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(22),
          child: Stack(
            children: [
              const Positioned.fill(
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment(-0.5, -0.87),
                      end: Alignment(0.5, 0.87),
                      colors: [SmColors.sapphire, SmColors.midnight],
                    ),
                  ),
                ),
              ),
              const Positioned.fill(
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: RadialGradient(
                      center: Alignment(1, -1),
                      radius: 1.0,
                      colors: [Color(0xFF2C5A97), Color(0x002C5A97), Color(0x002C5A97)],
                      stops: [0, 0.7, 1],
                    ),
                  ),
                ),
              ),
              Positioned(
                right: -30,
                bottom: -40,
                child: Container(
                  width: 140,
                  height: 140,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    border: Border.all(color: const Color(0x33B4CCCB)),
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(18, 18, 12, 18),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const SmIcon(SmIcons.sparkle, size: 13, color: SmColors.platinum),
                              const SizedBox(width: 6),
                              Text('NEW · INSIGHTS',
                                  style: smStyle(11, FontWeight.w800, SmColors.platinum, ls: 0.16)),
                            ],
                          ),
                          const SizedBox(height: 6),
                          Text('Confused by a lab report?',
                              style: smStyle(18, FontWeight.w700, _white, ls: -0.01, height: 1.25)),
                          const SizedBox(height: 4),
                          Text('Upload it and get a clear explanation in 30 seconds',
                              style: smStyle(13, FontWeight.w400, SmColors.textOnDark, height: 1.4)),
                          const SizedBox(height: 12),
                          Container(
                            height: 36,
                            padding: const EdgeInsets.symmetric(horizontal: 14),
                            decoration: BoxDecoration(
                              color: _white,
                              borderRadius: BorderRadius.circular(999),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Text('Analyse a report',
                                    style: smStyle(14, FontWeight.w700, SmColors.sapphire)),
                                const SizedBox(width: 6),
                                const SmIcon(SmIcons.arrowRight, size: 14, color: SmColors.sapphire),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 8),
                    const SmIcon(SmIcons.insightsArt, width: 96, height: 104),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _SectionHeader extends StatelessWidget {
  const _SectionHeader({required this.title, required this.action, required this.onAction});

  final String title;
  final String action;
  final VoidCallback onAction;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Semantics(
          header: true,
          child: Text(title, style: smStyle(18, FontWeight.w800, SmColors.textPrimary, ls: -0.015)),
        ),
        Pressable(
          scale: 0.97,
          onTap: onAction,
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 44),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(action, style: smStyle(14, FontWeight.w700, SmColors.sapphire)),
                const SizedBox(width: 2),
                const SmIcon(SmIcons.chevronRight16, size: 16, color: SmColors.sapphire),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

class _RefillCard extends StatelessWidget {
  const _RefillCard({required this.refill, required this.onRefill});

  final RefillDue refill;
  final VoidCallback onRefill;

  @override
  Widget build(BuildContext context) {
    final days = refill.daysLeft;
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: _white,
        borderRadius: BorderRadius.circular(20),
        boxShadow: _cardShadow,
      ),
      child: Row(
        children: [
          Container(
            width: 50,
            height: 50,
            decoration: BoxDecoration(
              color: SmColors.infoTint,
              borderRadius: BorderRadius.circular(16),
            ),
            child: const Center(child: SmIcon(SmIcons.medicine, size: 23, color: SmColors.sapphire)),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(refill.medicineName,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: smStyle(15, FontWeight.w700, SmColors.textPrimary)),
                const SizedBox(height: 2),
                Text.rich(
                  TextSpan(
                    style: smStyle(13, FontWeight.w400, SmColors.textBody),
                    children: [
                      TextSpan(text: 'For ${refill.forLabel} · '),
                      TextSpan(
                        text: 'refill in $days ${days == 1 ? 'day' : 'days'}',
                        style: smStyle(13, FontWeight.w700, SmColors.warningText),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 14),
          Pressable(
            scale: 0.96,
            onTap: onRefill,
            child: Container(
              height: 38,
              padding: const EdgeInsets.symmetric(horizontal: 16),
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: SmColors.infoTint,
                borderRadius: BorderRadius.circular(999),
              ),
              child: Text('Refill', style: smStyle(14, FontWeight.w700, SmColors.sapphire)),
            ),
          ),
        ],
      ),
    );
  }
}

class _FamilyStrip extends StatelessWidget {
  const _FamilyStrip({required this.members, required this.onMember, required this.onAdd});

  final List<MemberChip> members;
  final ValueChanged<MemberChip> onMember;
  final VoidCallback onAdd;

  @override
  Widget build(BuildContext context) {
    final shown = members.take(3).toList();
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 16),
      decoration: BoxDecoration(
        color: _white,
        borderRadius: BorderRadius.circular(20),
        boxShadow: _cardShadow,
      ),
      child: Row(
        children: [
          for (var i = 0; i < 3; i++)
            Expanded(
              child: i < shown.length
                  ? _MemberTile(chip: shown[i], index: i, onTap: () => onMember(shown[i]))
                  : const SizedBox.shrink(),
            ),
          Expanded(child: _AddTile(onTap: onAdd)),
        ],
      ),
    );
  }
}

class _MemberTile extends StatelessWidget {
  const _MemberTile({required this.chip, required this.index, required this.onTap});

  final MemberChip chip;
  final int index;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final first = index == 0;
    final pal = memberAvatarPalette[(index - 1).clamp(0, memberAvatarPalette.length - 1).toInt()];
    final statusColor = chip.tone == MemberTone.warn ? SmColors.warningText : SmColors.textSecondary;
    return Pressable(
      scale: 0.96,
      semanticsLabel: '${chip.label}, ${chip.status}',
      onTap: onTap,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 56,
            height: 56,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: first ? null : pal.$1,
              gradient: first
                  ? const LinearGradient(
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                      colors: [Color(0xFF2C5A97), SmColors.sapphire],
                    )
                  : null,
              boxShadow: const [
                BoxShadow(color: _white, spreadRadius: 3),
                BoxShadow(color: Color(0x1A10243E), blurRadius: 14, offset: Offset(0, 6)),
              ],
            ),
            child: Text(chip.initials,
                style: smStyle(16, FontWeight.w800, first ? _white : pal.$2)),
          ),
          const SizedBox(height: 6),
          Text(chip.label, style: smStyle(13, FontWeight.w700, SmColors.textPrimary)),
          const SizedBox(height: 6),
          Text(chip.status,
              maxLines: 1,
              style: smStyle(13, FontWeight.w600, statusColor)),
        ],
      ),
    );
  }
}

class _DashedCirclePainter extends CustomPainter {
  const _DashedCirclePainter();

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.5
      ..color = const Color(0xFFA9B7CB);
    final r = size.width / 2 - 0.75;
    final path = Path()..addOval(Rect.fromCircle(center: size.center(Offset.zero), radius: r));
    for (final m in path.computeMetrics()) {
      var d = 0.0;
      while (d < m.length) {
        canvas.drawPath(m.extractPath(d, math.min(d + 4.5, m.length)), paint);
        d += 8;
      }
    }
  }

  @override
  bool shouldRepaint(_DashedCirclePainter old) => false;
}

class _AddTile extends StatelessWidget {
  const _AddTile({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Pressable(
      scale: 0.96,
      semanticsLabel: 'Add family member',
      onTap: onTap,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          SizedBox(
            width: 56,
            height: 56,
            child: CustomPaint(
              painter: const _DashedCirclePainter(),
              child: const Center(child: SmIcon(SmIcons.plus, size: 22, color: SmColors.sapphire)),
            ),
          ),
          const SizedBox(height: 6),
          Text('Add', style: smStyle(13, FontWeight.w700, SmColors.textPrimary)),
          const SizedBox(height: 6),
          Text('.', style: smStyle(13, FontWeight.w400, const Color(0x00000000))),
        ],
      ),
    );
  }
}

// ------------------------------------------------------------ Swara fab

class _SwaraFab extends StatelessWidget {
  const _SwaraFab({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Pressable(
      scale: 0.95,
      semanticsLabel: 'Ask Swara, your health assistant',
      onTap: onTap,
      child: Container(
        height: 56,
        padding: const EdgeInsets.fromLTRB(8, 0, 20, 0),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(999),
          gradient: const LinearGradient(
            begin: Alignment(-0.5, -0.87),
            end: Alignment(0.5, 0.87),
            colors: [Color(0xFF2C5A97), SmColors.sapphire, SmColors.midnight],
            stops: [0, 0.6, 1],
          ),
          boxShadow: const [BoxShadow(color: Color(0x5910243E), blurRadius: 30, offset: Offset(0, 14))],
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            const SwaraAvatar(size: 40, online: true),
            const SizedBox(width: 10),
            Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Ask Swara', style: smStyle(15, FontWeight.w800, _white, height: 1.1)),
                const SizedBox(height: 2),
                Text('Health assistant',
                    style: smStyle(11, FontWeight.w600, SmColors.platinum, height: 1.1)),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

// -------------------------------------------------------------- skeleton

class _HomeSkeleton extends StatelessWidget {
  const _HomeSkeleton();

  @override
  Widget build(BuildContext context) {
    final top = MediaQuery.viewPaddingOf(context).top;
    return SkeletonScope(
      child: SingleChildScrollView(
        physics: const NeverScrollableScrollPhysics(),
        child: Column(
          children: [
            Container(
              padding: EdgeInsets.fromLTRB(20, 18 + top, 20, 22),
              decoration: const BoxDecoration(
                borderRadius: BorderRadius.vertical(bottom: Radius.circular(28)),
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [Color(0xFF0C1D33), Color(0xFF10243E), Color(0xFF142E52)],
                  stops: [0, 0.45, 1],
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            SkeletonBox(width: 120, height: 22, radius: 8, dark: true),
                            SizedBox(height: 8),
                            SkeletonBox(width: 230, height: 13, radius: 6, dark: true),
                          ],
                        ),
                      ),
                      SizedBox(width: 12),
                      SkeletonBox(width: 44, height: 44, radius: 22, dark: true),
                      SizedBox(width: 12),
                      SkeletonBox(width: 46, height: 46, radius: 23, dark: true),
                    ],
                  ),
                  const SizedBox(height: 18),
                  const Row(
                    children: [
                      Expanded(child: SkeletonBox(height: 52, radius: 26, dark: true)),
                      SizedBox(width: 10),
                      SkeletonBox(width: 52, height: 52, radius: 26, dark: true),
                    ],
                  ),
                  const SizedBox(height: 28),
                  const Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          SkeletonBox(width: 150, height: 11, radius: 6, dark: true),
                          SizedBox(height: 10),
                          SkeletonBox(width: 190, height: 26, radius: 8, dark: true),
                          SizedBox(height: 10),
                          SkeletonBox(width: 150, height: 26, radius: 8, dark: true),
                          SizedBox(height: 18),
                          SkeletonBox(width: 120, height: 40, radius: 20, dark: true),
                        ],
                      ),
                      SkeletonBox(width: 130, height: 130, radius: 24, dark: true),
                    ],
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 22),
              child: Column(
                children: [
                  const Row(
                    children: [
                      Expanded(child: SkeletonBox(height: 88, radius: 20)),
                      SizedBox(width: 12),
                      Expanded(child: SkeletonBox(height: 88, radius: 20)),
                      SizedBox(width: 12),
                      Expanded(child: SkeletonBox(height: 88, radius: 20)),
                      SizedBox(width: 12),
                      Expanded(child: SkeletonBox(height: 88, radius: 20)),
                    ],
                  ),
                  const SizedBox(height: 20),
                  _skeletonCard(44, 12),
                  const SizedBox(height: 20),
                  const Align(
                    alignment: Alignment.centerLeft,
                    child: SkeletonBox(width: 140, height: 18, radius: 6),
                  ),
                  const SizedBox(height: 20),
                  _skeletonCard(50, 12, pill: true),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _skeletonCard(double icon, double radius, {bool pill = false}) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: _white,
        borderRadius: BorderRadius.circular(20),
        boxShadow: const [BoxShadow(color: Color(0x0D10243E), blurRadius: 18, offset: Offset(0, 6))],
      ),
      child: Row(
        children: [
          SkeletonBox(width: icon, height: icon, radius: radius),
          const SizedBox(width: 12),
          const Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SkeletonBox(width: 150, height: 14, radius: 6),
                SizedBox(height: 8),
                SkeletonBox(width: 100, height: 12, radius: 6),
              ],
            ),
          ),
          if (pill) const SkeletonBox(width: 70, height: 30, radius: 999),
        ],
      ),
    );
  }
}
