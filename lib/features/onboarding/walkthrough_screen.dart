import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/theme/tokens.dart';
import '../../core/theme/typography.dart';
import '../../core/widgets/sm_badge.dart';
import '../../core/widgets/sm_button.dart';
import '../auth/auth_controller.dart';

class WalkthroughSlide {
  const WalkthroughSlide({
    required this.eyebrow,
    required this.title,
    required this.body,
    required this.image,
    required this.tint,
    required this.chips,
  });

  final String eyebrow;
  final String title;
  final String body;
  final String image;
  final Color tint;
  final List<String> chips;
}

const walkthroughSlides = <WalkthroughSlide>[
  WalkthroughSlide(
    eyebrow: 'PHARMACY',
    title: 'Snap your prescription',
    body: 'A licensed pharmacist checks every order before it ships.',
    image: 'assets/images/walkthrough/prescription.png',
    tint: Color(0xFFDCE8F8),
    chips: ['Pharmacist verified', 'Delivered today'],
  ),
  WalkthroughSlide(
    eyebrow: 'FAMILY CARE',
    title: 'Care for the whole family',
    body: 'Papa’s refills and Maa’s reports, all in one place.',
    image: 'assets/images/walkthrough/family.png',
    tint: Color(0xFFDDEDEC),
    chips: ['Papa · 2 refills due', 'Maa’s report is ready'],
  ),
  WalkthroughSlide(
    eyebrow: 'DOCTORS',
    title: 'See a doctor in minutes',
    body: 'Video consults with specialists, e‑prescription included.',
    image: 'assets/images/walkthrough/doctor.png',
    tint: Color(0xFFE3E6F8),
    chips: ['Dr. Mehta is online', 'E‑prescription sent'],
  ),
  WalkthroughSlide(
    eyebrow: 'LAB TESTS',
    title: 'Lab tests at home',
    body: 'Book a sample pickup and get results right in the app.',
    image: 'assets/images/walkthrough/lab.png',
    tint: Color(0xFFE6EEF6),
    chips: ['Pickup 7–9 AM', 'Results in 24 hrs'],
  ),
];

/// Four swipeable slides. Each one auto-advances after 3.8s (not with
/// reduced motion) and the last one ends on "Get started".
class WalkthroughScreen extends ConsumerStatefulWidget {
  const WalkthroughScreen({super.key});

  @override
  ConsumerState<WalkthroughScreen> createState() => _WalkthroughScreenState();
}

class _WalkthroughScreenState extends ConsumerState<WalkthroughScreen>
    with SingleTickerProviderStateMixin {
  static const _slideTime = Duration(milliseconds: 3800);

  final _pages = PageController();
  late final AnimationController _timer =
      AnimationController(vsync: this, duration: _slideTime);
  int _index = 0;
  bool _autoplay = true;

  bool get _last => _index == walkthroughSlides.length - 1;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _autoplay = !SmMotion.reduced(context);
    if (_autoplay && !_timer.isAnimating && _timer.value == 0) _restart();
  }

  void _restart() {
    _timer
      ..stop()
      ..value = 0;
    if (!_autoplay) return;
    _timer.forward().whenComplete(() {
      if (!mounted || _timer.value < 1) return;
      if (_last) return;
      _go(_index + 1);
    });
  }

  void _go(int i) {
    _pages.animateToPage(
      i,
      duration: SmMotion.toggle,
      curve: Curves.easeOut,
    );
  }

  Future<void> _finish() async {
    final auth = ref.read(authStateProvider);
    await auth.markOnboarded();
    if (!mounted) return;
    context.go('/login');
  }

  @override
  void dispose() {
    _timer.dispose();
    _pages.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(
                  SmSpace.screenMargin, SmSpace.s12, SmSpace.screenMargin, 0),
              child: Row(
                children: [
                  Expanded(
                    child: AnimatedBuilder(
                      animation: _timer,
                      builder: (context, _) => Row(
                        children: [
                          for (var i = 0; i < walkthroughSlides.length; i++) ...[
                            if (i > 0) const SizedBox(width: 6),
                            Expanded(
                              child: _ProgressBar(
                                value: i < _index
                                    ? 1
                                    : (i == _index ? (_autoplay ? _timer.value : 1) : 0),
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(width: SmSpace.s12),
                  SmButton(
                    key: const Key('skipButton'),
                    label: 'Skip',
                    kind: SmButtonKind.ghost,
                    expand: false,
                    onPressed: _finish,
                  ),
                ],
              ),
            ),
            Expanded(
              child: PageView.builder(
                controller: _pages,
                itemCount: walkthroughSlides.length,
                onPageChanged: (i) {
                  setState(() => _index = i);
                  _restart();
                },
                itemBuilder: (context, i) => _SlideView(slide: walkthroughSlides[i]),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(
                  SmSpace.screenMargin, 0, SmSpace.screenMargin, SmSpace.s24),
              child: SmButton(
                key: const Key('nextButton'),
                label: _last ? 'Get started' : 'Next',
                onPressed: _last ? _finish : () => _go(_index + 1),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ProgressBar extends StatelessWidget {
  const _ProgressBar({required this.value});
  final double value;

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(SmRadius.pill),
      child: SizedBox(
        height: 4,
        child: LinearProgressIndicator(
          value: value.clamp(0.0, 1.0),
          backgroundColor: SmColors.mist,
          valueColor: const AlwaysStoppedAnimation(SmColors.sapphire),
        ),
      ),
    );
  }
}

class _SlideView extends StatelessWidget {
  const _SlideView({required this.slide});
  final WalkthroughSlide slide;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.all(SmSpace.screenMargin),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: Container(
              width: double.infinity,
              decoration: BoxDecoration(
                color: slide.tint,
                borderRadius: BorderRadius.circular(SmRadius.sheet),
              ),
              padding: const EdgeInsets.all(SmSpace.s16),
              child: Image.asset(slide.image, fit: BoxFit.contain, excludeFromSemantics: true),
            ),
          ),
          const SizedBox(height: SmSpace.s20),
          Text(slide.eyebrow, style: SmText.overline.copyWith(color: SmColors.careTealText)),
          const SizedBox(height: SmSpace.s8),
          Text(slide.title, style: SmText.h1.copyWith(color: SmColors.textPrimary)),
          const SizedBox(height: SmSpace.s8),
          Text(slide.body, style: SmText.body.copyWith(color: SmColors.textSecondary)),
          const SizedBox(height: SmSpace.s16),
          Wrap(
            spacing: SmSpace.s8,
            runSpacing: SmSpace.s8,
            children: [
              for (final c in slide.chips) SmBadge(c, kind: SmBadgeKind.care),
            ],
          ),
        ],
      ),
    );
  }
}
